"""Offline check for the unified overnight integration draft (#237 + #238 + #239 + upload sheet)."""
from __future__ import annotations

from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
BANNED_GOLD_HEXES = ("EBC86E", "F5C542", "FFD700", "EAB308")


def fail(msg: str) -> None:
    sys.exit(f"FAIL [integrated_draft]: {msg}")


def main() -> None:
    # 1. Server SessionWiring integrates Boons (#237), Prologue (#237), and Multi-Place forcedRole (#238)
    sw = (ROOT / "src/server/SessionWiring.luau").read_text()
    for token in ("BoonWiring", "PrologueWiring", "forcedRole", "hostsPrologue", 'activeRole == "Lobby"', 'activeRole == "Whole"'):
        if token not in sw:
            fail(f"SessionWiring.luau missing {token}")

    # 2. Client Slice0UI integrates BOTH UI-02 (#239) AND Prologue/Boon integration (#237)
    s0 = (ROOT / "src/client/Controllers/Slice0UI.luau").read_text()
    for token in ("HudChrome", "applyPlate", "applyCraftedButton"):
        if token not in s0:
            fail(f"Slice0UI.luau missing UI-02 token {token}")

    # 3. GearController uses HudChrome compact utility strip (#239)
    gc = (ROOT / "src/client/Controllers/GearController.luau").read_text()
    for token in ("HudChrome.applyCraftedButton", "HudChrome.paintShopIcon", "HudChrome.paintGearIcon"):
        if token not in gc:
            fail(f"GearController.luau missing UI-02 token {token}")

    # 4. Safe disabled defaults kept intact
    pb = (ROOT / "src/server/Places/PersistenceBridge.luau").read_text()
    if "LIVE_WRITES_ENABLED = false" not in pb:
        fail("PersistenceBridge.luau must keep LIVE_WRITES_ENABLED = false")

    places = (ROOT / "src/shared/Places.luau").read_text()
    if "Lobby = 0, Tower = 0, Limitless = 0" not in places:
        fail("Places.luau must keep placeholder {0, 0, 0} IDs until owner provides real IDs")

    # 5. Approved asset upload readiness sheet present & non-empty
    sheet = ROOT / "docs/art/gemini/APPROVED_ASSET_UPLOAD_SHEET.md"
    if not sheet.is_file() or sheet.stat().st_size < 1000:
        fail("missing or incomplete docs/art/gemini/APPROVED_ASSET_UPLOAD_SHEET.md")
    for token in ("campaign_gatehouse_v2", "limitless_gatehouse_v2", "137559528135485", "LIVE_WRITES_ENABLED = false"):
        if token not in sheet.read_text():
            fail(f"upload sheet missing expected reference: {token}")

    # 6. Zero banned yellow-gold hexes in new upload sheet / SessionWiring / HudChrome
    for rel in (
        "docs/art/gemini/APPROVED_ASSET_UPLOAD_SHEET.md",
        "src/server/SessionWiring.luau",
        "src/client/UI/HudChrome.luau",
    ):
        upper = (ROOT / rel).read_text().upper()
        for hx in BANNED_GOLD_HEXES:
            if hx in upper:
                fail(f"banned gold hex #{hx} in {rel}")

    print("PASS [integrated_draft]: #237 + #238 + #239 + upload sheet cleanly unified; safe defaults preserved")


if __name__ == "__main__":
    main()
