"""Standalone test runner for Glance-Linux Phase 2 (EnrollmentView.qml).

Usage:
    .venv/bin/python test_enrollment.py              # Interactive window (Dummy Sliders <-> Real Camera)
    .venv/bin/python test_enrollment.py --self-test  # Automated headless verification of QML + 9-zone capture
"""

from __future__ import annotations

import os
import sys
import tempfile
import time
from pathlib import Path

from PySide6.QtCore import QCoreApplication, QTimer, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine

ROOT_DIR = Path(__file__).resolve().parent
ENROLLMENT_QML_URL = QUrl.fromLocalFile(str(ROOT_DIR / "qml" / "enrollment" / "EnrollmentView.qml"))

from backend.enrollment import CameraImageProvider, EnrollmentController
from backend.storage import SecureFaceStore


HARNESS_QML = f"""
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Window {{
    id: win
    width: 400
    height: 620
    visible: true
    title: "Glance-Linux Phase 2 — Enrollment Test"
    color: "#0D0D10"

    onClosing: enrollCtrl.stop()

    // Keep feeding dummy slider values so holding steady for 120ms captures the zone
    Timer {{
        interval: 60
        repeat: true
        running: enrollCtrl.useDummySliders && !enrollCtrl.allCaptured
        onTriggered: enrollCtrl.setDummyInput(yawSlider.value, pitchSlider.value)
    }}

    ColumnLayout {{
        anchors.fill: parent
        anchors.margins: 20
        spacing: 16

        // Mode toggle bar: Dummy Sliders vs Real Camera
        Rectangle {{
            Layout.fillWidth: true
            height: 46
            radius: 14
            color: "#1E1E1E"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.1)

            RowLayout {{
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 10

                Text {{
                    text: enrollCtrl.useDummySliders ? "Mode: Dummy Yaw/Pitch Sliders" : "Mode: Real Camera"
                    color: "#FFFFFF"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    Layout.fillWidth: true
                }}

                Switch {{
                    id: modeSwitch
                    checked: !enrollCtrl.useDummySliders
                    onToggled: {{
                        enrollCtrl.useDummySliders = !checked;
                    }}
                }}
            }}
        }}

        // Ported Glance EnrollmentView (320x364)
        Loader {{
            id: viewLoader
            Layout.alignment: Qt.AlignHCenter
            source: "{ENROLLMENT_QML_URL.toString()}"
            onLoaded: {{
                if (item && item.closeRequested) {{
                    item.closeRequested.connect(function() {{
                        enrollCtrl.stop();
                        Qt.quit();
                    }});
                }}
            }}
        }}

        // Dummy Sliders & Controls
        Rectangle {{
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 16
            color: "#1E1E1E"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.08)

            ColumnLayout {{
                anchors.fill: parent
                anchors.margins: 14
                spacing: 8

                RowLayout {{
                    Layout.fillWidth: true
                    spacing: 8

                    Text {{
                        text: "Yaw: " + yawSlider.value.toFixed(1) + "°"
                        color: "#FFFFFF"
                        font.pixelSize: 12
                        Layout.preferredWidth: 82
                    }}
                    Slider {{
                        id: yawSlider
                        Layout.fillWidth: true
                        from: -30
                        to: 30
                        value: 0
                        enabled: enrollCtrl.useDummySliders
                        onMoved: enrollCtrl.setDummyInput(value, pitchSlider.value)
                    }}
                }}

                RowLayout {{
                    Layout.fillWidth: true
                    spacing: 8

                    Text {{
                        text: "Pitch: " + pitchSlider.value.toFixed(1) + "°"
                        color: "#FFFFFF"
                        font.pixelSize: 12
                        Layout.preferredWidth: 82
                    }}
                    Slider {{
                        id: pitchSlider
                        Layout.fillWidth: true
                        from: -30
                        to: 30
                        value: 0
                        enabled: enrollCtrl.useDummySliders
                        onMoved: enrollCtrl.setDummyInput(yawSlider.value, value)
                    }}
                }}

                RowLayout {{
                    Layout.fillWidth: true
                    spacing: 10

                    TextField {{
                        id: nameField
                        Layout.fillWidth: true
                        text: enrollCtrl.identityName
                        placeholderText: "Identity Name"
                        color: "#FFFFFF"
                        onTextEdited: enrollCtrl.identityName = text
                        background: Rectangle {{
                            radius: 8
                            color: "#2C2C2E"
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.12)
                        }}
                    }}

                    Button {{
                        text: "Reset"
                        onClicked: {{
                            yawSlider.value = 0;
                            pitchSlider.value = 0;
                            enrollCtrl.reset();
                        }}
                    }}
                }}
            }}
        }}
    }}
}}
"""


def run_self_test() -> int:
    os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
    app = QGuiApplication(sys.argv)

    with tempfile.TemporaryDirectory() as tmpdir:
        store = SecureFaceStore(store_path=Path(tmpdir) / "faces.enc")
        provider = CameraImageProvider()
        ctrl = EnrollmentController(image_provider=provider, store=store)

        engine = QQmlApplicationEngine()
        warnings = []
        engine.warnings.connect(lambda w: warnings.extend(w))
        engine.addImageProvider("glancecam", provider)
        engine.rootContext().setContextProperty("enrollCtrl", ctrl)
        engine.loadData(HARNESS_QML.encode("utf-8"), QUrl.fromLocalFile(str(ROOT_DIR / "test_enrollment_harness.qml")))

        if not engine.rootObjects():
            print("FAIL: QML failed to load:", [w.toString() for w in warnings])
            return 1
        if warnings:
            print("FAIL: QML warnings:", [w.toString() for w in warnings])
            return 1

        # Drive all 9 zones via setDummyInput (center first, then 8 directions)
        zones = [
            (0.0, 0.0),      # center
            (-22.0, 0.0),    # left
            (-18.0, 18.0),   # topLeft
            (0.0, 22.0),     # top
            (18.0, 18.0),    # topRight
            (22.0, 0.0),     # right
            (18.0, -18.0),   # bottomRight
            (0.0, -22.0),    # bottom
            (-18.0, -18.0),  # bottomLeft
        ]
        for yaw, pitch in zones:
            ctrl.setDummyInput(yaw, pitch)
            time.sleep(0.14)
            ctrl.setDummyInput(yaw, pitch)
            app.processEvents()

        assert ctrl.allCaptured, f"Expected allCaptured=True, got {ctrl.capturedPoses}"
        assert ctrl.savedOk, "Expected savedOk=True after 9/9 capture"
        identities = store.list_identities()
        assert len(identities) == 1 and len(identities[0].samples) == 9, "Expected 1 encrypted identity with 9 samples"

        ctrl.stop()
        print(f"PASS: QML loaded cleanly (0 warnings), 9/9 zones captured & encrypted ({identities[0].name}).")
        return 0


def main() -> int:
    if "--self-test" in sys.argv:
        return run_self_test()

    app = QGuiApplication(sys.argv)
    provider = CameraImageProvider()
    ctrl = EnrollmentController(image_provider=provider)

    engine = QQmlApplicationEngine()
    engine.addImageProvider("glancecam", provider)
    engine.rootContext().setContextProperty("enrollCtrl", ctrl)
    engine.loadData(HARNESS_QML.encode("utf-8"), QUrl.fromLocalFile(str(ROOT_DIR / "test_enrollment_harness.qml")))

    if not engine.rootObjects():
        return 1

    app.aboutToQuit.connect(ctrl.stop)
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
