"""Unified CLI & stdio enrollment bridge for Atoll's native QML Settings & Notch."""

from __future__ import annotations

import base64
import json
import sys
import threading
import time
from dataclasses import asdict
from typing import Dict, Optional

import cv2
import numpy as np

from backend.enrollment import POSE_PROMPTS
from backend.liveness import LivenessAnalyzer, LivenessFrame
from backend.places import get_active_wifi_ssid
from backend.settings_controller import _enumerate_cameras, _quality_tier
from backend.storage import ENROLLMENT_POSES, FaceSample, SecureFaceStore
from backend.vision import VisionEngine, classify_pose_9dir


def _list_enrolled_fingers() -> list[str]:
    import os
    import subprocess
    user = os.environ.get("USER", "")
    if not user:
        return []
    try:
        r = subprocess.run(["fprintd-list", user], capture_output=True, text=True, timeout=2.0)
        fingers = []
        for ln in r.stdout.splitlines():
            s = ln.strip()
            if s.startswith("- #"):
                # "- #0: right-index-finger"
                parts = s.split(":", 1)
                if len(parts) == 2:
                    fingers.append(parts[1].strip())
        return fingers
    except Exception:
        return []


def _dump_state(store: SecureFaceStore) -> dict:
    cfg = store.load_config()
    idents = store.list_identities()
    return {
        "config": asdict(cfg),
        "identities": [
            {
                "id": i.id,
                "name": i.name,
                "enabled": i.enabled,
                "sampleCount": len(i.samples),
                "sampleQualities": [_quality_tier(s.quality) for s in i.samples],
            }
            for i in idents
        ],
        "activeWifi": get_active_wifi_ssid() or "",
        "cameras": _enumerate_cameras(),
        "enrolledFingers": _list_enrolled_fingers(),
    }


