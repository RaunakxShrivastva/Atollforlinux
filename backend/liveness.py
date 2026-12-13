"""Liveness analyzer for Glance-Linux (Off / Light / Heavy).

Mirrors Glance's rolling 2.0-second window liveness pipeline:
- off:   bypasses liveness gate immediately.
- light: blink (EAR dip) or natural micro-movement (yaw/pitch/nose jitter).
- heavy: 3D landmark parallax (nose-to-eye depth shift under head motion) + screen glare / edge anti-spoof.
"""

from __future__ import annotations

import time
from collections import deque
from dataclasses import dataclass
from typing import Deque, Optional


@dataclass
class LivenessFrame:
    timestamp: float
    yaw: float
    pitch: float
    ear: float  # Eye Aspect Ratio
    nose_parallax: float  # 3D z-depth / nose-bridge offset relative to eye plane
    glare_score: float  # 0..1 screen specular/moiré spoof cue (higher = more suspicious)
    edge_score: float  # 0..1 rectangular screen bezel / edge sharpness cue


@dataclass
class LivenessSnapshot:
    passed: bool
    score: float
    reason: str
    blink_detected: bool
    micro_movement: float
    parallax_delta: float
    spoof_risk: float


class LivenessAnalyzer:
    """Rolling-window liveness evaluator."""

    def __init__(self, window_sec: float = 2.0) -> None:
        self.window_sec = window_sec
        self.frames: Deque[LivenessFrame] = deque()
        self._blink_seen = False

    def reset(self) -> None:
        self.frames.clear()
        self._blink_seen = False

    def observe(self, frame: LivenessFrame, mode: str = "light") -> LivenessSnapshot:
        mode = (mode or "light").lower()
        now = frame.timestamp
        self.frames.append(frame)
        while self.frames and (now - self.frames[0].timestamp) > self.window_sec:
            self.frames.popleft()

        if mode == "off":
            return LivenessSnapshot(
                passed=True,
                score=1.0,
                reason="liveness_off",
                blink_detected=False,
                micro_movement=0.0,
                parallax_delta=0.0,
                spoof_risk=0.0,
            )

        if len(self.frames) < 3:
            return LivenessSnapshot(
                passed=False,
                score=0.0,
                reason="gathering_frames",
                blink_detected=False,
                micro_movement=0.0,
                parallax_delta=0.0,
                spoof_risk=0.0,
            )

        ears = [f.ear for f in self.frames]
        yaws = [f.yaw for f in self.frames]
        pitches = [f.pitch for f in self.frames]
        parallaxes = [f.nose_parallax for f in self.frames]
        glares = [f.glare_score for f in self.frames]
        edges = [f.edge_score for f in self.frames]

        ear_min, ear_max = min(ears), max(ears)
        if ear_min < 0.21 and (ear_max - ear_min) > 0.045:
            self._blink_seen = True

        yaw_span = max(yaws) - min(yaws)
        pitch_span = max(pitches) - min(pitches)
        micro_movement = max(yaw_span, pitch_span)
        parallax_delta = max(parallaxes) - min(parallaxes)
        spoof_risk = min(1.0, 0.65 * (sum(glares) / len(glares)) + 0.35 * (sum(edges) / len(edges)))

        if mode == "light":
            # Pass if blink OR subtle natural head micro-movement (> 0.6 deg) without extreme spoof glare
            alive = self._blink_seen or micro_movement >= 0.6
            passed = alive and spoof_risk < 0.85
            score = 1.0 if passed else min(0.9, (micro_movement / 0.6) * 0.7)
            reason = "ok" if passed else ("spoof_risk" if spoof_risk >= 0.85 else "waiting_micro_motion_or_blink")
            return LivenessSnapshot(
                passed=passed,
                score=float(score),
                reason=reason,
                blink_detected=self._blink_seen,
                micro_movement=float(micro_movement),
                parallax_delta=float(parallax_delta),
                spoof_risk=float(spoof_risk),
            )

        # Heavy mode: requires 3D nose parallax + motion/blink + low screen glare/edge spoof risk
        motion_ok = self._blink_seen or micro_movement >= 1.1
        parallax_ok = parallax_delta >= 0.004 or (self._blink_seen and micro_movement >= 0.5)
        anti_spoof_ok = spoof_risk < 0.55
        passed = motion_ok and parallax_ok and anti_spoof_ok
        score = 0.0
        if motion_ok:
            score += 0.4
        if parallax_ok:
            score += 0.4
        if anti_spoof_ok:
            score += 0.2
        reason = "ok" if passed else (
            "spoof_detected" if not anti_spoof_ok else ("need_3d_parallax" if not parallax_ok else "need_motion_or_blink")
        )
        return LivenessSnapshot(
            passed=passed,
            score=float(score),
            reason=reason,
            blink_detected=self._blink_seen,
            micro_movement=float(micro_movement),
            parallax_delta=float(parallax_delta),
            spoof_risk=float(spoof_risk),
        )
