"""Render the real panel against a loopback HTTPS fixture, never a user's host.

Usage: python3 smoke.py --binary /path/to/sunshine-gui --output /path/to/screenshots
Requires Python 3 and the openssl CLI. Every screenshot is labelled as test data.
"""
import argparse
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import ssl
import subprocess
import tempfile
import threading


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        self.server.paths.append(self.path)
        if self.path == "/api/tray/events":
            if self.server.setup:
                self.send_error(403)
                return
            stop, mode = self.server.scene_stop, self.server.pairing_scene
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream")
            self.send_header("Cache-Control", "no-cache")
            self.end_headers()
            def state(revision, request_id=0):
                return {"protocol_version": 1, "instance_id": "fixture-core", "owner": "gui",
                    "capabilities": ["state-v1", "events-v1", "pairing"], "revision": revision,
                    "status": "pairing" if request_id else "idle", "pairing_client_name": "另一台设备 · 配对测试" if request_id == 2 else "客厅电视 · 配对测试",
                    "notification": {"id": request_id, "active": bool(request_id), "action": "open_pin" if request_id else ""}}
            def send(value):
                self.wfile.write(b"event: tray-state\ndata: " + json.dumps(value, ensure_ascii=False).encode() + b"\n\n")
                self.wfile.flush()
            try:
                send(state(1))
                if mode != "idle" and not stop.wait(0.25):
                    send(state(2, 1))
                    if mode == "repeat" and not stop.wait(0.25):
                        send(state(3, 1))
                        send(state(3, 1))
                    if mode == "expired" and not stop.wait(0.5):
                        send(state(3))
                    if mode == "replacement" and not stop.wait(0.25):
                        send(state(3))
                        if not stop.wait(0.25):
                            send(state(4, 2))
                while not stop.wait(1):
                    self.wfile.write(b": tray-keepalive\n\n")
                    self.wfile.flush()
            except (BrokenPipeError, ConnectionResetError, ssl.SSLError):
                pass
            return
        if self.server.setup and self.path == "/api/config":
            self.send_response(307)
            self.send_header("Location", "/welcome")
            self.end_headers()
            return
        responses = {
            "/api/config": {"status": "true", "platform": "windows", "version": "UI test fixture",
                "sunshine_name": "Sunshine · 界面测试主机", "active_encoder": "nvenc",
                "encoder": "nvenc", "port": str(self.server.server_port - 1), "min_log_level": "2",
                "max_bitrate": "80000", "display_devices": [], "adapters": []},
            "/api/apps": {"apps": [{"name": "桌面", "cmd": ""}, {"name": "Steam Big Picture", "cmd": "steam://open/bigpicture"}]},
            "/api/clients/list": {"status": "true", "named_certs": [{"uuid": "test-tv", "name": "客厅电视", "enabled": True, "streaming": True}, {"uuid": "test-laptop", "name": "笔记本", "enabled": False}]},
            "/api/runtime/sessions": {"success": True, "sessions": [{"client_name": "客厅电视", "app_name": "桌面", "state": "RUNNING", "width": 2560, "height": 1440, "fps": 120, "bitrate": 60000, "enable_hdr": True}]},
            "/api/logs": "[Info] UI test fixture: no real stream is running.\n[Info] Local API connection accepted.\n[Info] Video encoder: nvenc\n",
        }
        if self.path not in responses:
            self.send_error(404)
            return
        value = responses[self.path]
        data = value.encode() if isinstance(value, str) else json.dumps(value, ensure_ascii=False).encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/plain" if isinstance(value, str) else "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--binary", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    environment = os.environ.copy()
    # A deployed macOS bundle ships Cocoa, while the development kit also has offscreen.
    platforms = args.binary.resolve().parent.parent / "PlugIns" / "platforms"
    if (platforms / "libqcocoa.dylib").is_file():
        environment.pop("QT_QPA_PLATFORM", None)
    # Windows GUI executables otherwise send Qt warnings to the debugger only.
    environment["QT_FORCE_STDERR_LOGGING"] = "1"
    for name in ("QML_IMPORT_PATH", "QML2_IMPORT_PATH", "QT_PLUGIN_PATH", "QT_QPA_PLATFORM_PLUGIN_PATH",
                 "DYLD_LIBRARY_PATH", "DYLD_FRAMEWORK_PATH", "LD_LIBRARY_PATH"):
        environment.pop(name, None)
    if environment.get("QT_ROOT_DIR"):
        root = os.path.normcase(os.path.abspath(environment["QT_ROOT_DIR"]))
        environment["PATH"] = os.pathsep.join(entry for entry in environment.get("PATH", "").split(os.pathsep)
            if not os.path.normcase(os.path.abspath(entry)).startswith(root + os.sep))
    with tempfile.TemporaryDirectory(prefix="sunshine-qt-smoke-") as directory:
        cert, key = Path(directory) / "cert.pem", Path(directory) / "key.pem"
        subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1",
            "-subj", "/CN=localhost", "-keyout", str(key), "-out", str(cert)], check=True, capture_output=True)
        server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        server.paths, server.setup = [], False
        server.scene_stop, server.pairing_scene = threading.Event(), "idle"
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(cert, key)
        server.socket = context.wrap_socket(server.socket, server_side=True)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            cases = [(str(page), page, []) for page in range(8)]
            cases += [(f"settings-{section}", 3, ["--section", str(section)]) for section in range(1, 4)]
            cases += [("compact", 3, ["--size", "820x580"]), ("dark", 0, ["--dark"]), ("setup", 6, [])]
            cases += [("light", 0, ["--light"]), ("compact-apps", 1, ["--size", "720x520"])]
            cases += [("compact-updates", 5, ["--size", "720x520"]), ("light-updates", 5, ["--light"])]
            cases += [("notes", 5, ["--notes-range", "0"]),
                      ("history", 5, ["--size", "720x520", "--light", "--notes-range", "10"])]
            if os.name == "nt":
                cases += [("windows-reference", 0, ["--size", "820x608"])]
            for name, page, extra in cases:
                server.scene_stop = threading.Event()
                server.setup = name == "setup"
                request_start = len(server.paths)
                output = args.output / f"fixture-{name}.png"
                scene_environment = environment.copy()
                if name == "windows-reference":
                    scene_environment["QT_SCALE_FACTOR"] = "1.25"
                result = subprocess.run([str(args.binary.resolve()), "--smoke-test", "--port", str(server.server_port),
                    "--page", str(page), "--screenshot", str(output), "--quit-after", "2600", *extra],
                    capture_output=True, text=True, timeout=20, env=scene_environment)
                diagnostic = result.stdout + result.stderr
                server.scene_stop.set()
                output.with_suffix(".log").write_text(diagnostic, encoding="utf-8")
                if "Panel font:" not in diagnostic:
                    raise RuntimeError(f"Page {name} did not capture Qt diagnostics")
                if os.name == "nt" and "QML window font resolved: Noto Sans CJK SC" not in diagnostic:
                    raise RuntimeError(f"Page {name} fell back from the bundled CJK font:\n{diagnostic}")
                if result.returncode or not output.exists() or any(word in diagnostic for word in
                    ["ReferenceError", "TypeError", "Binding loop", "Unable to assign", "failed to load", "is not a type", "Cannot assign", "Error decoding", "Cannot open"]):
                    raise RuntimeError(f"Page {name} failed ({result.returncode}):\n{diagnostic}")
                if "/api/config" not in server.paths[request_start:]:
                    raise RuntimeError(f"Page {name} could not reach the HTTPS fixture:\n{diagnostic}")
                print(f"PASS {name}: {output.name}", flush=True)
            for mode in ["pairing", "repeat", "expired", "replacement"]:
                server.scene_stop, server.pairing_scene, server.setup = threading.Event(), mode, False
                output = args.output / f"fixture-pairing-{mode}.png"
                output.unlink(missing_ok=True)
                result = subprocess.run([str(args.binary.resolve()), "--smoke-test", "--hidden", "--port", str(server.server_port),
                    "--pairing-screenshot", str(output), "--quit-after", "2600"],
                    capture_output=True, text=True, timeout=20, env=environment)
                server.scene_stop.set()
                diagnostic = result.stdout + result.stderr
                output.with_suffix(".log").write_text(diagnostic, encoding="utf-8")
                expected_visible = mode != "expired"
                expected_openings = 2 if mode == "replacement" else 1
                if result.returncode or diagnostic.count("Pairing popup opened") != expected_openings or "Main window visible: false" not in diagnostic or (
                    f"Pairing popup visible: {str(expected_visible).lower()}" not in diagnostic) or output.exists() != expected_visible:
                    raise RuntimeError(f"Pairing popup {mode} failed:\n{diagnostic}")
                if any(word in diagnostic for word in ["ReferenceError", "TypeError", "Binding loop", "Unable to assign", "Error decoding", "Cannot assign"]):
                    raise RuntimeError(f"Pairing popup {mode} has QML errors:\n{diagnostic}")
                print(f"PASS pairing popup {mode}: hidden main window, {expected_openings} automatic popup(s)", flush=True)
            server.pairing_scene = "idle"
            assert all(path.startswith("/api/") and "/ai/" not in path for path in server.paths)
            for required in ["/api/config", "/api/apps", "/api/clients/list", "/api/runtime/sessions", "/api/logs"]:
                assert required in server.paths, required
            print(f"PASS HTTPS integration: {len(server.paths)} real requests, no AI endpoints")

            root = Path(directory)
            expired, csr, ca = (root / name for name in ("expired.pem", "request.pem", "ca.cnf"))
            (root / "index").touch()
            (root / "serial").write_text("01\n", encoding="ascii")
            ca.write_text(f"[ca]\ndefault_ca=test\n[test]\ndatabase={root.as_posix()}/index\n"
                f"serial={root.as_posix()}/serial\nnew_certs_dir={root.as_posix()}\n"
                "default_md=sha256\npolicy=test_policy\n[test_policy]\ncommonName=supplied\n", encoding="utf-8")
            subprocess.run(["openssl", "req", "-new", "-key", str(key), "-subj", "/CN=localhost",
                "-out", str(csr)], check=True, capture_output=True)
            subprocess.run(["openssl", "ca", "-batch", "-selfsign", "-keyfile", str(key), "-config", str(ca),
                "-in", str(csr), "-startdate", "20200101000000Z", "-enddate", "20200102000000Z",
                "-out", str(expired)], check=True, capture_output=True)
            context.load_cert_chain(expired, key)
            request_start = len(server.paths)
            result = subprocess.run([str(args.binary.resolve()), "--smoke-test", "--port", str(server.server_port),
                "--quit-after", "2600"], capture_output=True, text=True, timeout=20, env=environment)
            diagnostic = result.stdout + result.stderr
            (args.output / "expired-certificate.log").write_text(diagnostic, encoding="utf-8")
            if result.returncode or len(server.paths) != request_start:
                raise RuntimeError(f"Expired certificate was not safely rejected:\n{diagnostic}")
            print("PASS TLS boundary: expired self-signed certificate rejected")
        finally:
            server.scene_stop.set()
            server.shutdown()
            server.server_close()


if __name__ == "__main__":
    main()