def _run_enroll_stdio(store: SecureFaceStore, identity_name: str) -> int:
    cfg = store.load_config()
    vision = VisionEngine(camera_index=cfg.default_camera_index)
    if not vision.open_camera():
        print(json.dumps({"event": "error", "message": "Could not open camera"}), flush=True)
        return 1

    # Prefer MJPG 640x480 @ 30fps for low-latency smooth preview
    try:
        vision._cap.set(cv2.CAP_PROP_FOURCC, cv2.VideoWriter_fourcc(*"MJPG"))
        vision._cap.set(cv2.CAP_PROP_FRAME_WIDTH, 640)
        vision._cap.set(cv2.CAP_PROP_FRAME_HEIGHT, 480)
        vision._cap.set(cv2.CAP_PROP_FPS, 30)
        vision._cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)
    except Exception:
        pass

    stop_flag = threading.Event()

    def stdin_watcher() -> None:
        for raw in sys.stdin:
            if '"stop"' in raw or '"quit"' in raw:
                stop_flag.set()
                break
        stop_flag.set()

    threading.Thread(target=stdin_watcher, daemon=True).start()

    state_lock = threading.Lock()
    latest_frame = {"bgr": None}
    ai_state = {
        "faceDetected": False,
        "yaw": 0.0,
        "pitch": 0.0,
        "activeZone": "center",
        "capturedPoses": [],
        "centerCaptured": False,
        "allCaptured": False,
        "promptText": "Look Center",
        "savedOk": False,
    }

    def ai_worker() -> None:
        captured: Dict[str, FaceSample] = {}
        dwell_zone: Optional[str] = None
        dwell_since = 0.0
        saved_ok = False

        while not stop_flag.is_set() and not saved_ok:
            with state_lock:
                frame = latest_frame["bgr"]
            if frame is None:
                time.sleep(0.01)
                continue

            faces = vision._face_app.get(frame)
            face_detected = False
            yaw = 0.0
            pitch = 0.0
            zone = "center"

            if faces:
                face_detected = True
                face = max(faces, key=lambda f: (f.bbox[2] - f.bbox[0]) * (f.bbox[3] - f.bbox[1]))
                emb = getattr(face, "normed_embedding", None)
                if emb is not None:
                    emb = np.asarray(emb, dtype=np.float32)
                    n = float(np.linalg.norm(emb))
                    if n > 1e-6:
                        emb = emb / n
                yaw, pitch, _, _ = vision._extract_landmarks(frame, face)
                yaw = -yaw
                zone = classify_pose_9dir(yaw, pitch)
                quality = float(getattr(face, "det_score", 0.9))

                if len(captured) < len(ENROLLMENT_POSES):
                    can_capture = ("center" in captured or zone == "center") and (zone not in captured)
                    if can_capture:
                        now = time.monotonic()
                        if dwell_zone != zone:
                            dwell_zone = zone
                            dwell_since = now
                        elif (now - dwell_since) >= 0.06:
                            if emb is not None:
                                captured[zone] = FaceSample(embedding=emb.tolist(), pose=zone, quality=quality)
                            if len(captured) == len(ENROLLMENT_POSES) and not saved_ok:
                                samples = [captured[p] for p in ENROLLMENT_POSES if p in captured]
                                store.add_identity(identity_name.strip() or "User", samples, model_id="buffalo_s")
                                saved_ok = True

            all_captured = len(captured) == len(ENROLLMENT_POSES)
            if all_captured:
                prompt_text = "Face ID Enrolled & Encrypted"
            elif "center" not in captured:
                prompt_text = "Look Center"
            else:
                next_pose = next((p for p in ENROLLMENT_POSES if p not in captured), "center")
                prompt_text = POSE_PROMPTS.get(next_pose, "Look Around")

            with state_lock:
                ai_state["faceDetected"] = face_detected
                ai_state["yaw"] = round(yaw, 2)
                ai_state["pitch"] = round(pitch, 2)
                ai_state["activeZone"] = zone
                ai_state["capturedPoses"] = list(captured.keys())
                ai_state["centerCaptured"] = "center" in captured
                ai_state["allCaptured"] = all_captured
                ai_state["promptText"] = prompt_text
                ai_state["savedOk"] = saved_ok

            time.sleep(0.01)

    threading.Thread(target=ai_worker, daemon=True).start()

    try:
        while not stop_flag.is_set():
            if vision._cap is None or not vision._cap.isOpened():
                break
            ok, frame = vision._cap.read()
            if not ok or frame is None:
                time.sleep(0.01)
                continue

            with state_lock:
                latest_frame["bgr"] = frame
                snap = dict(ai_state)

            # Mirror and square-crop for smooth 30fps circular notch preview
            h, w = frame.shape[:2]
            side = min(h, w)
            y0 = (h - side) // 2
            x0 = (w - side) // 2
            sq = cv2.flip(frame[y0 : y0 + side, x0 : x0 + side], 1)
            small = cv2.resize(sq, (192, 192), interpolation=cv2.INTER_AREA)
            _, jpg = cv2.imencode(".jpg", small, [int(cv2.IMWRITE_JPEG_QUALITY), 75])
            frame_b64 = base64.b64encode(jpg.tobytes()).decode("ascii")

            payload = {"event": "frame", "frame": frame_b64, **snap}
            print(json.dumps(payload), flush=True)
            if snap.get("savedOk"):
                time.sleep(0.25)
                break
            time.sleep(0.025)
    finally:
        stop_flag.set()
        vision.close_camera()
    return 0


