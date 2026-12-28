"""Read-only ASCEND staging checks for flat, indexed Blender GLB exports."""
import json
import math
from pathlib import Path
import struct
import sys

from clearance import check_slots

NAVE, SPAN = "muted_nave_v1", "reliquary_span_v1"
CANTOR, WARDEN = "ash_cantor_v1", "vault_warden_v1"
CHOIR, WELL = "hollow_choir_v1", "sentinel_well_v1"
SENTINEL = "hollow_sentinel_v1"
LIMIT = {SENTINEL: 8000, CHOIR: 18000, WELL: 20000, NAVE: 18000, SPAN: 18000, CANTOR: 3500, WARDEN: 5000}


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def point(p):
    require(len(p) == 3 and all(type(n) in (int, float) and math.isfinite(n) for n in p), "XYZ")
    return p


def xyz(p):
    x, y, z = point(p)
    return [x, z, -y]


def match(a, b, label):
    require(all(abs(i-j) <= .001 for i, j in zip(point(a), point(b))), label)


def export(root, name, suffix):
    path = (root / name).resolve()
    require(path.is_relative_to(root) and path.suffix.lower() == suffix and path.is_file()
            and path.stat().st_size > 0, f"missing or outside pack: {Path(name).name}")
    return path


def ref(items, index):
    require(type(index) is int and 0 <= index < len(items), "invalid GLB reference")
    return items[index]


def glb(path):
    raw = path.read_bytes()
    magic, version, size, length, kind = struct.unpack_from("<4s4I", raw)
    require((magic, version, size, kind) == (b"glTF", 2, len(raw), 0x4E4F534A), "GLB header")
    doc = json.loads(raw[20:20+length])
    binary, kind = struct.unpack_from("<II", raw, 20+length)
    require(doc["asset"]["version"] == "2.0", "glTF version")
    require(kind == 0x004E4942 and binary+28+length == size, "GLB binary")
    buf, = doc["buffers"]
    require("uri" not in buf and 0 <= binary-buf["byteLength"] <= 3, "buffer")
    for view in doc["bufferViews"]:
        require(view["buffer"] == 0 and view["byteLength"] > 0 and
                0 <= view.get("byteOffset", 0) <= buf["byteLength"]-view["byteLength"], "view")
    for image in doc.get("images", []):
        ref(doc["bufferViews"], image["bufferView"])
    for texture in doc.get("textures", []):
        ref(doc["images"], texture["source"])
    for mat in doc["materials"]:
        for group in (mat, mat.get("pbrMetallicRoughness", {})):
            for key, value in group.items():
                if key.endswith("Texture"):
                    ref(doc["textures"], value["index"])
    counts, origins = {}, {}
    scene = ref(doc["scenes"], doc.get("scene", 0))
    for index in scene["nodes"]:
        node = ref(doc["nodes"], index)
        name = node["name"]
        require(name not in counts and not node.get("children") and "matrix" not in node,
                "expected flat unique nodes")
        match(node.get("scale", [1]*3), [1]*3, "unapplied scale")
        origins[name] = point(node.get("translation", [0]*3))
        total = 0
        for primitive in ref(doc["meshes"], node["mesh"])["primitives"]:
            ref(doc["materials"], primitive["material"])
            a = ref(doc["accessors"], primitive["indices"])
            pos = ref(doc["accessors"], primitive["attributes"]["POSITION"])
            require(primitive.get("mode", 4) == 4 and a["type"] == "SCALAR" and
                    a["count"] % 3 == 0 and pos["type"] == "VEC3" and pos["componentType"] == 5126, "indexed triangles")
            for acc, width in ((a, {5121:1, 5123:2, 5125:4}[a["componentType"]]), (pos, 12)):
                view = ref(doc["bufferViews"], acc["bufferView"])
                stride = view.get("byteStride", width)
                require(acc["count"] > 0 and stride >= width and
                        0 <= acc.get("byteOffset", 0) <= view["byteLength"] -
                        (acc["count"]-1)*stride-width, "accessor extent")
            total += a["count"] // 3
        require(total > 0, "empty mesh")
        counts[name] = total
    require(counts, "empty scene")
    return counts, origins


