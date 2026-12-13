"""Settings & Face Lab controller for Glance-Linux Phase 3."""

from __future__ import annotations

import glob
import time
from pathlib import Path
from typing import Dict, List, Optional

import cv2
import numpy as np
from PySide6.QtCore import Property, QObject, QThread, Signal, Slot
from PySide6.QtGui import QGuiApplication

from backend.enrollment import CameraImageProvider
from backend.liveness import LivenessAnalyzer, LivenessFrame
from backend.places import get_active_wifi_ssid
from backend.storage import GlanceConfig, SecureFaceStore
from backend.vision import VisionEngine


def _enumerate_cameras() -> List[Dict[str, object]]:
    """Enumerate V4L2 capture devices without stalling on VideoCapture opens."""
    devices: List[Dict[str, object]] = []
    for video_dir in sorted(glob.glob("/sys/class/video4linux/video*")):
        vpath = Path(video_dir)
        name_file = vpath / "name"
        idx_str = vpath.name.replace("video", "")
        if not idx_str.isdigit():
            continue
        idx = int(idx_str)
        # Filter out metadata nodes if index file exists
        index_file = vpath / "index"
        if index_file.exists():
            try:
                if int(index_file.read_text().strip()) != 0:
                    continue
            except Exception:
                pass
        label = f"Camera {idx}"
        if name_file.exists():
            try:
                raw_name = name_file.read_text().strip()
                if raw_name:
                    label = raw_name
            except Exception:
                pass
        devices.append({"index": idx, "name": label, "path": f"/dev/video{idx}"})
    if not devices:
        devices.append({"index": 0, "name": "Default Camera (/dev/video0)", "path": "/dev/video0"})
    return devices


def _quality_tier(q: float) -> str:
    if q <= 0.0:
        return "unrated"
    if q < 0.65:
        return "poor"
    if q < 0.82:
        return "fair"
    return "good"


class _FaceLabWorker(QThread):
    metrics_ready = Signal(object, dict)

    def __init__(
        self,
        store: SecureFaceStore,
        camera_index: int = 0,
        parent: Optional[QObject] = None,
    ) -> None:
        super().__init__(parent)
        self.store = store
        self.camera_index = camera_index
        self._running = False
        self._liveness_mode = "light"

    def set_liveness_mode(self, mode: str) -> None:
        self._liveness_mode = mode

    def stop(self) -> None:
        self._running = False

    def run(self) -> None:
        self._running = True
        vision = VisionEngine(camera_index=self.camera_index)
        liveness = LivenessAnalyzer()
        if not vision.open_camera():
            self._running = False
            return

        identities = [i for i in self.store.list_identities() if i.enabled]
        templates = []
        for ident in identities:
            tmpl = ident.template()
            if tmpl is not None:
                templates.append((ident.name, tmpl))

        prev_t = time.monotonic()
        try:
            while self._running:
                if vision._cap is None or not vision._cap.isOpened():
                    break
                ok, frame = vision._cap.read()
                if not ok or frame is None:
                    self.msleep(15)
                    continue

                now = time.monotonic()
                dt = max(1e-3, now - prev_t)
                prev_t = now
                fps = 1.0 / dt

                gray = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
                luminance = float(np.mean(gray) / 255.0)
                is_low_light = luminance < 0.28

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
                        norm = float(np.linalg.norm(emb_arr))
                        if norm > 1e-6:
                            emb_arr /= norm
                        for name, tmpl in templates:
                            sim = float(np.dot(emb_arr, tmpl))
                            if sim > best_sim:
                                best_sim = sim
                                best_name = name

                    yaw, pitch, ear, nose_parallax = vision._extract_landmarks(frame, face)
                    glare = vision._compute_glare_score(frame, face.bbox)
                    edge = vision._compute_edge_score(frame, face.bbox)
                    res = liveness.observe(
                        LivenessFrame(
                            timestamp=now,
                            yaw=yaw,
                            pitch=pitch,
                            ear=ear,
                            nose_parallax=nose_parallax,
                            glare_score=glare,
                            edge_score=edge,
                        ),
                        mode=self._liveness_mode,
                    )
                    live_score = float(res.score)
                    live_ok = bool(res.passed)

                self.metrics_ready.emit(
                    frame,
                    {
                        "face_detected": face_detected,
                        "similarity": best_sim,
                        "matched_name": best_name,
                        "liveness_score": live_score,
                        "liveness_passed": live_ok,
                        "luminance": luminance,
                        "is_low_light": is_low_light,
                        "fps": fps,
                    },
                )
                self.msleep(20)
        finally:
            vision.close_camera()
            self._running = False


