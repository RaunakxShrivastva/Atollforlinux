"""Standalone runner & verifier for Glance-Linux Phase 3 (SettingsWindow.qml).

Usage:
    .venv/bin/python main_settings.py              # Interactive Settings window
    .venv/bin/python main_settings.py --self-test  # Automated headless verification of QML & all controllers
"""

from __future__ import annotations

import os
import sys
import tempfile
from pathlib import Path

from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine

ROOT_DIR = Path(__file__).resolve().parent
SETTINGS_QML_URL = QUrl.fromLocalFile(str(ROOT_DIR / "qml" / "settings" / "SettingsWindow.qml"))

from backend.enrollment import CameraImageProvider, EnrollmentController
from backend.settings_controller import SettingsController
from backend.storage import SecureFaceStore


def run_self_test() -> int:
    os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
    app = QGuiApplication(sys.argv)

    with tempfile.TemporaryDirectory() as tmpdir:
        store = SecureFaceStore(store_path=Path(tmpdir) / "faces.enc")
        provider = CameraImageProvider()
        settings_ctrl = SettingsController(image_provider=provider, store=store)
        enroll_ctrl = EnrollmentController(image_provider=provider, store=store)

        engine = QQmlApplicationEngine()
        warnings = []
        engine.warnings.connect(lambda w: warnings.extend(w))
        engine.addImageProvider("glancecam", provider)
        engine.rootContext().setContextProperty("settingsCtrl", settings_ctrl)
        engine.rootContext().setContextProperty("enrollCtrl", enroll_ctrl)
        engine.load(SETTINGS_QML_URL)

        if not engine.rootObjects():
            print("FAIL: SettingsWindow.qml failed to load:", [w.toString() for w in warnings])
            return 1
        if warnings:
            print("FAIL: QML warnings:", [w.toString() for w in warnings])
            return 1

        win = engine.rootObjects()[0]

        # Test switching through all 8 tabs
        for idx in range(8):
            win.setProperty("currentTab", idx)
            app.processEvents()

        # Test Unlock & Triggers, Liveness, Appearance, Places, Camera & Display, Security
        settings_ctrl.matchThreshold = 0.68
        settings_ctrl.fartherDistance = True
        settings_ctrl.livenessMode = "heavy"
        settings_ctrl.animationColor = "#30D158"
        settings_ctrl.edgeLightSensitivity = "sensitive"
        settings_ctrl.addTrustedSsid("Atoll-Test-WiFi")
        assert "Atoll-Test-WiFi" in settings_ctrl.trustedSsids
        settings_ctrl.autoLockDays = 14

        # Verify persistence reload
        reloaded = store.load_config()
        assert reloaded.match_threshold == 0.68
        assert reloaded.liveness_mode == "heavy"
        assert "Atoll-Test-WiFi" in reloaded.trusted_ssids
        assert reloaded.auto_lock_days == 14

        # Test 5-tap About icon Easter egg -> unlocks Face Lab
        assert not settings_ctrl.faceLabUnlocked
        for _ in range(5):
            settings_ctrl.tapAboutIcon()
        assert settings_ctrl.faceLabUnlocked, "Expected 5 taps on About icon to unlock Face Lab"
        win.setProperty("currentTab", 8)
        app.processEvents()

        settings_ctrl.stopFaceLab()
        enroll_ctrl.stop()
        print("PASS: SettingsWindow.qml loaded (0 warnings), all tabs, Places SSID, and 5-tap Face Lab verified.")
        return 0


def main() -> int:
    if "--self-test" in sys.argv:
        return run_self_test()

    app = QGuiApplication(sys.argv)
    provider = CameraImageProvider()
    settings_ctrl = SettingsController(image_provider=provider)
    enroll_ctrl = EnrollmentController(image_provider=provider)

    engine = QQmlApplicationEngine()
    engine.addImageProvider("glancecam", provider)
    engine.rootContext().setContextProperty("settingsCtrl", settings_ctrl)
    engine.rootContext().setContextProperty("enrollCtrl", enroll_ctrl)
    engine.load(SETTINGS_QML_URL)

    if not engine.rootObjects():
        return 1

    app.aboutToQuit.connect(settings_ctrl.stopFaceLab)
    app.aboutToQuit.connect(enroll_ctrl.stop)
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
