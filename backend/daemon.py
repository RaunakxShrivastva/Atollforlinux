"""Glance-Linux daemon: PySide6 QObject + worker thread for Face Unlock & enrollment.

Exposes:
- Slots: startScan(), stopScan()
- Signals:
    stateChanged(state)         # idle | scanning | success | failed | paused_untrusted_place
    lowLightChanged(bool)
    unlocked(identityName)
    debugMetrics(dict)          # similarity, liveness, luminance, fps, ...
"""

from __future__ import annotations

import time
from typing import Dict, Optional, Tuple

import numpy as np
from PySide6.QtCore import QObject, QThread, Signal, Slot

from backend.liveness import LivenessAnalyzer
from backend.places import is_trusted_place
from backend.storage import FaceIdentity, GlanceConfig, SecureFaceStore
from backend.vision import VisionEngine


class _ScanWorker(QThread):
    state_sig = Signal(str)
    low_light_sig = Signal(bool)
    unlocked_sig = Signal(str)
    metrics_sig = Signal(dict)

    def __init__(
        self,
        store: SecureFaceStore,
        vision: VisionEngine,
        timeout_sec: float = 8.0,
        parent: Optional[QObject] = None,
    ) -> None:
        super().__init__(parent)
        self.store = store
        self.vision = vision
        self.timeout_sec = timeout_sec
        self._running = False
        self._liveness = LivenessAnalyzer(window_sec=2.0)

    def stop(self) -> None:
        self._running = False

    def _best_match(
        self, emb: Optional[np.ndarray], identities: list[FaceIdentity], threshold: float
    ) -> Tuple[Optional[FaceIdentity], float]:
        if emb is None or not identities:
            return None, 0.0
        best_ident: Optional[FaceIdentity] = None
        best_sim = -1.0
        for ident in identities:
            if not ident.enabled:
                continue
            tmpl = ident.template()
            if tmpl is None:
                continue
            sim = float(np.dot(emb, tmpl))
            for s in ident.samples:
                vec = np.asarray(s.embedding, dtype=np.float32)
                n = float(np.linalg.norm(vec))
                if n > 1e-6:
                    s_sim = float(np.dot(emb, vec / n))
                    if s_sim > sim:
                        sim = s_sim
            if sim > best_sim:
                best_sim = sim
                best_ident = ident
        if best_ident is not None and best_sim >= threshold:
            return best_ident, best_sim
        return None, max(0.0, best_sim)

    def run(self) -> None:
        self._running = True
        self._liveness.reset()

        cfg: GlanceConfig = self.store.load_config()
        if not cfg.face_unlock_enabled:
            self.state_sig.emit("idle")
            self._running = False
            return
        identities = [i for i in self.store.list_identities() if i.enabled]

        # Trusted Places gate
        trusted, active_ssid = is_trusted_place(cfg.trusted_ssids, enabled=cfg.trusted_places_enabled)
        if not trusted:
            self.state_sig.emit("paused_untrusted_place")
            self.metrics_sig.emit(
                {
                    "similarity": 0.0,
                    "liveness": 0.0,
                    "luminance": 0.0,
                    "fps": 0.0,
                    "face_detected": False,
                    "liveness_reason": "untrusted_place",
                    "ssid": active_ssid or "",
                }
            )
            self._running = False
            return

        self.vision.low_light_threshold = cfg.edge_light_threshold
        if not self.vision.open_camera():
            self.state_sig.emit("failed")
            self._running = False
            return

        self.state_sig.emit("scanning")
        last_low_light: Optional[bool] = None
        start_t = time.monotonic()
        last_frame_t = start_t
        fps_ema = 0.0
        wrong_face_since: Optional[float] = None
        wrong_face_grace_sec = 2.0  # Glance FaceUnlockCoordinator.wrongFaceGraceDuration

        try:
            while self._running:
                now_chk = time.monotonic()
                if (now_chk - start_t) > self.timeout_sec:
                    self.state_sig.emit("failed")
                    break

                obs = self.vision.read_and_process()
                now = time.monotonic()
                dt = max(1e-3, now - last_frame_t)
                last_frame_t = now
                inst_fps = 1.0 / dt
                fps_ema = inst_fps if fps_ema == 0.0 else (0.8 * fps_ema + 0.2 * inst_fps)

                if obs is None:
                    self.msleep(15)
                    continue

                if cfg.edge_light_enabled and obs.is_low_light != last_low_light:
                    last_low_light = obs.is_low_light
                    self.low_light_sig.emit(obs.is_low_light)

                if not obs.face_detected:
                    wrong_face_since = None
                    self.metrics_sig.emit(
                        {
                            "similarity": 0.0,
                            "liveness": 0.0,
                            "luminance": round(obs.luminance, 4),
                            "fps": round(fps_ema, 1),
                            "face_detected": False,
                            "pose": "none",
                            "liveness_reason": "no_face",
                            "ssid": active_ssid or "",
                        }
                    )
                    continue

                matched_ident, sim = self._best_match(obs.embedding, identities, cfg.match_threshold)
                live_snap = (
                    self._liveness.observe(obs.liveness_frame, mode=cfg.liveness_mode)
                    if obs.liveness_frame is not None
                    else None
                )
                liveness_score = live_snap.score if live_snap else 0.0
                liveness_ok = live_snap.passed if live_snap else False

                self.metrics_sig.emit(
                    {
                        "similarity": round(sim, 4),
                        "liveness": round(liveness_score, 4),
                        "luminance": round(obs.luminance, 4),
                        "fps": round(fps_ema, 1),
                        "face_detected": True,
                        "pose": obs.pose_direction,
                        "liveness_reason": live_snap.reason if live_snap else "unknown",
                        "ssid": active_ssid or "",
                    }
                )

                if matched_ident is not None:
                    wrong_face_since = None
                    if liveness_ok:
                        self.state_sig.emit("success")
                        self.unlocked_sig.emit(matched_ident.name)
                        break
                else:
                    if wrong_face_since is None:
                        wrong_face_since = now
                    elif (now - wrong_face_since) >= wrong_face_grace_sec:
                        self.state_sig.emit("failed")
                        break
        finally:
            self.vision.close_camera()
            self._running = False


