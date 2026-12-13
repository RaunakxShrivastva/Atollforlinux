"""Enrollment controller & zero-lag QQuickImageProvider for Glance-Linux Phase 2."""

from __future__ import annotations

import math
import time
from typing import Dict, List, Optional

import cv2
import numpy as np
from PySide6.QtCore import Property, QObject, QThread, QTimer, Signal, Slot
from PySide6.QtGui import QImage
from PySide6.QtQuick import QQuickImageProvider

from backend.storage import ENROLLMENT_POSES, FaceSample, SecureFaceStore
from backend.vision import VisionEngine, classify_pose_9dir

POSE_PROMPTS: Dict[str, str] = {
    "center": "Look Center",
    "left": "Turn Left",
    "topLeft": "Look Up-Left",
    "top": "Look Up",
    "topRight": "Look Up-Right",
    "right": "Turn Right",
    "bottomRight": "Look Down-Right",
    "bottom": "Look Down",
    "bottomLeft": "Look Down-Left",
}


class CameraImageProvider(QQuickImageProvider):
    """Serves mirrored live camera frames in-memory to QML with zero disk I/O."""

    def __init__(self) -> None:
        super().__init__(QQuickImageProvider.ImageType.Image)
        self._image = QImage(320, 320, QImage.Format.Format_RGB888)
        self._image.fill(0x141418)

    def update_bgr_frame(self, bgr: np.ndarray) -> None:
        # Mirror horizontally like macOS selfie preview and center-crop to square
        h, w = bgr.shape[:2]
        side = min(h, w)
        y0 = (h - side) // 2
        x0 = (w - side) // 2
        sq = cv2.flip(bgr[y0 : y0 + side, x0 : x0 + side], 1)
        rgb = cv2.cvtColor(sq, cv2.COLOR_BGR2RGB)
        qimg = QImage(rgb.data, side, side, side * 3, QImage.Format.Format_RGB888).copy()
        self._image = qimg

    def requestImage(self, id: str, size, requestedSize):  # noqa: N802
        return self._image


class _EnrollCameraWorker(QThread):
    frame_ready = Signal(object, object)  # (bgr_frame, FaceObservation)

    def __init__(self, vision: VisionEngine, parent: Optional[QObject] = None) -> None:
        super().__init__(parent)
        self.vision = vision
        self._running = False

    def stop(self) -> None:
        self._running = False

    def run(self) -> None:
        self._running = True
        if not self.vision.open_camera():
            self._running = False
            return
        try:
            while self._running:
                if self.vision._cap is None or not self.vision._cap.isOpened():
                    break
                ok, frame = self.vision._cap.read()
                if not ok or frame is None:
                    self.msleep(15)
                    continue
                # Run inference on the grabbed frame via VisionEngine internals
                now = time.monotonic()
                faces = self.vision._face_app.get(frame)
                obs_data = {
                    "face_detected": False,
                    "yaw": 0.0,
                    "pitch": 0.0,
                    "pose": "center",
                    "embedding": None,
                    "quality": 0.0,
                }
                if faces:
                    face = max(faces, key=lambda f: (f.bbox[2] - f.bbox[0]) * (f.bbox[3] - f.bbox[1]))
                    emb = getattr(face, "normed_embedding", None)
                    if emb is not None:
                        emb = np.asarray(emb, dtype=np.float32)
                        n = float(np.linalg.norm(emb))
                        if n > 1e-6:
                            emb = emb / n
                    yaw, pitch, _, _ = self.vision._extract_landmarks(frame, face)
                    # Mirror yaw so turning physically left moves left on mirrored preview
                    yaw = -yaw
                    obs_data = {
                        "face_detected": True,
                        "yaw": yaw,
                        "pitch": pitch,
                        "pose": classify_pose_9dir(yaw, pitch),
                        "embedding": emb,
                        "quality": float(getattr(face, "det_score", 0.0)),
                    }
                self.frame_ready.emit(frame, obs_data)
                self.msleep(16)
        finally:
            self.vision.close_camera()
            self._running = False