def actor(m, counts, origins):
    cantor = m["assetId"] == CANTOR
    if cantor:
        require(m["status"] == "PROPOSED_GENERATED_ASSET" and
                m["units"]["facingBlender"] == "-Y" and
                m["units"]["blenderUnit"] == "1 Roblox stud", "Cantor schema")
        parents = m["parentLimb"]
        require(counts == m["triangles"]["parts"] and sum(counts.values()) == m["triangles"]["total"],
                "Cantor triangles")
        for side in ("Left", "Right"):
            require(side+"Forearm" in counts and parents[side+"Forearm"] == side+"Arm", "forearm")
    else:
        require(m["status"] == "MEASURED_IN_BLENDER_PROVISIONAL_IMPORT_CANDIDATE" and
                m["facingBlender"] == "-Y" and m["handedness"] == "game-accurate", "enemy facing")
        parents = {name: part["parentLimb"] for name, part in m["parts"].items()}
        require(len(counts) == m["partCount"] <= 11 and sum(counts.values()) == m["measuredTriangles"]
                and counts == {k:v["triangles"] for k,v in m["parts"].items()}, "enemy triangles")
        if m["assetId"] == SENTINEL:
            require(m["kneelMode"] == "standard_hip_crouch_9_parts" and len(counts) == 9,
                    "review Sentinel rig mode")
            require(parents["SentinelBar"] == parents["WeaponGlow"] == "LeftArm",
                    "Sentinel weapon side after yaw")
            require({"Chest", "WeaponGlow"} <= set(m["untexturedRecolorableParts"]),
                    "Sentinel tint targets")
        else:
            for name, limb in (("VaultShield", "RightArm"), ("VaultMaul", "LeftArm")):
                if name in counts:
                    require(parents[name] == limb, name+" handedness")
            require(parents["ShieldGlow"] == "RightArm" and parents["WeaponGlow"] == "LeftArm",
                    "game left shield after yaw")
    require(set("Torso Head Chest LeftArm RightArm LeftLeg RightLeg".split()) <= counts.keys(), "rig")
    for name in counts:
        if name in ("LeftArm", "RightArm", "LeftLeg", "RightLeg"):
            require(origins[name][0] * (-1 if name.startswith("Left") else 1) > 0, "limb side")
        require(parents[name] in counts, "missing parent")
        if cantor:
            pivot = m["pivotsBlender"][name]
            center = m["boundingBoxesBlender"][name]["center"]
        else:
            part = m["parts"][name]
            pivot, center = part["pivotBlender"], part["bounds"]["centerBlender"]
        match(xyz(pivot), origins[name], name+" pivot")
        match([a-b for a,b in zip(xyz(center), xyz(pivot))], m["weldOffsetsRoblox"][name], name+" weld")


def collision(m):
    nave = m["assetId"] == NAVE
    proxies = {}
    for p in m["collisionProxies"]:
        name = p["name"]
        require(name not in proxies, "duplicate proxy")
        match(xyz(p["centerBlender"]), p["centerRoblox"], "proxy center")
        x, y, z = point(p["sizeBlender"])
        require(min(x,y,z) > 0, "proxy dimensions")
        match([x,z,y], p["sizeRoblox"], "proxy size")
        proxies[name] = p

    def covers(name, pos):
        p = proxies[name]
        require(all(abs(v-c) <= s/2 for v,c,s in zip(pos,p["centerRoblox"],p["sizeRoblox"])), name)

    key = m["assetId"]
    if key == CHOIR:
        covers("Proxy_CenterFloor", [0,0,38])
        for i in range(16):
            wall = proxies[f"Proxy_WallRing_{i:02d}"]
            angle = i * 22.5
            radians = math.radians(angle)
            match(wall["centerRoblox"], [41*math.cos(radians),12,-41*math.sin(radians)], "ring")
            match(wall["sizeRoblox"], [2,24,18], "ring size")
            require(wall["shape"] == f"box_rot_{angle:.1f}", "ring orientation")
        for side, sign in (("West",-1), ("East",1)):
            for x in (24,28,38,40):
                covers("Proxy_"+side+"Gallery", [sign*x,3,0])
            for end, z in (("N",-12), ("S",12)):
                name = f"Proxy_{side}Ramp_{end}"
                require(proxies[name]["shape"] == f"wedge_{side.lower()}_up", "ramp direction")
                match(proxies[name]["centerRoblox"], [18*sign,1.5,z], "ramp center")
                match(proxies[name]["sizeRoblox"], [12,3,12], "ramp extent")
                covers(f"Proxy_{side}GalleryEdge_{end}", [sign*30,7,z/12*20.5])
        return

    # Revised interior wall centers, independent of visual floor bounds.
    w, d, east, north, south = {
        NAVE: (26,48,24.2,46.9,46.6),
        SPAN: (36,36,34.8,34.8,34.6),
        WELL: (45,45,45,45,45),
    }[key]
    for sign, side in ((-1,"West"), (1,"East")):
        for offset in (-d+3, 0, d-3):
            covers("Proxy_"+side+"Wall", [sign*east,4,offset])
        for offset in (-w+3, 0, w-3):
            covers("Proxy_"+("North" if sign < 0 else "South")+"Wall",
                   [offset,4,-north if sign < 0 else south])
    if key == WELL:
        covers("Proxy_Floor", [0,0,-18])
        for ns, z in (("N",-22), ("S",22)):
            for ew, x in (("W",-22), ("E",22)):
                covers("Proxy_Pillar_"+ns+ew, [x,4,z])
        return
    if nave:
        require(proxies["Proxy_DaisRamp"]["shape"] == "wedge_north_up", "ramp slope")
        for sign in (-1,1):
            covers("Proxy_Floor", [sign*w,0,sign*d])
            covers("Proxy_DaisRamp", [sign*12,1,-24])
            covers("Proxy_NorthDais", [sign*10,2,-35])
        for name, pos in (("EastPew",[16,1,0]), ("WestPew",[-16,1,0]),
                          ("EastCollapsedColumn",[16,2,-13])):
            covers("Proxy_"+name, pos)
    else:
        for sign in (-1,1):
            covers("Proxy_Floor_NS", [12,0,36*sign])
            covers("Proxy_Floor_EW", [36*sign,0,12])
            for side in (-1,1):
                ns, ew = ("North" if sign < 0 else "South"), ("West" if side < 0 else "East")
                for offset in (12,24,36):
                    covers("Proxy_BridgeEdge_"+ns+ew, [12.5*side,4,offset*sign])
                    covers("Proxy_BridgeEdge_"+ew+ns, [offset*side,4,12.5*sign])