class GlanceDaemon(QObject):
    """Main PySide6 QObject controller for Glance-Linux backend."""

    stateChanged = Signal(str)
    lowLightChanged = Signal(bool)
    unlocked = Signal(str)
    debugMetrics = Signal(dict)

    def __init__(
        self,
        store: Optional[SecureFaceStore] = None,
        vision: Optional[VisionEngine] = None,
        scan_timeout_sec: float = 5.0,
        parent: Optional[QObject] = None,
    ) -> None:
        super().__init__(parent)
        self.store = store or SecureFaceStore()
        self.vision = vision or VisionEngine()
        self.scan_timeout_sec = scan_timeout_sec
        self._state = "idle"
        self._worker: Optional[_ScanWorker] = None

    def _set_state(self, new_state: str) -> None:
        if new_state != self._state:
            self._state = new_state
        self.stateChanged.emit(new_state)

    @Slot()
    def startScan(self) -> None:
        if self._worker is not None and self._worker.isRunning():
            return
        worker = _ScanWorker(
            store=self.store,
            vision=self.vision,
            timeout_sec=self.scan_timeout_sec,
            parent=self,
        )
        worker.state_sig.connect(self._set_state)
        worker.low_light_sig.connect(self.lowLightChanged)
        worker.unlocked_sig.connect(self.unlocked)
        worker.metrics_sig.connect(self.debugMetrics)
        worker.finished.connect(self._on_worker_finished)
        self._worker = worker
        worker.start()

    @Slot()
    def stopScan(self) -> None:
        if self._worker is not None and self._worker.isRunning():
            self._worker.stop()
            self._worker.wait(3000)
        self.vision.close_camera()
        self._set_state("idle")

    def _on_worker_finished(self) -> None:
        self.vision.close_camera()
        if self._worker is not None:
            self._worker.deleteLater()
            self._worker = None


def _sock_path() -> str:
    import os
    return f"/tmp/glance-daemon-{os.getuid()}.sock"


