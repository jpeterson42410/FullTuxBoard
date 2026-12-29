#!/usr/bin/env python3
"""
FullBoard KWin Wayland InputMethod Auto-Popup Bridge.

Runs headlessly as KDE Plasma 6's configured Wayland Virtual Keyboard
(X-KDE-Wayland-VirtualKeyboard=true). Speaks raw Wayland wire protocol
(zwp_input_method_v1) over KWin's WAYLAND_SOCKET using Python stdlib only,
and forwards text-field activate/deactivate events to FullBoard's local
HTTP daemon so FullBoard pops up automatically whenever you tap a text box.
"""

import json
import os
import select
import socket
import struct
import sys
import time
import urllib.request

DAEMON_URL = "http://127.0.0.1:47291/auto"
LOG_PATH = "/tmp/fullboard-im.log"


def log(msg: str) -> None:
    try:
        with open(LOG_PATH, "a", encoding="utf-8") as f:
            f.write(f"[{time.strftime('%H:%M:%S')}] {msg}\n")
    except Exception:
        pass


def pack_str(s: str) -> bytes:
    raw = s.encode("utf-8") + b"\x00"
    pad = (4 - (len(raw) % 4)) % 4
    return struct.pack("<I", len(raw)) + raw + (b"\x00" * pad)


def unpack_str(buf: bytes, offset: int) -> tuple[str, int]:
    (slen,) = struct.unpack_from("<I", buf, offset)
    offset += 4
    s = buf[offset : offset + max(0, slen - 1)].decode("utf-8", errors="replace")
    pad = (4 - (slen % 4)) % 4
    return s, offset + slen + pad


def pack_msg(obj_id: int, opcode: int, payload: bytes = b"") -> bytes:
    size = 8 + len(payload)
    return struct.pack("<II", obj_id, (size << 16) | opcode) + payload


def notify_fullboard(show: bool) -> None:
    body = json.dumps({"show": bool(show)}).encode("utf-8")
    req = urllib.request.Request(
        DAEMON_URL,
        data=body,
        headers={"Content-Type": "application/json", "X-FullBoard": "1"},
        method="POST",
    )
    try:
        urllib.request.urlopen(req, timeout=0.6).close()
    except Exception as exc:
        log(f"notify({show}) failed: {exc}")


def connect_wayland() -> socket.socket:
    ws = os.environ.get("WAYLAND_SOCKET", "").strip()
    if ws.isdigit():
        fd = int(ws)
        os.environ.pop("WAYLAND_SOCKET", None)
        s = socket.fromfd(fd, socket.AF_UNIX, socket.SOCK_STREAM)
        os.close(fd)
        log(f"Connected via WAYLAND_SOCKET fd={fd}")
        return s
    xdg = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
    disp = os.environ.get("WAYLAND_DISPLAY", "wayland-0")
    path = disp if os.path.isabs(disp) else os.path.join(xdg, disp)
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.connect(path)
    log(f"Connected via socket path={path}")
    return s


def main() -> int:
    log(f"Starting fullboard-im-bridge pid={os.getpid()}")
    try:
        sock = connect_wayland()
    except Exception as exc:
        log(f"Wayland connect error: {exc}")
        return 1

    # wl_display (1).get_registry(new_id=2)
    sock.sendall(pack_msg(1, 1, struct.pack("<I", 2)))

    im_v1_id = 0
    active_ctx_id = 0
    buf = bytearray()

    while True:
        r, _, _ = select.select([sock], [], [], 30.0)
        if not r:
            continue
        try:
            data, ancdata, _flags, _addr = sock.recvmsg(8192, socket.CMSG_SPACE(64))
        except OSError as exc:
            log(f"recvmsg error: {exc}")
            break

        # Close any ancillary FDs we don't need (prevents fd leaks)
        for cmsg_level, cmsg_type, cmsg_data in ancdata:
            if cmsg_level == socket.SOL_SOCKET and cmsg_type == socket.SCM_RIGHTS:
                fds = struct.unpack(f"<{len(cmsg_data) // 4}i", cmsg_data)
                for fd in fds:
                    try:
                        os.close(fd)
                    except OSError:
                        pass

        if not data:
            log("Wayland display closed")
            break
        buf.extend(data)

        while len(buf) >= 8:
            obj_id, size_op = struct.unpack_from("<II", buf, 0)
            size = size_op >> 16
            opcode = size_op & 0xFFFF
            if size < 8:
                log(f"Malformed header size={size}")
                return 1
            if len(buf) < size:
                break

            payload = bytes(buf[8:size])
            del buf[:size]

            # wl_display (id=1)
            if obj_id == 1:
                if opcode == 0 and len(payload) >= 12:
                    err_obj, err_code = struct.unpack_from("<II", payload, 0)
                    err_msg, _ = unpack_str(payload, 8)
                    log(f"wl_display ERROR obj={err_obj} code={err_code} msg={err_msg}")
                continue

            # wl_registry (id=2)
            if obj_id == 2 and opcode == 0 and len(payload) >= 8:
                (gname,) = struct.unpack_from("<I", payload, 0)
                iface, off = unpack_str(payload, 4)
                (ver,) = struct.unpack_from("<I", payload, off)
                if iface == "zwp_input_method_v1" and im_v1_id == 0:
                    im_v1_id = 3
                    bind_payload = struct.pack("<I", gname) + pack_str(iface) + struct.pack("<II", min(ver, 1), im_v1_id)
                    sock.sendall(pack_msg(2, 0, bind_payload))
                    log(f"Bound {iface} (global={gname}, v={ver}) -> id={im_v1_id}")
                continue

            # zwp_input_method_v1 (id=3)
            if im_v1_id and obj_id == im_v1_id:
                if opcode == 0 and len(payload) >= 4:
                    # activate(new_id id)
                    (ctx_id,) = struct.unpack_from("<I", payload, 0)
                    active_ctx_id = ctx_id
                    log(f"ACTIVATE ctx={ctx_id}")
                    notify_fullboard(True)
                elif opcode == 1 and len(payload) >= 4:
                    # deactivate(object context)
                    (ctx_id,) = struct.unpack_from("<I", payload, 0)
                    log(f"DEACTIVATE ctx={ctx_id}")
                    try:
                        # zwp_input_method_context_v1.destroy (opcode 0)
                        sock.sendall(pack_msg(ctx_id, 0, b""))
                    except OSError:
                        pass
                    if ctx_id == active_ctx_id:
                        active_ctx_id = 0
                    notify_fullboard(False)
                continue

            # Ignore context events (surrounding_text, reset, content_type, etc.)

    notify_fullboard(False)
    try:
        sock.close()
    except OSError:
        pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
