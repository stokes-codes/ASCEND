"""Compare proposed layouts before Blender. A match never authorizes import."""
import json
import sys
from pathlib import Path

from stage import EXPECTED, check, forearms, near, roblox, spawn_points


def turned(pos):
    x, y, z = roblox(pos)
    return [-x, y, -z]


def compare(actor, room):
    check(actor["status"] == "PROPOSED_BLOCKOUT_SPEC" and actor["assetId"] == "ash_cantor_v1",
          "expected AshCantor blockout")
    check(room["status"] == "PROPOSED_ROOM_LAYOUT" and room["assetId"] == "muted_nave_v1",
          "expected Muted Nave layout")
    parents = {k: part["parentLimb"] for k, part in actor["parts"].items()}
    holds = []
    if actor["facingBlender"] == "-Y":
        side = {"RightArm": "LeftArm", "LeftArm": "RightArm"}
        if "FocusCenser" in parents:
            print("Focus after 180 degree yaw:", side[parents["FocusCenser"]])
    else:
        holds.append("review changed facing convention")
    try:
        forearms(parents)
    except ValueError as exc:
        holds.append(str(exc))
    positions = spawn_points(room)
    check(len(positions) == len(EXPECTED), "unexpected marker count")
    targets = dict(zip(("Entry", "A1", "A2", "B1", "B2"), EXPECTED))
    sources = dict(zip(targets, positions))
    for name, x, z in (("NorthDais", 0, -38), ("EastCollapsedColumn", 16, -13)):
        rows = [r for r in room["placements"] if r["instanceName"] == name]
        check(len(rows) == 1, f"missing or duplicate {name}")
        sources[name] = rows[0]["locationBlender"]
        # Compare footprint centers only. Mesh origins and proxy heights differ.
        targets[name] = [x, sources[name][2], z]
    for name, pos in sources.items():
        print(name, "raw", roblox(pos), "yaw180", turned(pos), "fixture", targets[name])
    for transform in (roblox, turned):
        mismatch = [k for k, v in sources.items() if not near(transform(v), targets[k])]
        if not mismatch:
            break
    else:
        holds.append("neither room orientation matches all #101 anchors")
    return holds


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit("usage: compare_plans.py BLOCKOUT.json LAYOUT.json")
    try:
        reasons = compare(*(json.loads(Path(p).read_text(encoding="utf8")) for p in sys.argv[1:]))
    except (OSError, ValueError, KeyError, TypeError, IndexError, OverflowError) as exc:
        sys.exit(f"Invalid plan: {exc}")
    if reasons:
        sys.exit("Hold: " + ", ".join(reasons))
    print("Plan comparison only. Generated metadata and Studio checks still required.")