class SettingsController(QObject):
    """QML-facing settings state, encrypted persistence, Places, Devices, and Face Lab."""

    configChanged = Signal()
    identitiesChanged = Signal()
    placesChanged = Signal()
    devicesChanged = Signal()
    faceLabChanged = Signal()
    labFrameSeqChanged = Signal()

    def __init__(
        self,
        image_provider: CameraImageProvider,
        store: Optional[SecureFaceStore] = None,
        parent: Optional[QObject] = None,
    ) -> None:
        super().__init__(parent)
        self.image_provider = image_provider
        self.store = store or SecureFaceStore()
        self._config: GlanceConfig = self.store.load_config()
        self._identities_cache: List[dict] = []
        self._active_wifi: str = ""
        self._cameras: List[dict] = _enumerate_cameras()
        self._displays: List[str] = self._query_displays()

        # About 5-tap Easter egg
        self._about_tap_count = 0
        self._last_about_tap = 0.0
        self._face_lab_unlocked = False

        # Face Lab live state
        self._lab_worker: Optional[_FaceLabWorker] = None
        self._lab_running = False
        self._lab_frame_seq = 0
        self._lab_face_detected = False
        self._lab_similarity = 0.0
        self._lab_matched_name = ""
        self._lab_liveness_score = 0.0
        self._lab_liveness_passed = False
        self._lab_luminance = 0.0
        self._lab_low_light = False
        self._lab_fps = 0.0

        self.refreshIdentities()
        self.detectCurrentWifi()

    def _save_cfg(self) -> None:
        self.store.save_config(self._config)
        self.configChanged.emit()

    def _query_displays(self) -> List[str]:
        app = QGuiApplication.instance()
        if not app:
            return ["Main Display"]
        screens = app.screens()
        names = [s.name() or f"Display {i+1}" for i, s in enumerate(screens)]
        return names or ["Main Display"]

    # --- Identities ---
    @Property("QVariantList", notify=identitiesChanged)
    def identities(self) -> List[dict]:
        return self._identities_cache

    @Slot()
    def refreshIdentities(self) -> None:
        raw = self.store.list_identities()
        self._identities_cache = [
            {
                "id": ident.id,
                "name": ident.name,
                "enabled": ident.enabled,
                "sampleCount": len(ident.samples),
                "sampleQualities": [_quality_tier(s.quality) for s in ident.samples],
            }
            for ident in raw
        ]
        self.identitiesChanged.emit()

    @Slot(str, bool)
    def toggleIdentity(self, identity_id: str, enabled: bool) -> None:
        if self.store.set_identity_enabled(identity_id, enabled):
            self.refreshIdentities()

    @Slot(str, str)
    def renameIdentity(self, identity_id: str, new_name: str) -> None:
        if self.store.rename_identity(identity_id, new_name):
            self.refreshIdentities()

    @Slot(str)
    def deleteIdentity(self, identity_id: str) -> None:
        if self.store.delete_identity(identity_id):
            self.refreshIdentities()

    # --- Unlock & Triggers ---
    @Property(bool, notify=configChanged)
    def triggerOnWake(self) -> bool:
        return self._config.trigger_on_wake

    @triggerOnWake.setter
    def triggerOnWake(self, v: bool) -> None:
        v = bool(v)
        if not v and not (self._config.trigger_on_lock or self._config.trigger_on_space):
            return
        self._config.trigger_on_wake = v
        self._save_cfg()

    @Property(bool, notify=configChanged)
    def triggerOnLock(self) -> bool:
        return self._config.trigger_on_lock

    @triggerOnLock.setter
    def triggerOnLock(self, v: bool) -> None:
        v = bool(v)
        if not v and not (self._config.trigger_on_wake or self._config.trigger_on_space):
            return
        self._config.trigger_on_lock = v
        self._save_cfg()

    @Property(bool, notify=configChanged)
    def triggerOnSpace(self) -> bool:
        return self._config.trigger_on_space

    @triggerOnSpace.setter
    def triggerOnSpace(self, v: bool) -> None:
        v = bool(v)
        if not v and not (self._config.trigger_on_wake or self._config.trigger_on_lock):
            return
        self._config.trigger_on_space = v
        self._save_cfg()

    @Property(float, notify=configChanged)
    def matchThreshold(self) -> float:
        return float(self._config.match_threshold)

    @matchThreshold.setter
    def matchThreshold(self, v: float) -> None:
        self._config.match_threshold = round(max(0.50, min(0.80, float(v))), 2)
        self._save_cfg()

    @Property(bool, notify=configChanged)
    def fartherDistance(self) -> bool:
        return self._config.farther_distance

    @fartherDistance.setter
    def fartherDistance(self, v: bool) -> None:
        self._config.farther_distance = bool(v)
        self._save_cfg()

    @Property(bool, notify=configChanged)
    def playUnlockSound(self) -> bool:
        return self._config.play_unlock_sound

    @playUnlockSound.setter
    def playUnlockSound(self, v: bool) -> None:
        self._config.play_unlock_sound = bool(v)
        self._save_cfg()

    # --- Liveness ---
    @Property(str, notify=configChanged)
    def livenessMode(self) -> str:
        return self._config.liveness_mode

    @livenessMode.setter
    def livenessMode(self, mode: str) -> None:
        if mode in ("off", "light", "heavy"):
            self._config.liveness_mode = mode
            if self._lab_worker is not None:
                self._lab_worker.set_liveness_mode(mode)
            self._save_cfg()

    # --- Appearance & Edge Light ---
    @Property(str, notify=configChanged)
    def animationColor(self) -> str:
        return self._config.animation_color

    @animationColor.setter
    def animationColor(self, hex_color: str) -> None:
        self._config.animation_color = str(hex_color)
        self._save_cfg()

    @Property(bool, notify=configChanged)
    def edgeLightEnabled(self) -> bool:
        return self._config.edge_light_enabled

    @edgeLightEnabled.setter
    def edgeLightEnabled(self, v: bool) -> None:
        self._config.edge_light_enabled = bool(v)
        self._save_cfg()

    @Property(str, notify=configChanged)
    def edgeLightSensitivity(self) -> str:
        return self._config.edge_light_sensitivity

    @edgeLightSensitivity.setter
    def edgeLightSensitivity(self, v: str) -> None:
        if v in ("normal", "sensitive"):
            self._config.edge_light_sensitivity = v
            self._config.edge_light_threshold = 0.36 if v == "sensitive" else 0.28
            self._save_cfg()

    # --- Places ---
    @Property(bool, notify=configChanged)
    def trustedPlacesEnabled(self) -> bool:
        return self._config.trusted_places_enabled

    @trustedPlacesEnabled.setter
    def trustedPlacesEnabled(self, v: bool) -> None:
        self._config.trusted_places_enabled = bool(v)
        self._save_cfg()

    @Property("QVariantList", notify=placesChanged)
    def trustedSsids(self) -> List[str]:
        return list(self._config.trusted_ssids)

    @Property(bool, notify=configChanged)
    def placesShowLockNotice(self) -> bool:
        return self._config.places_show_lock_notice

    @placesShowLockNotice.setter
    def placesShowLockNotice(self, v: bool) -> None:
        self._config.places_show_lock_notice = bool(v)
        self._save_cfg()

    @Property(str, notify=placesChanged)
    def activeWifiSsid(self) -> str:
        return self._active_wifi

    @Slot()
    def detectCurrentWifi(self) -> None:
        self._active_wifi = get_active_wifi_ssid() or ""
        self.placesChanged.emit()

    @Slot()
    def addCurrentWifi(self) -> None:
        self.detectCurrentWifi()
        if self._active_wifi:
            self.addTrustedSsid(self._active_wifi)

    @Slot(str)
    def addTrustedSsid(self, ssid: str) -> None:
        clean = (ssid or "").strip()
        if not clean:
            return
        if clean not in self._config.trusted_ssids:
            self._config.trusted_ssids.append(clean)
            self._save_cfg()
            self.placesChanged.emit()

    @Slot(str)
    def removeTrustedSsid(self, ssid: str) -> None:
        if ssid in self._config.trusted_ssids:
            self._config.trusted_ssids = [s for s in self._config.trusted_ssids if s != ssid]
            self._save_cfg()
            self.placesChanged.emit()

    # --- Camera & Display ---
    @Property("QVariantList", notify=devicesChanged)
    def cameras(self) -> List[dict]:
        return self._cameras

    @Property("QVariantList", notify=devicesChanged)
    def displays(self) -> List[str]:
        return self._displays

    @Property(int, notify=configChanged)
    def defaultCameraIndex(self) -> int:
        return int(self._config.default_camera_index)

    @defaultCameraIndex.setter
    def defaultCameraIndex(self, idx: int) -> None:
        self._config.default_camera_index = int(idx)
        self._save_cfg()

    @Property(int, notify=configChanged)
    def builtinDisplayCameraIndex(self) -> int:
        return int(self._config.builtin_display_camera_index)

    @builtinDisplayCameraIndex.setter
    def builtinDisplayCameraIndex(self, idx: int) -> None:
        self._config.builtin_display_camera_index = int(idx)
        self._save_cfg()

    @Property(int, notify=configChanged)
    def externalDisplayCameraIndex(self) -> int:
        return int(self._config.external_display_camera_index)

    @externalDisplayCameraIndex.setter
    def externalDisplayCameraIndex(self, idx: int) -> None:
        self._config.external_display_camera_index = int(idx)
        self._save_cfg()

    @Property(str, notify=configChanged)
    def preferredDisplayName(self) -> str:
        return self._config.preferred_display_name

    @preferredDisplayName.setter
    def preferredDisplayName(self, name: str) -> None:
        self._config.preferred_display_name = str(name)
        self._save_cfg()

    @Slot()
    def refreshDevices(self) -> None:
        self._cameras = _enumerate_cameras()
        self._displays = self._query_displays()
        self.devicesChanged.emit()

    # --- Security & Data ---
    @Property(int, notify=configChanged)
    def autoLockDays(self) -> int:
        return int(self._config.auto_lock_days)

    @autoLockDays.setter
    def autoLockDays(self, days: int) -> None:
        if days in (0, 7, 14, 30):
            self._config.auto_lock_days = int(days)
            self._save_cfg()

    @Slot()
    def clearAllData(self) -> None:
        self.stopFaceLab()
        self.store.clear_all_data()
        self._config = GlanceConfig()
        self.refreshIdentities()
        self.placesChanged.emit()
        self.configChanged.emit()

    # --- About 5-tap Easter Egg & Face Lab ---
    @Property(bool, notify=faceLabChanged)
    def faceLabUnlocked(self) -> bool:
        return self._face_lab_unlocked

    @Property(int, notify=faceLabChanged)
    def aboutIconTapCount(self) -> int:
        return self._about_tap_count

    @Slot()
    def tapAboutIcon(self) -> None:
        now = time.monotonic()
        if (now - self._last_about_tap) > 1.5:
            self._about_tap_count = 0
        self._last_about_tap = now
        self._about_tap_count += 1
        if self._about_tap_count >= 5:
            self._face_lab_unlocked = True
            self._about_tap_count = 0
        self.faceLabChanged.emit()

    @Property(bool, notify=faceLabChanged)
    def faceLabRunning(self) -> bool:
        return self._lab_running

    @Property(int, notify=labFrameSeqChanged)
    def labFrameSeq(self) -> int:
        return self._lab_frame_seq

    @Property(bool, notify=faceLabChanged)
    def labFaceDetected(self) -> bool:
        return self._lab_face_detected

    @Property(float, notify=faceLabChanged)
    def labSimilarity(self) -> float:
        return self._lab_similarity

    @Property(str, notify=faceLabChanged)
    def labMatchedName(self) -> str:
        return self._lab_matched_name

    @Property(float, notify=faceLabChanged)
    def labLivenessScore(self) -> float:
        return self._lab_liveness_score

    @Property(bool, notify=faceLabChanged)
    def labLivenessPassed(self) -> bool:
        return self._lab_liveness_passed

    @Property(float, notify=faceLabChanged)
    def labLuminance(self) -> float:
        return self._lab_luminance

    @Property(bool, notify=faceLabChanged)
    def labIsLowLight(self) -> bool:
        return self._lab_low_light

    @Property(float, notify=faceLabChanged)
    def labFps(self) -> float:
        return self._lab_fps

    @Slot()
    def startFaceLab(self) -> None:
        if self._lab_running:
            return
        self._lab_worker = _FaceLabWorker(self.store, camera_index=self._config.default_camera_index)
        self._lab_worker.set_liveness_mode(self._config.liveness_mode)
        self._lab_worker.metrics_ready.connect(self._on_lab_metrics)
        self._lab_worker.finished.connect(self._on_lab_finished)
        self._lab_running = True
        self._lab_worker.start()
        self.faceLabChanged.emit()

    @Slot()
    def stopFaceLab(self) -> None:
        if self._lab_worker is not None:
            self._lab_worker.stop()
            self._lab_worker.wait(1500)
            self._lab_worker = None
        if self._lab_running:
            self._lab_running = False
            self.faceLabChanged.emit()

    def _on_lab_finished(self) -> None:
        self._lab_running = False
        self.faceLabChanged.emit()

    def _on_lab_metrics(self, frame, m: dict) -> None:
        self.image_provider.update_bgr_frame(frame)
        self._lab_frame_seq += 1
        self.labFrameSeqChanged.emit()

        self._lab_face_detected = bool(m["face_detected"])
        self._lab_similarity = float(m["similarity"])
        self._lab_matched_name = str(m["matched_name"])
        self._lab_liveness_score = float(m["liveness_score"])
        self._lab_liveness_passed = bool(m["liveness_passed"])
        self._lab_luminance = float(m["luminance"])
        self._lab_low_light = bool(m["is_low_light"])
        self._lab_fps = float(m["fps"])
        self.faceLabChanged.emit()