class EnrollmentController(QObject):
    """Drives 9-direction Glance enrollment from either Real Webcam or Dummy Sliders."""

    frameSeqChanged = Signal()
    headPoseChanged = Signal()
    capturedChanged = Signal()
    modeChanged = Signal()
    statusChanged = Signal()

    def __init__(
        self,
        image_provider: CameraImageProvider,
        store: Optional[SecureFaceStore] = None,
        vision: Optional[VisionEngine] = None,
        parent: Optional[QObject] = None,
    ) -> None:
        super().__init__(parent)
        self.image_provider = image_provider
        self.store = store or SecureFaceStore()
        self._vision = vision
        self._worker: Optional[_EnrollCameraWorker] = None

        self._use_dummy = True
        self._head_yaw = 0.0
        self._head_pitch = 0.0
        self._frame_seq = 0
        self._face_detected = False
        self._captured: Dict[str, FaceSample] = {}
        self._active_zone = "center"
        self._identity_name = "Raunak"
        self._saved_ok = False
        self._prompt_text = "Look Center"

        # Dwell timer in dummy slider mode so sliding smoothly into a zone captures it cleanly
        self._dwell_zone: Optional[str] = None
        self._dwell_since: float = 0.0

    @Property(bool, notify=modeChanged)
    def useDummySliders(self) -> bool:
        return self._use_dummy

    @useDummySliders.setter
    def useDummySliders(self, v: bool) -> None:
        v = bool(v)
        if v == self._use_dummy:
            return
        self._use_dummy = v
        self.modeChanged.emit()
        if v:
            self._stop_camera()
        else:
            self._start_camera()

    @Property(float, notify=headPoseChanged)
    def headYaw(self) -> float:
        return self._head_yaw

    @Property(float, notify=headPoseChanged)
    def headPitch(self) -> float:
        return self._head_pitch

    @Property(int, notify=frameSeqChanged)
    def frameSeq(self) -> int:
        return self._frame_seq

    @Property(bool, notify=headPoseChanged)
    def faceDetected(self) -> bool:
        return self._face_detected

    @Property(list, notify=capturedChanged)
    def capturedPoses(self) -> List[str]:
        return list(self._captured.keys())

    @Property(bool, notify=capturedChanged)
    def centerCaptured(self) -> bool:
        return "center" in self._captured

    @Property(bool, notify=capturedChanged)
    def allCaptured(self) -> bool:
        return len(self._captured) >= len(ENROLLMENT_POSES)

    @Property(str, notify=headPoseChanged)
    def activeZone(self) -> str:
        return self._active_zone

    @Property(str, notify=statusChanged)
    def promptText(self) -> str:
        return self._prompt_text

    @Property(str, notify=statusChanged)
    def identityName(self) -> str:
        return self._identity_name

    @identityName.setter
    def identityName(self, v: str) -> None:
        if v != self._identity_name:
            self._identity_name = v
            self.statusChanged.emit()

    @Property(bool, notify=statusChanged)
    def savedOk(self) -> bool:
        return self._saved_ok

    def _start_camera(self) -> None:
        if self._worker is not None and self._worker.isRunning():
            return
        if self._vision is None:
            self._vision = VisionEngine()
        worker = _EnrollCameraWorker(self._vision, parent=self)
        worker.frame_ready.connect(self._on_camera_frame)
        self._worker = worker
        worker.start()

    def _stop_camera(self) -> None:
        if self._worker is not None and self._worker.isRunning():
            self._worker.stop()
            self._worker.wait(3000)
        if self._vision is not None:
            self._vision.close_camera()
        self._worker = None

    @Slot()
    def start(self) -> None:
        if not self._use_dummy:
            self._start_camera()

    @Slot()
    def stop(self) -> None:
        self._stop_camera()

    @Slot()
    def reset(self) -> None:
        self._captured.clear()
        self._saved_ok = False
        self._dwell_zone = None
        self._head_yaw = 0.0
        self._head_pitch = 0.0
        self._active_zone = "center"
        self._prompt_text = "Look Center"
        self.headPoseChanged.emit()
        self.capturedChanged.emit()
        self.statusChanged.emit()

    @Slot(float, float)
    def setDummyInput(self, yaw: float, pitch: float) -> None:
        if not self._use_dummy:
            return
        self._head_yaw = float(yaw)
        self._head_pitch = float(pitch)
        self._face_detected = True
        zone = classify_pose_9dir(self._head_yaw, self._head_pitch)
        self._active_zone = zone
        self.headPoseChanged.emit()
        self._maybe_capture_zone(zone, embedding=None, quality=0.95)

    def _on_camera_frame(self, bgr_frame, obs: dict) -> None:
        if self._use_dummy:
            return
        self.image_provider.update_bgr_frame(bgr_frame)
        self._frame_seq += 1
        self.frameSeqChanged.emit()

        self._face_detected = bool(obs.get("face_detected"))
        if self._face_detected:
            self._head_yaw = float(obs["yaw"])
            self._head_pitch = float(obs["pitch"])
            zone = str(obs["pose"])
            self._active_zone = zone
            self.headPoseChanged.emit()
            self._maybe_capture_zone(zone, embedding=obs.get("embedding"), quality=float(obs.get("quality", 0.9)))
        else:
            self.headPoseChanged.emit()

    def _maybe_capture_zone(self, zone: str, embedding: Optional[np.ndarray], quality: float) -> None:
        if self.allCaptured:
            return
        # Must capture center first (matching Glance OnboardingController)
        if "center" not in self._captured and zone != "center":
            self._update_prompt()
            return
        if zone in self._captured:
            self._update_prompt()
            return

        now = time.monotonic()
        if self._dwell_zone != zone:
            self._dwell_zone = zone
            self._dwell_since = now
            self._update_prompt()
            return

        # Brief 120ms dwell in zone before capturing so sweeping past doesn't misfire
        if (now - self._dwell_since) < 0.12:
            return

        if embedding is None:
            # Deterministic normalized 512-dim test vector in dummy slider mode
            rng = np.random.default_rng(abs(hash(zone)) % (2**31))
            vec = rng.normal(size=512).astype(np.float32)
            vec /= np.linalg.norm(vec)
            emb_list = vec.tolist()
        else:
            emb_list = embedding.tolist()

        self._captured[zone] = FaceSample(embedding=emb_list, pose=zone, quality=quality)
        self.capturedChanged.emit()
        self._update_prompt()

        if self.allCaptured:
            self.saveIdentity(self._identity_name)

    def _update_prompt(self) -> None:
        if self.allCaptured:
            new_prompt = "Face ID Enrolled"
        elif "center" not in self._captured:
            new_prompt = "Look Center"
        else:
            # Prompt for the next uncaptured directional zone
            next_pose = next((p for p in ENROLLMENT_POSES if p not in self._captured), "center")
            new_prompt = POSE_PROMPTS.get(next_pose, "Look Around")
        if new_prompt != self._prompt_text:
            self._prompt_text = new_prompt
            self.statusChanged.emit()

    @Slot(str)
    def saveIdentity(self, name: str) -> None:
        if len(self._captured) < len(ENROLLMENT_POSES):
            return
        clean = (name or "").strip() or "User"
        samples = [self._captured[p] for p in ENROLLMENT_POSES if p in self._captured]
        self.store.add_identity(clean, samples, model_id="buffalo_s")
        self._saved_ok = True
        self.statusChanged.emit()
