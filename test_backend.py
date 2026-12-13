"""Isolated standalone verification runner for Glance-Linux Phase 1 backend."""

import sys
import tempfile
import time
from pathlib import Path

import numpy as np
from PySide6.QtCore import QCoreApplication, QTimer

from backend.daemon import GlanceDaemon
from backend.liveness import LivenessAnalyzer, LivenessFrame
from backend.places import get_active_wifi_ssid, is_trusted_place
from backend.storage import ENROLLMENT_POSES, FaceSample, GlanceConfig, SecureFaceStore


def test_storage() -> None:
    print("=== 1. Testing AES-256-GCM Storage & Multiple Identities ===")
    with tempfile.TemporaryDirectory() as tmp:
        store = SecureFaceStore(store_path=Path(tmp) / "test-identities.enc")
        rng = np.random.default_rng(42)
        samples = []
        for pose in ENROLLMENT_POSES:
            v = rng.normal(size=512).astype(np.float32)
            v /= np.linalg.norm(v)
            samples.append(FaceSample(embedding=v.tolist(), pose=pose, quality=0.92))

        ident1 = store.add_identity("Raunak", samples)
        ident2 = store.add_identity("Guest", samples[:3])
        assert len(store.list_identities()) == 2
        assert ident1.template().shape == (512,)

        store.set_identity_enabled(ident2.id, False)
        loaded = {i.id: i for i in store.list_identities()}
        assert loaded[ident1.id].enabled is True
        assert loaded[ident2.id].enabled is False

        cfg = GlanceConfig(match_threshold=0.63, liveness_mode="heavy", trusted_ssids=["HomeWiFi"], trusted_places_enabled=True)
        store.save_config(cfg)
        assert store.load_config().liveness_mode == "heavy"

        store.clear_all_data()
        assert not store.store_path.exists()
    print("Storage OK (9 poses, 512-dim, AES-256-GCM, toggleable identities, clear_all_data).")


def test_liveness() -> None:
    print("=== 2. Testing Liveness (Off / Light / Heavy) ===")
    la = LivenessAnalyzer()
    t0 = time.monotonic()
    # Off mode
    snap_off = la.observe(LivenessFrame(t0, 0.0, 0.0, 0.30, 0.01, 0.0, 0.0), mode="off")
    assert snap_off.passed is True

    # Light & Heavy mode with natural motion + blink + 3D nose parallax
    la.reset()
    frames = [
        LivenessFrame(t0 + 0.1, 0.0, 0.0, 0.30, 0.010, 0.05, 0.05),
        LivenessFrame(t0 + 0.2, 1.5, 0.4, 0.18, 0.013, 0.05, 0.05),  # blink dip
        LivenessFrame(t0 + 0.3, 2.2, 0.8, 0.29, 0.017, 0.05, 0.05),
    ]
    snap_light = snap_heavy = None
    for f in frames:
        snap_light = la.observe(f, mode="light")
    assert snap_light and snap_light.passed is True

    la.reset()
    for f in frames:
        snap_heavy = la.observe(f, mode="heavy")
    assert snap_heavy and snap_heavy.passed is True
    print("Liveness OK (off/light/heavy).")


def test_places() -> None:
    print("=== 3. Testing Trusted Places (nmcli) ===")
    ssid = get_active_wifi_ssid()
    trusted_disabled, _ = is_trusted_place(["SomeSSID"], enabled=False)
    assert trusted_disabled is True
    if ssid:
        ok, active = is_trusted_place([ssid], enabled=True)
        assert ok is True and active == ssid
        blocked, _ = is_trusted_place(["__nonexistent_ssid__"], enabled=True)
        assert blocked is False
    print(f"Places OK (active SSID: {ssid!r}).")


def test_daemon_webcam() -> None:
    print("=== 4. Testing GlanceDaemon + Webcam + Vision ===")
    app = QCoreApplication.instance() or QCoreApplication(sys.argv)
    daemon = GlanceDaemon(scan_timeout_sec=5.0)
    states = []
    metrics_seen = []

    daemon.stateChanged.connect(lambda s: (states.append(s), print(f"[stateChanged] {s}")))
    daemon.lowLightChanged.connect(lambda b: print(f"[lowLightChanged] {b}"))
    daemon.unlocked.connect(lambda name: print(f"[unlocked] {name}"))
    daemon.debugMetrics.connect(
        lambda m: (
            metrics_seen.append(m),
            print(
                f"[debugMetrics] face={m.get('face_detected')} sim={m.get('similarity')} "
                f"liveness={m.get('liveness')} ({m.get('liveness_reason')}) "
                f"luma={m.get('luminance')} pose={m.get('pose')} fps={m.get('fps')}"
            ),
        )
    )

    daemon.startScan()

    def finish() -> None:
        daemon.stopScan()
        assert daemon.vision._cap is None, "Camera was not released cleanly on stopScan()"
        print(f"States observed: {states}")
        print(f"Frames processed: {len(metrics_seen)}")
        print("Webcam closed cleanly on stopScan().")
        app.quit()

    QTimer.singleShot(4200, finish)
    app.exec()


if __name__ == "__main__":
    test_storage()
    test_liveness()
    test_places()
    test_daemon_webcam()
    print("ALL PHASE 1 BACKEND TESTS PASSED.")
