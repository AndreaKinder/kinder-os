#!/usr/bin/env python3
"""Abre o enfoca Heronite al pulsar el botón Xbox / Guide de un mando.

No requiere paquetes externos (solo biblioteca estándar de Python 3).
Soporta conexión y desconexión en caliente (USB y Bluetooth).
"""

import fcntl
import json
import os
import re
import select
import signal
import struct
import subprocess
import sys
import time

EV_KEY = 0x01
KEY_HOMEPAGE = 0xAC  # 172 (algunos mandos Xbox por Bluetooth)
BTN_MODE = 0x13C     # 316 (botón Xbox / Guide estándar)
TRIGGER_CODES = {BTN_MODE, KEY_HOMEPAGE}

INPUT_EVENT = struct.Struct("llHHi")
COOLDOWN = 1.0
SCAN_INTERVAL = 2.0

_running = True


def _handle_signal(_signum: int, _frame: object) -> None:
    global _running
    _running = False


def find_gamepad_devices() -> set[str]:
    """Devuelve rutas /dev/input/eventX de mandos conectados."""
    try:
        with open("/proc/bus/input/devices", "r", encoding="utf-8", errors="ignore") as f:
            content = f.read()
    except OSError:
        return set()

    devices: set[str] = set()
    for block in content.split("\n\n"):
        handlers_match = re.search(r"^H: Handlers=(.*)$", block, re.MULTILINE)
        if not handlers_match:
            continue
        handlers = handlers_match.group(1)
        event_match = re.search(r"\b(event\d+)\b", handlers)
        if not event_match:
            continue

        is_joystick = re.search(r"\bjs\d+\b", handlers) is not None
        name_match = re.search(r'^N: Name="(.*)"$', block, re.MULTILINE)
        name = name_match.group(1).lower() if name_match else ""
        is_xbox = "xbox" in name or "x-box" in name

        if is_joystick or is_xbox:
            devices.add(f"/dev/input/{event_match.group(1)}")

    return devices


def find_heronite_window_id() -> int | None:
    """Busca si ya hay una ventana de Heronite abierta en Niri."""
    try:
        res = subprocess.run(
            ["niri", "msg", "-j", "windows"],
            capture_output=True,
            text=True,
            timeout=1.5,
            check=False,
        )
        if res.returncode != 0 or not res.stdout.strip():
            return None
        windows = json.loads(res.stdout)
        for win in windows:
            app_id = (win.get("app_id") or "").lower()
            if "heronite" in app_id:
                win_id = win.get("id")
                if isinstance(win_id, int):
                    return win_id
    except Exception:
        pass
    return None


def open_or_focus_heronite() -> None:
    """Enfoca Heronite si está abierto, o lo lanza mediante Niri."""
    win_id = find_heronite_window_id()
    if win_id is not None:
        try:
            subprocess.run(
                ["niri", "msg", "action", "focus-window", "--id", str(win_id)],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=1.5,
                check=False,
            )
            return
        except Exception:
            pass

    try:
        res = subprocess.run(
            ["niri", "msg", "action", "spawn", "--", "heronite-rs"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=1.5,
            check=False,
        )
        if res.returncode == 0:
            return
    except Exception:
        pass

    try:
        subprocess.Popen(
            ["heronite-rs"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
    except Exception:
        pass


def main() -> int:
    signal.signal(signal.SIGTERM, _handle_signal)
    signal.signal(signal.SIGINT, _handle_signal)

    lock_path = f"/tmp/niri-xbox-heronite-{os.getuid()}.lock"
    lock_file = open(lock_path, "w")
    try:
        fcntl.flock(lock_file, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        return 0

    open_fds: dict[str, int] = {}
    last_scan = 0.0
    last_trigger = 0.0
    event_size = INPUT_EVENT.size

    try:
        while _running:
            now = time.monotonic()
            if now - last_scan >= SCAN_INTERVAL or not open_fds:
                current_devs = find_gamepad_devices()

                for path in list(open_fds):
                    if path not in current_devs:
                        try:
                            os.close(open_fds.pop(path))
                        except OSError:
                            pass

                for path in current_devs:
                    if path not in open_fds:
                        try:
                            fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
                            open_fds[path] = fd
                        except OSError:
                            pass

                last_scan = now

            if not open_fds:
                time.sleep(SCAN_INTERVAL)
                continue

            fd_to_path = {fd: path for path, fd in open_fds.items()}
            try:
                ready, _, _ = select.select(list(fd_to_path), [], [], SCAN_INTERVAL)
            except (OSError, ValueError):
                continue

            for fd in ready:
                path = fd_to_path.get(fd)
                if path is None:
                    continue
                try:
                    data = os.read(fd, event_size * 32)
                except BlockingIOError:
                    continue
                except OSError:
                    try:
                        os.close(open_fds.pop(path, fd))
                    except OSError:
                        pass
                    continue

                if not data:
                    try:
                        os.close(open_fds.pop(path, fd))
                    except OSError:
                        pass
                    continue

                now = time.monotonic()
                for offset in range(0, len(data) - (len(data) % event_size), event_size):
                    _, _, ev_type, code, value = INPUT_EVENT.unpack_from(data, offset)
                    if ev_type == EV_KEY and value == 1 and code in TRIGGER_CODES:
                        if now - last_trigger >= COOLDOWN:
                            open_or_focus_heronite()
                            last_trigger = now
    finally:
        for fd in open_fds.values():
            try:
                os.close(fd)
            except OSError:
                pass
        lock_file.close()

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
