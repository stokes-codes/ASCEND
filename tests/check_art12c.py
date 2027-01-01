"""Offline ART-12 lobby C contract check.

Runs the pure-Python validator. This is not a Blender or Roblox Studio test.
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "assets/blender/lobby_c/validate_lobby_c.py"
PORTAL = ROOT / "tests/check_portal_fx.py"


def main() -> int:
    proc = subprocess.run([sys.executable, str(SCRIPT)], cwd=ROOT)
    if proc.returncode != 0:
        return proc.returncode
    portal = subprocess.run([sys.executable, str(PORTAL)], cwd=ROOT)
    return portal.returncode


if __name__ == "__main__":
    raise SystemExit(main())