def bridge_jump(proxies):
    # Studio observation on #106 150f43e. This is a lower bound, not a physics test.
    edges = [p for p in proxies if p["name"].startswith("Proxy_BridgeEdge_")]
    require(len(edges) == 8, "expected eight bridge edges")
    for edge in edges:
        center, half = edge["centerRoblox"][1], edge["sizeRoblox"][1] / 2
        require(center-half <= 0 and center+half > 7,
                f'{edge["name"]} fails observed 7-stud jump envelope')


def validate(path):
    root = path.resolve().parent
    m = json.loads(path.read_text())
    key = m["assetId"]
    budget = LIMIT[key]
    detail = ""
    if key in (CHOIR, WELL) and "files" not in m:
        # These two generators emit assembled scenes at fixed paths without a kit index.
        files = {"blend": f"exports/{key}.blend", "roomGlb": f"exports/{key}.glb",
                 "roofGlb": f"exports/{key}_roof.glb"}
    else:
        files = m["exports"] if key in (WARDEN, SENTINEL) else m["files"]
    with export(root, files["blend"], ".blend").open("rb") as blend:
        require(blend.read(8).startswith((b"BLENDER", b"\x28\xb5\x2f\xfd")), "blend header")
    if key in (NAVE, SPAN, CHOIR, WELL):
        require(m["status"] == "PROPOSED_GENERATED_ROOM", "generated room required")
        collision(m)
        check_slots(m)
        counts = {}
        for field in ("roomGlb", "roofGlb"):
            pieces, origins = glb(export(root, files[field], ".glb"))
            expected = {r["instanceName"]:r for r in m["placements"]
                        if (r["collection"] == "RoofVisual") == (field == "roofGlb")}
            require(pieces.keys() == expected.keys(), field+" separation")
            for name, row in expected.items():
                match(xyz(row["locationBlender"]), row["locationRoblox"], name+" axes")
                match(origins[name], row["locationRoblox"], name+" placement")
            counts.update(pieces)
        require(len(counts) == len(m["placements"]) == m["placedInstanceCount"]
                and sum(counts.values()) == m["measuredTotalTriangles"], "room totals")
        modules = {r["moduleId"] for r in m["modules"]}
        require(len(modules) == len(m["modules"]) == m["uniqueModularMeshCount"], "module count")
        require(all(r["moduleId"] in modules for r in m["placements"]), "unknown module")
        if key in (NAVE, SPAN) or "kit" in files:
            kit = {}
            for module in m["modules"]:
                mid = module["moduleId"]
                require(mid not in kit, "duplicate module")
                piece, _ = glb(export(root, files["kit"][mid], ".glb"))
                kit[mid] = sum(piece.values())
            require(kit.keys() == files["kit"].keys(), "kit membership")
            for row in m["placements"]:
                require(counts[row["instanceName"]] == kit[row["moduleId"]], "placed mesh vs kit")
            detail = f", {sum(kit.values())} triangles for one of each kit module"
        else:
            detail = ", assembled scenes only"
    else:
        counts, origins = glb(export(root, files["glb"], ".glb"))
        actor(m, counts, origins)
        chest, _ = glb(export(root, files["chestGlb"], ".glb"))
        require(chest == {"Chest": counts["Chest"]}, "isolated chest")
        for texture in m.get("surfaceAppearance", m.get("textures", {})).values():
            with export(root, texture, ".png").open("rb") as png:
                require(png.read(8) == b"\x89PNG\r\n\x1a\n", "PNG header")
    total = sum(counts.values())
    require(total <= budget, "triangle budget")
    if key == SPAN:
        bridge_jump(m["collisionProxies"])
    return f"{key} {len(counts)} mesh instances, {total}/{budget} placed triangles{detail}"


def inspect(path):
    try:
        return True, validate(path)
    except (ValueError, TypeError, KeyError, AttributeError, OSError, OverflowError, struct.error) as e:
        return False, f"Hold and retain greybox ({path.parent.name}): {e}"


if __name__ == "__main__":
    if not sys.argv[1:]:
        sys.exit("Pass generated manifest paths")
    results = [inspect(Path(p)) for p in sys.argv[1:]]
    for ok, result in results:
        print("PASS" if ok else "FAIL", result)
    sys.exit(int(not all(ok for ok, _ in results)))