def _run_facelab_stdio(store: SecureFaceStore) -> int:
    cfg = store.load_config()
    vision = VisionEngine(camera_index=cfg.default_camera_index)
    liveness = LivenessAnalyzer()
    if not vision.open_camera():
        print(json.dumps({"event": "error", "message": "Could not open camera"}), flush=True)
        return 1

    stop_flag = threading.Event()

    def stdin_watcher() -> None:
        for raw in sys.stdin:
            if '"stop"' in raw or '"quit"' in raw:
                stop_flag.set()
                break
        stop_flag.set()

    threading.Thread(target=stdin_watcher, daemon=True).start()

    identities = [i for i in store.list_identities() if i.enabled]
    templates = [(i.name, i.template()) for i in identities if i.template() is not None]
    prev_t = time.monotonic()

    try:
        while not stop_flag.is_set():
            if vision._cap is None or not vision._cap.isOpened():
                break
            ok, frame = vision._cap.read()
            if not ok or frame is None:
                time.sleep(0.015)
                continue

            now = time.monotonic()
            fps = 1.0 / max(1e-3, now - prev_t)
            prev_t = now

            gray = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
            luminance = float(np.mean(gray) / 255.0)
            is_low_light = luminance < cfg.edge_light_threshold

            faces = vision._face_app.get(frame)
            best_sim = 0.0
            best_name = ""
            live_score = 0.0
            live_ok = False
            face_detected = False

            if faces:
                face_detected = True
                face = max(faces, key=lambda f: (f.bbox[2] - f.bbox[0]) * (f.bbox[3] - f.bbox[1]))
                emb = getattr(face, "normed_embedding", None)
                if emb is not None:
                    emb_arr = np.asarray(emb, dtype=np.float32)
                    n = float(np.linalg.norm(emb_arr))
                    if n > 1e-6:
                        emb_arr /= n
                    for name, tmpl in templates:
                        sim = float(np.dot(emb_arr, tmpl))
                        if sim > best_sim:
                            best_sim = sim
                            best_name = name
                yaw, pitch, ear, nose_p = vision._extract_landmarks(frame, face)
                glare = vision._compute_glare_score(frame, face.bbox)
                edge = vision._compute_edge_score(frame, face.bbox)
                res = liveness.observe(
                    LivenessFrame(now, yaw, pitch, ear, nose_p, glare, edge),
                    mode=cfg.liveness_mode,
                )
                live_score = float(res.score)
                live_ok = bool(res.passed)

            print(
                json.dumps(
                    {
                        "event": "metrics",
                        "faceDetected": face_detected,
                        "similarity": round(best_sim, 3),
                        "matchedName": best_name,
                        "livenessScore": round(live_score, 2),
                        "livenessPassed": live_ok,
                        "luminance": round(luminance, 3),
                        "isLowLight": is_low_light,
                        "fps": round(fps, 1),
                    }
                ),
                flush=True,
            )
            time.sleep(0.04)
    finally:
        vision.close_camera()
    return 0


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: glance_cli.py <cmd> ...", file=sys.stderr)
        return 1

    store = SecureFaceStore()
    cmd = sys.argv[1]

    if cmd == "get-all":
        print(json.dumps(_dump_state(store)))
        return 0
    if cmd == "set-config" and len(sys.argv) >= 3:
        patch = json.loads(sys.argv[2])
        cfg = store.load_config()
        for k, v in patch.items():
            if hasattr(cfg, k):
                setattr(cfg, k, v)
        store.save_config(cfg)
        print(json.dumps(_dump_state(store)))
        return 0
    if cmd == "toggle-identity" and len(sys.argv) >= 4:
        store.set_identity_enabled(sys.argv[2], sys.argv[3] in ("1", "true", "True"))
        print(json.dumps(_dump_state(store)))
        return 0
    if cmd == "rename-identity" and len(sys.argv) >= 4:
        store.rename_identity(sys.argv[2], sys.argv[3])
        print(json.dumps(_dump_state(store)))
        return 0
    if cmd == "delete-identity" and len(sys.argv) >= 3:
        store.delete_identity(sys.argv[2])
        print(json.dumps(_dump_state(store)))
        return 0
    if cmd == "add-current-wifi":
        ssid = get_active_wifi_ssid()
        if ssid:
            cfg = store.load_config()
            if ssid not in cfg.trusted_ssids:
                cfg.trusted_ssids.append(ssid)
                store.save_config(cfg)
        print(json.dumps(_dump_state(store)))
        return 0
    if cmd == "add-ssid" and len(sys.argv) >= 3:
        ssid = sys.argv[2].strip()
        if ssid:
            cfg = store.load_config()
            if ssid not in cfg.trusted_ssids:
                cfg.trusted_ssids.append(ssid)
                store.save_config(cfg)
        print(json.dumps(_dump_state(store)))
        return 0
    if cmd == "remove-ssid" and len(sys.argv) >= 3:
        ssid = sys.argv[2]
        cfg = store.load_config()
        cfg.trusted_ssids = [s for s in cfg.trusted_ssids if s != ssid]
        store.save_config(cfg)
        print(json.dumps(_dump_state(store)))
        return 0
    if cmd == "clear-all":
        store.clear_all_data()
        print(json.dumps(_dump_state(store)))
        return 0
    if cmd == "enroll-stdio":
        name = sys.argv[2] if len(sys.argv) >= 3 else "User"
        return _run_enroll_stdio(store, name)
    if cmd == "facelab-stdio":
        return _run_facelab_stdio(store)

    print(f"Unknown command: {cmd}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
