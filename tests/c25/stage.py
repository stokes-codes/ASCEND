"""Read-only C25 preflight for generated ART-03 JSON. Never loads scripts or assets."""
import json
import math
import sys
from pathlib import Path

LIMBS = {"Head", "Torso", "Chest", "LeftArm", "RightArm", "LeftLeg", "RightLeg"}


def check(ok, reason):
    if not ok:
        raise ValueError(reason)


def point(v):
    check(isinstance(v, list) and len(v) == 3 and all(
        type(x) in (int, float) and math.isfinite(x) for x in v), "invalid XYZ")
    return v


def roblox(v):
    x, y, z = point(v)
    return [x, z, -y]


def near(a, b):
    return all(abs(x-y) <= 0.001 for x, y in zip(point(a), point(b)))


def forearms(parents):
    missing = [side + "Forearm" for side in ("Left", "Right")
               if parents.get(side + "Forearm") != side + "Arm"]
    check(not missing, "missing separate forearms or wrong parents: " + ", ".join(missing))


def actor(m):
    check(m["status"] == "PROPOSED_GENERATED_ASSET", "need generated actor")
    check(m["units"]["blenderUnit"] == "1 Roblox stud" and
          m["units"]["blenderUp"] == "Z", "scale or up axis")
    parts = m["triangles"]["parts"]
    check(LIMBS <= set(parts) and all(type(t) is int and t > 0 for t in parts.values()),
          "rig or triangle count")
    check(sum(parts.values()) == m["triangles"]["total"] <= 3500, "actor budget")
    forearms({name: m["parentLimb"][name] for name in parts})
    check(abs(m["feetLowestVertexZ"]) <= 0.001, "feet")
    for name in parts:
        parent = m["parentLimb"][name]
        check(parent == name if name in LIMBS else parent in LIMBS, "parent")
        pivot = point(m["pivotsBlender"][name])
        center = point(m["boundingBoxesBlender"][name]["center"])
        offset = roblox([x-y for x, y in zip(center, pivot)])
        check(near(offset, m["weldOffsetsRoblox"][name]), f"{name} weld")


# Snapshot of tests/c24/Nave.luau in #101 at 121db0f, in wave/slot order.
EXPECTED = [[0,0,36], [-6,0,14], [6,0,14], [-8,2,-35], [6,2,-35]]


def spawn_points(m):
    markers = m["provisionalMarkers"]
    return [markers["playerSouthEntranceBlender"], *markers["waveAStalkerSpawnsBlender"],
            markers["waveBStalkerSpawnBlender"], markers["waveBAshCantorDaisSpawnBlender"]]


def room(m):
    check(m["status"] == "PROPOSED_GENERATED_ROOM", "need generated room")
    bounds = m["roomBounds"]
    check((bounds["width"], bounds["length"], bounds["daisRise"]) == (52, 96, 2)
          and bounds["centerAisleClearWidth"] >= 16, "room dimensions")
    tris = m["measuredTotalTriangles"]
    check(type(tris) is int and 0 < tris <= 18000, "room budget")
    rows = m["placements"]
    by_name = {r["instanceName"]: r for r in rows}
    check(len(by_name) == len(rows) == m["placedInstanceCount"], "instance count")
    roof = 0
    for r in rows:
        pos = roblox(r["locationBlender"])
        check(near(pos, r["locationRoblox"]), "axis conversion")
        if r["moduleId"] == "nave_vault_rib":
            check(r["collection"] == "RoofVisual" and pos[1] >= 24, "roof separation")
            roof += 1
    check(roof > 0, "missing vault")
    check(by_name["NorthDais"]["locationRoblox"][2] < 0, "dais faces wrong end for #101")
    slots = spawn_points(m)
    expected = EXPECTED
    check(len(slots) == len(expected) and all(near(roblox(p), q) for p, q in zip(slots, expected)),
          "reconcile #101 entry and slots")


def validate(m):
    {"ash_cantor_v1": actor, "muted_nave_v1": room}[m["assetId"]](m)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage: python3 tests/c25/stage.py GENERATED_MANIFEST.json")
    try:
        validate(json.loads(Path(sys.argv[1]).read_text(encoding="utf8")))
    except (OSError, ValueError, KeyError, TypeError, OverflowError) as exc:
        sys.exit(f"Hold for review: {exc}")
    print("Metadata checks passed. Geometry, collisions and Studio sign-off pending.")
