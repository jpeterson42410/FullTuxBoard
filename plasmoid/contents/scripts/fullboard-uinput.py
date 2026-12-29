#!/usr/bin/env python3
"""
FullBoard local uinput key-injection daemon for KDE Plasma 6 (Wayland/X11).
Zero external dependencies — uses Python stdlib + Linux /dev/uinput directly,
with automatic fallback to ydotool if /dev/uinput is unavailable.
"""

import argparse
import fcntl
import json
import os
import shlex
import shutil
import signal
import socket
import struct
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HOST = "127.0.0.1"
DEFAULT_PORT = 47291

# Linux input event constants (uapi/linux/input.h & uinput.h)
EV_SYN = 0x00
EV_KEY = 0x01
SYN_REPORT = 0x00

UI_SET_EVBIT = 0x40045564
UI_SET_KEYBIT = 0x40045565
UI_DEV_SETUP = 0x405C5503
UI_DEV_CREATE = 0x5501
UI_DEV_DESTROY = 0x5502
BUS_VIRTUAL = 0x06

# Full ANSI + Function + Navigation + Numpad keycodes
KEYCODES = {
    "ESC": 1,
    "1": 2, "2": 3, "3": 4, "4": 5, "5": 6,
    "6": 7, "7": 8, "8": 9, "9": 10, "0": 11,
    "MINUS": 12, "EQUAL": 13, "BACKSPACE": 14, "TAB": 15,
    "Q": 16, "W": 17, "E": 18, "R": 19, "T": 20,
    "Y": 21, "U": 22, "I": 23, "O": 24, "P": 25,
    "LEFTBRACE": 26, "RIGHTBRACE": 27, "ENTER": 28, "LEFTCTRL": 29,
    "A": 30, "S": 31, "D": 32, "F": 33, "G": 34,
    "H": 35, "J": 36, "K": 37, "L": 38,
    "SEMICOLON": 39, "APOSTROPHE": 40, "GRAVE": 41, "LEFTSHIFT": 42, "BACKSLASH": 43,
    "Z": 44, "X": 45, "C": 46, "V": 47, "B": 48, "N": 49, "M": 50,
    "COMMA": 51, "DOT": 52, "SLASH": 53, "RIGHTSHIFT": 54,
    "KPASTERISK": 55, "LEFTALT": 56, "SPACE": 57, "CAPSLOCK": 58,
    "F1": 59, "F2": 60, "F3": 61, "F4": 62, "F5": 63,
    "F6": 64, "F7": 65, "F8": 66, "F9": 67, "F10": 68,
    "NUMLOCK": 69, "SCROLLLOCK": 70,
    "KP7": 71, "KP8": 72, "KP9": 73, "KPMINUS": 74,
    "KP4": 75, "KP5": 76, "KP6": 77, "KPPLUS": 78,
    "KP1": 79, "KP2": 80, "KP3": 81, "KP0": 82, "KPDOT": 83,
    "F11": 87, "F12": 88,
    "KPENTER": 96, "RIGHTCTRL": 97, "KPSLASH": 98, "SYSRQ": 99, "RIGHTALT": 100,
    "HOME": 102, "UP": 103, "PAGEUP": 104, "LEFT": 105, "RIGHT": 106,
    "END": 107, "DOWN": 108, "PAGEDOWN": 109, "INSERT": 110, "DELETE": 111,
    "MUTE": 113, "VOLUMEDOWN": 114, "VOLUMEUP": 115,
    "LEFTMETA": 125, "RIGHTMETA": 126, "COMPOSE": 127,
    "NEXTSONG": 163, "PLAYPAUSE": 164, "PREVIOUSSONG": 165,
    "BRIGHTNESSDOWN": 224, "BRIGHTNESSUP": 225,
}

ALL_CODES = sorted(set(KEYCODES.values()))


def resolve_code(key):
    if isinstance(key, int):
        return key if 1 <= key <= 248 else None
    if isinstance(key, str):
        k = key.strip().upper()
        if k.startswith("KEY_"):
            k = k[4:]
        if k in KEYCODES:
            return KEYCODES[k]
        if k.isdigit():
            val = int(k)
            return val if 1 <= val <= 248 else None
    return None


