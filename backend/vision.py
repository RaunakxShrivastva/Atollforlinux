"""Vision engine for Glance-Linux: OpenCV + InsightFace (512-dim ArcFace) + MediaPipe Face Landmarker.

Measures average luminance for Edge Light (`is_low_light`), extracts 512-dim ArcFace
embeddings, computes yaw/pitch/EAR/3D nose parallax and screen glare/edge anti-spoof
cues, and maps head orientation to the 9 Glance enrollment directions. Never saves raw frames.
"""

from __future__ import annotations

import math
import time
import urllib.request
from dataclasses import dataclass
from pathlib import Path
from typing import List, Optional, Tuple

import cv2
import mediapipe as mp
import numpy as np
from insightface.app import FaceAnalysis

from backend.liveness import LivenessFrame

MODEL_DIR = Path.home() / ".local" / "share" / "atoll-glance" / "models"
LANDMARKER_TASK = MODEL_DIR / "face_landmarker.task"
LANDMARKER_URL = (
    "https://storage.googleapis.com/mediapipe-models/face_landmarker/"
    "face_landmarker/float16/1/face_landmarker.task"
)

# MediaPipe 478-landmark eye indices for Eye Aspect Ratio (EAR)
LEFT_EYE_IDX = (33, 160, 158, 133, 153, 144)
RIGHT_EYE_IDX = (362, 385, 387, 263, 373, 380)


@dataclass
class FaceObservation:
    face_detected: bool
    luminance: float
    is_low_light: bool
    embedding: Optional[np.ndarray]  # 512-dim L2-normalized float32
    quality: float
    bbox: Optional[Tuple[int, int, int, int]]
    yaw: float
    pitch: float
    pose_direction: str
    liveness_frame: Optional[LivenessFrame]


def compute_average_luminance(bgr_frame: np.ndarray) -> float:
    """Port of EdgeLightController.averageLuma: 0.0 (black) to 1.0 (white)."""
    small = cv2.resize(bgr_frame, (64, 36), interpolation=cv2.INTER_AREA)
    # BGR -> Rec.709 luminance
    b = small[:, :, 0].astype(np.float32) / 255.0
    g = small[:, :, 1].astype(np.float32) / 255.0
    r = small[:, :, 2].astype(np.float32) / 255.0
    luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
    return float(np.mean(luma))


def classify_pose_9dir(yaw: float, pitch: float) -> str:
    """Map yaw/pitch (degrees) to Glance's 9 enrollment directions."""
    # Thresholds tuned for natural webcam head turns
    dead_yaw = 7.0
    dead_pitch = 6.0
    if abs(yaw) < dead_yaw and abs(pitch) < dead_pitch:
        return "center"
    # Horizontal: left/right; Vertical: top/bottom
    h = "left" if yaw <= -dead_yaw else ("right" if yaw >= dead_yaw else "")
    v = "top" if pitch <= -dead_pitch else ("bottom" if pitch >= dead_pitch else "")
    if v and h:
        return v + h[0].upper() + h[1:]  # topLeft, topRight, bottomLeft, bottomRight
    return v or h or "center"


def _ear_from_landmarks(lms, idxs: Tuple[int, ...]) -> float:
    p1, p2, p3, p4, p5, p6 = [lms[i] for i in idxs]
    v1 = math.hypot(p2.x - p6.x, p2.y - p6.y)
    v2 = math.hypot(p3.x - p5.x, p3.y - p5.y)
    h = math.hypot(p1.x - p4.x, p1.y - p4.y)
    return (v1 + v2) / (2.0 * max(h, 1e-5))


