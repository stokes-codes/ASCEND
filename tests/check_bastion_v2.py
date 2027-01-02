"""Offline layout, circulation, budget & palette validator for Cliffside Bastion Lobby V2.

Does NOT touch live src/shared/Bastion.luau and does NOT prove Roblox Studio lighting or gameplay.
"""
from __future__ import annotations

import json
import math
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
DIR = ROOT / "assets/blender/bastion_v2_blockout"
LAYOUT_PATH = DIR / "bastion_v2_layout.json"
SCRIPT_PATH = DIR / "build_bastion_v2_blockout.py"
BRIEF_PATH = ROOT / "docs/art/gemini/ART17_BASTION_V2_BRIEF.md"
RENDERS_DIR = DIR / "renders"

REQUIRED_RENDERS = (
    "01_spawn_eye_level.png",
    "02_overhead_plan.png",
    "03_portals_and_bays.png",
    "04_shop_and_practice.png",
    "bastion_v2_blockout_sheet.png",
    "bastion_v2_reference_board.png",
)

EXPECTED_BAY_MODES = {
    "Solo": "Tower",
    "Duo": "Tower",
    "Trio": "Tower",
    "Squad": "Tower",
    "Limitless": "Limitless",
    "LimitlessDuo": "Limitless",
    "LimitlessTrio": "Limitless",
    "LimitlessSquad": "Limitless",
}

BANNED_GOLD_HEXES = ("EBC86E", "F5C542", "FFD700", "EAB308")


def fail(msg: str) -> None:
    sys.exit(f"FAIL [bastion_v2]: {msg}")