class InputInjector:
    def __init__(self):
        self.lock = threading.Lock()
        self.fd = None
        self.backend = "none"
        self.error = ""
        self.pressed = set()
        self._init_backend()

    def _init_backend(self):
        # Primary: direct /dev/uinput
        try:
            fd = os.open("/dev/uinput", os.O_WRONLY | os.O_NONBLOCK)
            fcntl.ioctl(fd, UI_SET_EVBIT, EV_KEY)
            for code in ALL_CODES:
                fcntl.ioctl(fd, UI_SET_KEYBIT, code)
            setup = struct.pack(
                "HHHH80sI",
                BUS_VIRTUAL,
                0x4642,  # 'FB'
                0x0001,
                1,
                b"FullBoard Virtual Keyboard",
                0,
            )
            fcntl.ioctl(fd, UI_DEV_SETUP, setup)
            fcntl.ioctl(fd, UI_DEV_CREATE)
            self.fd = fd
            self.backend = "uinput"
            self.error = ""
            # Give udev/libinput/KWin a brief moment to register the new virtual keyboard
            time.sleep(0.15)
            return
        except OSError as exc:
            uinput_err = str(exc)

        # Fallback: ydotool CLI
        if shutil.which("ydotool"):
            self.backend = "ydotool"
            self.error = f"Using ydotool fallback (/dev/uinput: {uinput_err})"
            return

        self.backend = "none"
        self.error = f"Cannot open /dev/uinput ({uinput_err}) and ydotool not found"

    def _write_event(self, ev_type, code, value):
        now = time.time()
        sec = int(now)
        usec = int((now - sec) * 1_000_000)
        os.write(self.fd, struct.pack("llHHi", sec, usec, ev_type, code, value))

    def _emit_uinput(self, code, value):
        self._write_event(EV_KEY, code, value)
        self._write_event(EV_SYN, SYN_REPORT, 0)
        if value == 1:
            self.pressed.add(code)
        elif value == 0:
            self.pressed.discard(code)

    def tap(self, code, mods=None):
        mods = [m for m in (mods or []) if m is not None]
        with self.lock:
            if self.backend == "uinput" and self.fd is not None:
                for m in mods:
                    self._emit_uinput(m, 1)
                if mods:
                    time.sleep(0.006)
                self._emit_uinput(code, 1)
                time.sleep(0.008)
                self._emit_uinput(code, 0)
                if mods:
                    time.sleep(0.006)
                    for m in reversed(mods):
                        self._emit_uinput(m, 0)
                return True, ""
            if self.backend == "ydotool":
                args = ["ydotool", "key"]
                for m in mods:
                    args.append(f"{m}:1")
                args.append(f"{code}:1")
                args.append(f"{code}:0")
                for m in reversed(mods):
                    args.append(f"{m}:0")
                res = subprocess.run(args, capture_output=True, text=True, timeout=3)
                if res.returncode != 0:
                    return False, (res.stderr or res.stdout).strip()
                return True, ""
            return False, self.error

    def set_key(self, code, down):
        val = 1 if down else 0
        with self.lock:
            if self.backend == "uinput" and self.fd is not None:
                self._emit_uinput(code, val)
                return True, ""
            if self.backend == "ydotool":
                res = subprocess.run(
                    ["ydotool", "key", f"{code}:{val}"],
                    capture_output=True,
                    text=True,
                    timeout=3,
                )
                return res.returncode == 0, (res.stderr or "").strip()
            return False, self.error

    def release_all(self):
        with self.lock:
            if self.backend == "uinput" and self.fd is not None:
                for code in list(self.pressed):
                    try:
                        self._emit_uinput(code, 0)
                    except OSError:
                        pass
                self.pressed.clear()

    def close(self):
        self.release_all()
        with self.lock:
            if self.fd is not None:
                try:
                    fcntl.ioctl(self.fd, UI_DEV_DESTROY)
                except OSError:
                    pass
                try:
                    os.close(self.fd)
                except OSError:
                    pass
                self.fd = None