def _glare_and_edge_cues(bgr_frame: np.ndarray, bbox: Tuple[int, int, int, int]) -> Tuple[float, float]:
    """Estimate screen specular glare and sharp rectangular bezel edge cues inside/around face ROI."""
    h_img, w_img = bgr_frame.shape[:2]
    x1, y1, x2, y2 = bbox
    pad_x = int((x2 - x1) * 0.2)
    pad_y = int((y2 - y1) * 0.2)
    rx1, ry1 = max(0, x1 - pad_x), max(0, y1 - pad_y)
    rx2, ry2 = min(w_img, x2 + pad_x), min(h_img, y2 + pad_y)
    roi = bgr_frame[ry1:ry2, rx1:rx2]
    if roi.size == 0:
        return 0.0, 0.0

    hsv = cv2.cvtColor(roi, cv2.COLOR_BGR2HSV)
    v = hsv[:, :, 2].astype(np.float32) / 255.0
    s = hsv[:, :, 1].astype(np.float32) / 255.0
    med_v = float(np.median(v))
    # High brightness + low saturation specular sheen relative to median skin luma (GlareCueExtractor)
    sheen_mask = (v > min(0.95, med_v + 0.28)) & (s < 0.22)
    glare_score = min(1.0, float(np.mean(sheen_mask)) * 8.0)

    gray = cv2.cvtColor(roi, cv2.COLOR_BGR2GRAY)
    edges = cv2.Canny(gray, 80, 180)
    # Screen moiré / bezel edges produce unusually dense crisp lines around perimeter
    edge_density = float(np.mean(edges > 0))
    edge_score = min(1.0, max(0.0, (edge_density - 0.08) * 4.5))
    return glare_score, edge_score


