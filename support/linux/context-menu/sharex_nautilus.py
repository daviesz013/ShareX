"""ShareX "Send to <device>" submenu for Nautilus (needs nautilus-python).

Optional alternative to the per-device scripts: the submenu lists the paired
devices from `sharex-cli devices` and refreshes the list of devices found on
the network in the background, so there is nothing to regenerate.

Install with: sharex-context-menu install --nautilus-extension
Requires: python3-nautilus (Debian/Ubuntu) / nautilus-python (Fedora, Arch).
No shell is involved anywhere: every path and fingerprint is a list element.
"""

import os
import re
import shutil
import subprocess
import threading
import time

import gi

try:
    gi.require_version("Nautilus", "4.0")
except ValueError:
    gi.require_version("Nautilus", "3.0")
from gi.repository import GObject, Nautilus  # noqa: E402

FINGERPRINT = re.compile(r"^[0-9A-Fa-f]{8,128}$")
CACHE_SECONDS = 30


def _find(name):
    found = shutil.which(name)
    if found:
        return found
    for directory in (os.path.expanduser("~/.local/bin"), "/opt/sharex", "/usr/local/bin"):
        candidate = os.path.join(directory, name)
        if os.access(candidate, os.X_OK):
            return candidate
    return None


def parse_devices(output):
    """Parses `sharex-cli devices` output into [(fingerprint, state, alias)]."""
    devices = []
    for line in output.splitlines():
        parts = line.split("\t", 2)
        if len(parts) == 3 and FINGERPRINT.match(parts[0]):
            devices.append((parts[0].lower(), parts[1], parts[2]))
    return devices


class ShareXMenu(GObject.GObject, Nautilus.MenuProvider):
    def __init__(self):
        super().__init__()
        self._devices = []
        self._loaded_at = 0.0
        self._refreshing = False

    def _run_devices(self, discover):
        cli = os.environ.get("SHAREX_CLI") or _find("sharex-cli")
        if not cli:
            return []
        args = [cli, "devices"] + (["--discover"] if discover else [])
        try:
            result = subprocess.run(args, capture_output=True, text=True, timeout=15, check=False)
        except (OSError, subprocess.SubprocessError):
            return []
        return parse_devices(result.stdout) if result.returncode == 0 else []

    def _background_refresh(self):
        devices = self._run_devices(discover=True)
        if devices:
            self._devices = devices
        self._loaded_at = time.monotonic()
        self._refreshing = False

    def _current_devices(self):
        if not self._devices and self._loaded_at == 0.0:
            self._devices = self._run_devices(discover=False)
            self._loaded_at = time.monotonic()
        if time.monotonic() - self._loaded_at > CACHE_SECONDS and not self._refreshing:
            self._refreshing = True
            threading.Thread(target=self._background_refresh, daemon=True).start()
        return [d for d in self._devices if d[1] != "offline"] or self._devices

    @staticmethod
    def _send(_menu_item, helper, args, paths):
        subprocess.Popen([helper] + args + ["--"] + paths, stdin=subprocess.DEVNULL)

    def get_file_items(self, *args):
        files = args[-1]  # Nautilus 3 passes (window, files), Nautilus 4 only (files)
        paths = []
        for item in files:
            if item.get_uri_scheme() != "file":
                return []
            path = item.get_location().get_path()
            if path:
                paths.append(path)
        helper = _find("sharex-send-to")
        if not paths or not helper:
            return []

        top = Nautilus.MenuItem(name="ShareX::send", label="Send with ShareX", icon="document-send")
        submenu = Nautilus.Menu()
        top.set_submenu(submenu)
        for fingerprint, _state, alias in self._current_devices():
            entry = Nautilus.MenuItem(name="ShareX::device::" + fingerprint, label=alias)
            entry.connect("activate", self._send, helper, ["--device", fingerprint], paths)
            submenu.append_item(entry)
        choose = Nautilus.MenuItem(name="ShareX::choose", label="Choose device...")
        choose.connect("activate", self._send, helper, ["--choose"], paths)
        submenu.append_item(choose)
        return [top]
