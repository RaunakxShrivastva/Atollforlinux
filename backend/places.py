"""Trusted Places monitor for Glance-Linux via NetworkManager (nmcli)."""

from __future__ import annotations

import subprocess
from typing import List, Optional


def get_active_wifi_ssid() -> Optional[str]:
    """Return the currently connected Wi-Fi SSID using nmcli, or None if not connected."""
    try:
        res = subprocess.run(
            ["nmcli", "-t", "-f", "ACTIVE,SSID", "dev", "wifi"],
            capture_output=True,
            text=True,
            timeout=2.0,
        )
        if res.returncode != 0:
            return None
        for line in res.stdout.splitlines():
            if line.startswith("yes:"):
                ssid = line.split(":", 1)[1].strip()
                if ssid:
                    return ssid
    except Exception:
        return None
    return None


def is_trusted_place(trusted_ssids: List[str], enabled: bool = True) -> tuple[bool, Optional[str]]:
    """Return (is_trusted, active_ssid).

    If Trusted Places is disabled or no trusted SSIDs are configured, returns (True, active_ssid).
    """
    active = get_active_wifi_ssid()
    if not enabled or not trusted_ssids:
        return True, active
    if not active:
        return False, None
    return (active in trusted_ssids), active
