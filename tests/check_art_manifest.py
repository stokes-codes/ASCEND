"""Offline checks for ASCEND's indexed GLB exports. No imports or uploads."""
import json
from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "assets/blender"


def check(ok, detail):
    if not ok:
        raise ValueError(detail)


def asset(name):
    path = (ROOT / name).resolve()
    check(path.is_relative_to(ART) and path.is_file() and path.stat().st_size, name)
    return path


def triangles(name):
    raw = asset(name).read_bytes()
    magic, version, size, length, kind = struct.unpack_from("<4sIII4s", raw)
    check((magic, version, size, kind) == (b"glTF", 2, len(raw), b"JSON"), name)
    check(0 < length <= size - 20 and length % 4 == 0, name)
    doc = json.loads(raw[20:20 + length])
    counts = {}
    for node in doc["nodes"]:
        if "mesh" not in node:
            continue
        key = node["name"]
        check(key not in counts, key)
        counts[key] = 0
        for primitive in doc["meshes"][node["mesh"]]["primitives"]:
            count = doc["accessors"][primitive["indices"]]["count"]
            check(primitive.get("mode", 4) == 4 and count > 0 and count % 3 == 0, key)
            counts[key] += count // 3
    return counts


def validate(manifest):
    rule = manifest["visualOverlayRule"]
    check(rule["artMeshesAreVisualOnly"] is True, "visual only")
    for key in ("canCollide", "canTouch", "canQuery"):
        check(rule[key] is False, key)
    seen = set()
    for item in manifest["assets"]:
        if item["sourceReadme"]:
            asset(item["sourceReadme"])
        for entry in item.get("pieces", [item]):
            key = entry["id"]
            check(key not in seen, key)
            seen.add(key)
            files = entry["files"]
            for path in files.values():
                asset(path)
            spec = entry["triangles"]
            actual = triangles(files["glb"])
            if isinstance(spec, int):
                expected = {entry["meshObject"]: spec}
            else:
                expected = spec.get("parts") or {spec["meshObject"]: spec["total"]}
                check(sum(expected.values()) == spec["total"] <= spec["budget"], key)
                if "meshParts" in entry:
                    check(set(entry["meshParts"]) == set(expected), key)
            check(actual == expected, (key, actual, expected))
            if key == "stalker_v2_1":
                check(triangles(files["chestGlb"]) == {"Chest": expected["Chest"]}, "Chest")
            print(key, sum(actual.values()))
    check({"stalker_v2_1", "keeper_npc_v1", "sanctuary_tower_gate_v1",
           "gothic_pillar_v1", "gothic_brazier_v1", "gothic_arch_bay_v1"} <= seen, seen)


if __name__ == "__main__":
    validate(json.loads((ART / "IMPORT_MANIFEST.json").read_text()))