def run_socket_daemon() -> int:
    """Persistent systemd daemon keeping ONNX models warm and serving Unix socket IPC."""
    import json
    import os
    import socket
    import sys
    import threading
    from PySide6.QtCore import QCoreApplication, QMetaObject, Qt

    app = QCoreApplication(sys.argv)
    daemon = GlanceDaemon()

    # Warm up ONNX Runtime buffers once at startup so first scan fires immediately
    try:
        dummy = np.zeros((320, 320, 3), dtype=np.uint8)
        daemon.vision._face_app.get(dummy)
    except Exception:
        pass

    sock_file = _sock_path()
    try:
        os.unlink(sock_file)
    except FileNotFoundError:
        pass

    server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    server.bind(sock_file)
    server.listen(8)

    clients_lock = threading.Lock()
    clients: list[socket.socket] = []

    def broadcast(payload: dict) -> None:
        data = (json.dumps(payload) + "\n").encode("utf-8")
        dead: list[socket.socket] = []
        with clients_lock:
            for c in clients:
                try:
                    c.sendall(data)
                except Exception:
                    dead.append(c)
            for c in dead:
                clients.remove(c)
                try:
                    c.close()
                except Exception:
                    pass

    daemon.stateChanged.connect(lambda st: broadcast({"event": "stateChanged", "state": st}))
    daemon.lowLightChanged.connect(lambda low: broadcast({"event": "lowLightChanged", "lowLight": bool(low)}))
    daemon.unlocked.connect(lambda name: broadcast({"event": "unlocked", "identity": name}))

    def handle_client(conn: socket.socket) -> None:
        try:
            f = conn.makefile("r", encoding="utf-8")
            for raw in f:
                line = raw.strip()
                if not line:
                    continue
                try:
                    msg = json.loads(line)
                except Exception:
                    continue
                cmd = msg.get("cmd")
                if cmd == "startScan":
                    QMetaObject.invokeMethod(daemon, "startScan", Qt.ConnectionType.QueuedConnection)
                elif cmd == "stopScan":
                    QMetaObject.invokeMethod(daemon, "stopScan", Qt.ConnectionType.QueuedConnection)
        except Exception:
            pass
        finally:
            with clients_lock:
                if conn in clients:
                    clients.remove(conn)
            try:
                conn.close()
            except Exception:
                pass

    def accept_loop() -> None:
        while True:
            try:
                conn, _ = server.accept()
            except Exception:
                break
            with clients_lock:
                clients.append(conn)
            threading.Thread(target=handle_client, args=(conn,), daemon=True).start()

    threading.Thread(target=accept_loop, daemon=True).start()
    print(f"glance-daemon ready (ONNX warm) on {sock_file}", flush=True)
    return app.exec()


def run_stdio_ipc() -> int:
    """Run newline-delimited JSON on stdin/stdout, proxying to warm systemd daemon if active."""
    import json
    import socket
    import sys
    import threading
    from PySide6.QtCore import QCoreApplication, QMetaObject, Qt

    # Fast path: proxy to warm systemd daemon socket
    try:
        sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        sock.connect(_sock_path())

        def sock_to_stdout() -> None:
            try:
                f = sock.makefile("r", encoding="utf-8")
                while True:
                    line = f.readline()
                    if not line:
                        break
                    sys.stdout.write(line)
                    sys.stdout.flush()
            except Exception:
                pass
            os._exit(0)

        import os
        threading.Thread(target=sock_to_stdout, daemon=True).start()
        while True:
            raw = sys.stdin.readline()
            if not raw:
                break
            if raw.strip():
                try:
                    msg = json.loads(raw)
                    if msg.get("cmd") == "quit":
                        break
                except Exception:
                    pass
                sock.sendall(raw.encode("utf-8"))
        sock.close()
        return 0
    except Exception:
        pass

    # Fallback: in-process GlanceDaemon
    app = QCoreApplication(sys.argv)
    daemon = GlanceDaemon()

    def emit_json(payload: dict) -> None:
        sys.stdout.write(json.dumps(payload) + "\n")
        sys.stdout.flush()

    daemon.stateChanged.connect(lambda st: emit_json({"event": "stateChanged", "state": st}))
    daemon.lowLightChanged.connect(lambda low: emit_json({"event": "lowLightChanged", "lowLight": bool(low)}))
    daemon.unlocked.connect(lambda name: emit_json({"event": "unlocked", "identity": name}))

    def stdin_loop() -> None:
        for raw in sys.stdin:
            line = raw.strip()
            if not line:
                continue
            try:
                msg = json.loads(line)
            except Exception:
                continue
            cmd = msg.get("cmd")
            if cmd == "startScan":
                QMetaObject.invokeMethod(daemon, "startScan", Qt.ConnectionType.QueuedConnection)
            elif cmd == "stopScan":
                QMetaObject.invokeMethod(daemon, "stopScan", Qt.ConnectionType.QueuedConnection)
            elif cmd == "quit":
                QMetaObject.invokeMethod(daemon, "stopScan", Qt.ConnectionType.QueuedConnection)
                QMetaObject.invokeMethod(app, "quit", Qt.ConnectionType.QueuedConnection)
                break
        QMetaObject.invokeMethod(daemon, "stopScan", Qt.ConnectionType.QueuedConnection)
        QMetaObject.invokeMethod(app, "quit", Qt.ConnectionType.QueuedConnection)

    t = threading.Thread(target=stdin_loop, daemon=True)
    t.start()
    return app.exec()


if __name__ == "__main__":
    import sys

    if "--stdio" in sys.argv:
        sys.exit(run_stdio_ipc())
    sys.exit(run_socket_daemon())