def run_screenshot(cmd_str, delay_ms=220):
    def _worker():
        if delay_ms > 0:
            time.sleep(min(delay_ms, 2000) / 1000.0)
        parts = shlex.split(cmd_str) if cmd_str else ["spectacle"]
        if not parts:
            parts = ["spectacle"]
        try:
            subprocess.Popen(
                parts,
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
        except OSError:
            pass

    threading.Thread(target=_worker, daemon=True).start()


def make_handler(injector, server_ref, auto_state):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, fmt, *args):
            pass  # Silent in background

        def _send_json(self, status, payload):
            body = json.dumps(payload).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            if self.path == "/health":
                self._send_json(200, {
                    "ok": injector.backend != "none",
                    "backend": injector.backend,
                    "error": injector.error,
                    "pid": os.getpid(),
                })
                return
            if self.path.startswith("/auto"):
                since = -1
                if "since=" in self.path:
                    try:
                        since = int(self.path.split("since=", 1)[1].split("&", 1)[0])
                    except ValueError:
                        since = -1
                cond = auto_state["cond"]
                with cond:
                    if auto_state["seq"] <= since:
                        cond.wait(timeout=20.0)
                    seq = auto_state["seq"]
                    show = auto_state["show"]
                self._send_json(200, {"ok": True, "seq": seq, "show": show})
                return
            self._send_json(404, {"ok": False, "error": "not found"})

        def do_POST(self):
            # Require custom header to block simple cross-site browser requests
            if self.headers.get("X-FullBoard") != "1":
                self._send_json(403, {"ok": False, "error": "missing header"})
                return

            length = int(self.headers.get("Content-Length", "0") or 0)
            raw = self.rfile.read(min(length, 16384)) if length > 0 else b"{}"
            try:
                data = json.loads(raw.decode("utf-8") or "{}")
            except json.JSONDecodeError:
                self._send_json(400, {"ok": False, "error": "invalid json"})
                return

            if self.path == "/key":
                action = data.get("action", "tap")
                if action == "release_all":
                    injector.release_all()
                    self._send_json(200, {"ok": True})
                    return

                code = resolve_code(data.get("code"))
                if code is None:
                    self._send_json(400, {"ok": False, "error": "invalid key code"})
                    return

                if action == "tap":
                    mods_raw = data.get("mods") or []
                    mods = [resolve_code(m) for m in mods_raw]
                    mods = [m for m in mods if m is not None]
                    ok, err = injector.tap(code, mods)
                    self._send_json(200 if ok else 500, {"ok": ok, "error": err})
                    return
                if action in ("down", "up"):
                    ok, err = injector.set_key(code, action == "down")
                    self._send_json(200 if ok else 500, {"ok": ok, "error": err})
                    return
                self._send_json(400, {"ok": False, "error": "unknown action"})
                return

            if self.path == "/action":
                action = data.get("action", "")
                if action == "screenshot":
                    cmd = data.get("cmd") or "spectacle"
                    delay_ms = int(data.get("delay_ms", 220))
                    run_screenshot(cmd, delay_ms)
                    self._send_json(200, {"ok": True})
                    return
                self._send_json(400, {"ok": False, "error": "unknown action"})
                return

            if self.path == "/auto":
                show = bool(data.get("show", False))
                cond = auto_state["cond"]
                with cond:
                    auto_state["show"] = show
                    auto_state["seq"] += 1
                    seq = auto_state["seq"]
                    cond.notify_all()
                self._send_json(200, {"ok": True, "seq": seq, "show": show})
                return

            if self.path == "/shutdown":
                self._send_json(200, {"ok": True})
                threading.Thread(target=server_ref["server"].shutdown, daemon=True).start()
                return

            self._send_json(404, {"ok": False, "error": "not found"})

    return Handler


def is_port_open(port):
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.settimeout(0.25)
        return s.connect_ex((HOST, port)) == 0


def main():
    parser = argparse.ArgumentParser(description="FullBoard uinput key-injection daemon")
    parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    parser.add_argument("--daemon", action="store_true", help="Detach and run in background")
    args = parser.parse_args()

    if is_port_open(args.port):
        # Already running
        return 0

    if args.daemon:
        subprocess.Popen(
            [sys.executable, os.path.abspath(__file__), "--port", str(args.port)],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
        return 0

    injector = InputInjector()
    server_ref = {}
    auto_state = {"cond": threading.Condition(), "seq": 0, "show": False}

    class ReusableThreadingHTTPServer(ThreadingHTTPServer):
        allow_reuse_address = True
        daemon_threads = True

    try:
        httpd = ReusableThreadingHTTPServer((HOST, args.port), make_handler(injector, server_ref, auto_state))
    except OSError:
        injector.close()
        return 0

    server_ref["server"] = httpd

    def _handle_sig(_signum, _frame):
        threading.Thread(target=httpd.shutdown, daemon=True).start()

    signal.signal(signal.SIGTERM, _handle_sig)
    signal.signal(signal.SIGINT, _handle_sig)

    try:
        httpd.serve_forever()
    finally:
        injector.close()
        httpd.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