def main() -> None:
    for path in (LAYOUT_PATH, SCRIPT_PATH, BRIEF_PATH):
        if not path.is_file() or path.stat().st_size == 0:
            fail(f"missing or empty required file: {path.relative_to(ROOT)}")

    for fname in REQUIRED_RENDERS:
        rp = RENDERS_DIR / fname
        if not rp.is_file() or rp.stat().st_size < 10_000:
            fail(f"missing or suspiciously small render: {rp.relative_to(ROOT)}")

    # Banned saturated yellow-gold hex check
    for path in (LAYOUT_PATH, SCRIPT_PATH, BRIEF_PATH):
        upper = path.read_text().upper()
        for hx in BANNED_GOLD_HEXES:
            if hx in upper:
                fail(f"banned gold hex #{hx} found in {path.relative_to(ROOT)}")

    data = json.loads(LAYOUT_PATH.read_text())
    speed = float(data["walkSpeedStudsPerSec"])
    if speed != 16.0:
        fail(f"expected standard Roblox WalkSpeed 16.0, got {speed}")

    sx, sz = data["spawn"]["at"]
    bounds = data["playableBounds"]

    def inside(pt: list[float], pad: float = 4.0) -> bool:
        x, z = pt
        return (bounds["minX"] + pad <= x <= bounds["maxX"] - pad) and (bounds["minZ"] + pad <= z <= bounds["maxZ"] - pad)

    if not inside([sx, sz]):
        fail(f"spawn {(sx, sz)} outside playable bounds")

    # Primary gates: <= 8.0 s (<= 128 studs), forward of spawn, symmetric visibility
    gates_by_world = {}
    for gate in data["gates"]:
        world = gate["world"]
        gx, gz = gate["at"]
        if not inside([gx, gz]):
            fail(f"gate {world} {(gx, gz)} outside playable bounds")
        if gz >= sz:
            fail(f"gate {world} must sit north (-Z) of spawn")
        dist = math.hypot(gx - sx, gz - sz)
        secs = dist / speed
        if dist > 128.0 or secs > 8.0:
            fail(f"gate {world} too far from spawn: {dist:.2f} studs ({secs:.2f}s > 8.0s)")
        gates_by_world[world] = (gx, gz)

    if set(gates_by_world.keys()) != {"Tower", "Limitless"}:
        fail(f"expected Tower and Limitless gates, got {set(gates_by_world.keys())}")

    # Services: <= 12.0 s (<= 192 studs)
    for key in ("shop", "practiceYard"):
        svc = data["services"][key]
        px, pz = svc["at"]
        if not inside([px, pz]):
            fail(f"service {key} {(px, pz)} outside playable bounds")
        dist = math.hypot(px - sx, pz - sz)
        secs = dist / speed
        if dist > 192.0 or secs > 12.0:
            fail(f"service {key} too far from spawn: {dist:.2f} studs ({secs:.2f}s > 12.0s)")

    # Party bays match src/shared/Bastion.luau modes, disjoint, adjacent to gate
    bay_reach = float(data["bayReach"])
    bays = data["bays"]
    if len(bays) != 8:
        fail(f"expected 8 party bays, got {len(bays)}")

    seen = {}
    for bay in bays:
        mode = bay["mode"]
        world = bay["world"]
        if EXPECTED_BAY_MODES.get(mode) != world:
            fail(f"unexpected bay mode/world pairing: {mode} / {world}")
        if mode in seen:
            fail(f"duplicate bay mode: {mode}")
        bx, bz = bay["at"]
        if not inside([bx, bz]):
            fail(f"bay {mode} {(bx, bz)} outside playable bounds")
        gx, gz = gates_by_world[world]
        gd = math.hypot(bx - gx, bz - gz)
        if gd > 24.0:
            fail(f"bay {mode} too far from {world} gate: {gd:.2f} studs (> 24)")
        seen[mode] = (bx, bz)

    modes = list(seen.keys())
    min_pair = bay_reach * 2.0 + 1.0  # >= 8.0 studs center-to-center
    for i in range(len(modes)):
        for j in range(i + 1, len(modes)):
            a, b = seen[modes[i]], seen[modes[j]]
            d = math.hypot(a[0] - b[0], a[1] - b[1])
            if d < min_pair:
                fail(f"bays {modes[i]} and {modes[j]} too close: {d:.2f} < {min_pair:.2f}")

    # Cross-check exact bay mode names against live src/shared/Bastion.luau
    bastion_src = (ROOT / "src/shared/Bastion.luau").read_text()
    live_modes = set(re.findall(r'mode\s*=\s*"([^"]+)"', bastion_src))
    if live_modes != set(seen.keys()):
        fail(f"bay mode mismatch with src/shared/Bastion.luau: {sorted(seen)} vs {sorted(live_modes)}")

    # 20-player circulation & step-free accessibility
    circ = data["circulation"]
    if circ["centralAvenueWidth"] < 18.0:
        fail(f"centralAvenueWidth {circ['centralAvenueWidth']} < 18.0")
    if circ["branchAisleWidth"] < 12.0:
        fail(f"branchAisleWidth {circ['branchAisleWidth']} < 12.0")
    if circ["stepFree"] is not True or circ["mandatoryStairs"] != 0:
        fail("Bastion V2 must remain step-free with zero mandatory stairs")

    # Mobile budgets & safe perimeter
    budgets = data["budgets"]
    if budgets["activeLights"] > 14:
        fail(f"activeLights {budgets['activeLights']} > 14")
    if budgets["sharedMaterials"] > 10:
        fail(f"sharedMaterials {budgets['sharedMaterials']} > 10")
    if budgets["parapetHeight"] < 4.0:
        fail(f"parapetHeight {budgets['parapetHeight']} < 4.0")

    # Zero collision on all distant scenery
    if not data["distantScenery"]:
        fail("missing distantScenery entries")
    for item in data["distantScenery"]:
        if item.get("canCollide") is not False:
            fail(f"distant scenery {item.get('name')} must have canCollide == False")

    print(
        "PASS [bastion_v2]: "
        f"bounds={bounds['width']}x{bounds['depth']}, "
        f"maxGate={budgets['maxGateWalkSeconds']:.2f}s, "
        f"maxService={budgets['maxServiceWalkSeconds']:.2f}s, "
        f"lights={budgets['activeLights']}, "
        f"materials={budgets['sharedMaterials']}, "
        f"bays={len(bays)}, renders={len(REQUIRED_RENDERS)}"
    )


if __name__ == "__main__":
    main()
