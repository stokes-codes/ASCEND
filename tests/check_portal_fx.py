"""Offline portal FX contract check. Not a Roblox Studio test."""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FX = ROOT / "assets/blender/lobby_c/portal_fx.json"
MODULE = ROOT / "src/client/Effects/PortalFX.luau"


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    raise SystemExit(1)


def main() -> int:
    if not MODULE.exists():
        fail("missing src/client/Effects/PortalFX.luau")
    text = MODULE.read_text(encoding="utf-8")
    for needle in ("CanCollide = false", "presets", "Low", "High", "Campaign", "Limitless"):
        if needle not in text:
            fail(f"PortalFX.luau missing {needle}")
    if "SurfaceGui" in text:
        fail("PortalFX must not paint labels on the portal surface")
    if "findImportedPortal" not in text:
        fail("PortalFX must reuse imported portal meshes when they exist")
    if "CanTouch = false" not in text:
        fail("PortalFX parts must stay non-touching")
    data = json.loads(FX.read_text(encoding="utf-8"))
    if data["presets"]["High"]["particlesPerPortal"] > 12:
        fail("High particle count exceeds 12")
    if data["presets"]["Low"]["particlesPerPortal"] > 4:
        fail("Low particle count exceeds 4")
    if data["gates"]["Campaign"]["at"] != [-40, 0, -28]:
        fail("Campaign gate moved")
    if data["gates"]["Limitless"]["at"] != [40, 0, -28]:
        fail("Limitless gate moved")
    print(json.dumps({"result": "PASS", "module": str(MODULE), "fx": str(FX)}, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