class VisionEngine:
    """Manages webcam capture, InsightFace ArcFace embeddings, and MediaPipe Face Landmarker."""

    def __init__(self, camera_index: int = 0, low_light_threshold: float = 0.28) -> None:
        self.camera_index = camera_index
        self.low_light_threshold = low_light_threshold
        self._cap: Optional[cv2.VideoCapture] = None
        self._dark_samples = 0
        self._is_low_light = False

        # InsightFace (512-dim ArcFace)
        self._face_app = FaceAnalysis(
            name="buffalo_s",
            providers=["CPUExecutionProvider"],
        )
        self._face_app.prepare(ctx_id=-1, det_size=(320, 320))

        # MediaPipe FaceLandmarker (tasks API in mediapipe 1.x)
        self._landmarker = self._init_landmarker()

    def _init_landmarker(self):
        MODEL_DIR.mkdir(parents=True, exist_ok=True)
        if not LANDMARKER_TASK.exists():
            try:
                urllib.request.urlretrieve(LANDMARKER_URL, str(LANDMARKER_TASK))
            except Exception:
                return None
        try:
            base_opts = mp.tasks.BaseOptions(model_asset_path=str(LANDMARKER_TASK))
            opts = mp.tasks.vision.FaceLandmarkerOptions(
                base_options=base_opts,
                running_mode=mp.tasks.vision.RunningMode.IMAGE,
                num_faces=1,
                output_face_blendshapes=False,
                output_facial_transformation_matrixes=False,
            )
            return mp.tasks.vision.FaceLandmarker.create_from_options(opts)
        except Exception:
            return None

    def open_camera(self) -> bool:
        if self._cap is not None and self._cap.isOpened():
            return True
        cap = cv2.VideoCapture(self.camera_index)
        if not cap.isOpened():
            return False
        cap.set(cv2.CAP_PROP_FRAME_WIDTH, 640)
        cap.set(cv2.CAP_PROP_FRAME_HEIGHT, 480)
        cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)
        self._cap = cap
        self._dark_samples = 0
        self._is_low_light = False
        return True

    def close_camera(self) -> None:
        if self._cap is not None:
            try:
                self._cap.release()
            finally:
                self._cap = None

    def read_and_process(self) -> Optional[FaceObservation]:
        if self._cap is None or not self._cap.isOpened():
            return None
        ok, frame = self._cap.read()
        if not ok or frame is None:
            return None

        now = time.monotonic()
        luma = compute_average_luminance(frame)
        if luma < self.low_light_threshold:
            self._dark_samples += 1
        else:
            self._dark_samples = 0
        self._is_low_light = self._dark_samples >= 3

        faces = self._face_app.get(frame)
        if not faces:
            return FaceObservation(
                face_detected=False,
                luminance=luma,
                is_low_light=self._is_low_light,
                embedding=None,
                quality=0.0,
                bbox=None,
                yaw=0.0,
                pitch=0.0,
                pose_direction="center",
                liveness_frame=None,
            )

        # Pick largest face
        face = max(faces, key=lambda f: (f.bbox[2] - f.bbox[0]) * (f.bbox[3] - f.bbox[1]))
        x1, y1, x2, y2 = [int(v) for v in face.bbox]
        emb = getattr(face, "normed_embedding", None)
        if emb is not None:
            emb = np.asarray(emb, dtype=np.float32)
            norm = float(np.linalg.norm(emb))
            if norm > 1e-6:
                emb = emb / norm

        quality = float(getattr(face, "det_score", 0.0))
        yaw, pitch, ear, nose_parallax = self._extract_landmarks(frame, face)
        glare_score, edge_score = _glare_and_edge_cues(frame, (x1, y1, x2, y2))
        pose_dir = classify_pose_9dir(yaw, pitch)

        lf = LivenessFrame(
            timestamp=now,
            yaw=yaw,
            pitch=pitch,
            ear=ear,
            nose_parallax=nose_parallax,
            glare_score=glare_score,
            edge_score=edge_score,
        )
        return FaceObservation(
            face_detected=True,
            luminance=luma,
            is_low_light=self._is_low_light,
            embedding=emb,
            quality=quality,
            bbox=(x1, y1, x2, y2),
            yaw=yaw,
            pitch=pitch,
            pose_direction=pose_dir,
            liveness_frame=lf,
        )

    def _extract_landmarks(self, bgr_frame: np.ndarray, face) -> Tuple[float, float, float, float]:
        """Extract (yaw_deg, pitch_deg, ear, nose_parallax) via MediaPipe FaceLandmarker or 5-pt fallback."""
        if self._landmarker is not None:
            try:
                rgb = cv2.cvtColor(bgr_frame, cv2.COLOR_BGR2RGB)
                mp_img = mp.Image(image_format=mp.ImageFormat.SRGB, data=rgb)
                res = self._landmarker.detect(mp_img)
                if res.face_landmarks:
                    lms = res.face_landmarks[0]
                    # Nose tip (1), left eye outer (33), right eye outer (263), chin (152), forehead (10)
                    nose = lms[1]
                    le = lms[33]
                    re = lms[263]
                    eye_mid_x = 0.5 * (le.x + re.x)
                    eye_mid_y = 0.5 * (le.y + re.y)
                    eye_dist = max(1e-4, math.hypot(re.x - le.x, re.y - le.y))
                    yaw = ((nose.x - eye_mid_x) / eye_dist) * 65.0
                    pitch = (((nose.y - eye_mid_y) / eye_dist) - 0.32) * 55.0
                    ear = 0.5 * (_ear_from_landmarks(lms, LEFT_EYE_IDX) + _ear_from_landmarks(lms, RIGHT_EYE_IDX))
                    nose_parallax = float(abs(nose.z) + abs(nose.x - eye_mid_x) * 0.15)
                    return float(yaw), float(pitch), float(ear), float(nose_parallax)
            except Exception:
                pass

        # Geometric fallback from InsightFace 5-point keypoints (left_eye, right_eye, nose, mouth_l, mouth_r)
        kps = getattr(face, "kps", None)
        if kps is not None and len(kps) >= 3:
            le, re, nose = kps[0], kps[1], kps[2]
            eye_mid_x = 0.5 * (le[0] + re[0])
            eye_mid_y = 0.5 * (le[1] + re[1])
            eye_dist = max(1.0, math.hypot(re[0] - le[0], re[1] - le[1]))
            yaw = float(((nose[0] - eye_mid_x) / eye_dist) * 65.0)
            pitch = float((((nose[1] - eye_mid_y) / eye_dist) - 0.35) * 55.0)
            return yaw, pitch, 0.28, abs(yaw) * 0.001
        return 0.0, 0.0, 0.28, 0.0
