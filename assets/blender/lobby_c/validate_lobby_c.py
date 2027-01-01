#!/usr/bin/env python3
"""Offline ART-12 lobby C contract check. Not a Blender or Studio playtest."""

from __future__ import annotations

import json
import math
import struct
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from glb_io import accessor_bytes, mesh_triangles, read_glb  # noqa: E402

ROOT = HERE.parents[2]
REQUIRED = [
    "terrace_floor",
    "terrace_parapet",
    "tower_gatehouse",
    "limitless_observatory",
    "tower_bay_1",
    "tower_bay_2",
    "tower_bay_3",
    "tower_bay_4",
    "limitless_bay_1",
    "limitless_bay_2",
    "limitless_bay_3",
    "limitless_bay_4",
    "info_lectern",
    "info_stele",
    "shop_stall",
    "dummy_ring",
    "training_dummy",
    "knight_statue_a",
    "knight_statue_b",
    "knight_statue_c",
    "bell_arch",
    "vista_tower",
    "campaign_portal",
    "limitless_portal",
    "campaign_label",
    "limitless_label",
]
PORTAL_ASSETS = {"campaign_portal", "limitless_portal", "campaign_label", "limitless_label"}
ANCHORS = {
    "spawn": (0.0, 0.0, 36.0),
    "tower.gate": (-40.0, 0.0, -28.0),
    "limitless.gate": (40.0, 0.0, -28.0),
    "tower.party1": (-52.0, 0.0, -8.0),
    "tower.party2": (-44.0, 0.0, -12.0),
    "tower.party3": (-36.0, 0.0, -12.0),
    "tower.party4": (-28.0, 0.0, -8.0),
    "limitless.party1": (28.0, 0.0, -8.0),
    "limitless.party2": (36.0, 0.0, -12.0),
    "limitless.party3": (44.0, 0.0, -12.0),
    "limitless.party4": (52.0, 0.0, -8.0),
    "portal_info_tower": (-24.0, 0.0, -4.0),
    "portal_info_limitless": (24.0, 0.0, -4.0),
    "shop": (-52.0, 0.0, 24.0),
    "training_dummies": (48.0, 0.0, 24.0),
    "leaderboard_plaza": (-12.0, 0.0, 8.0),
    "keeper_overlook": (12.0, 0.0, 8.0),
}


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    raise SystemExit(1)


def png_size(path: Path) -> tuple[int, int]:
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        fail(f"{path.name} is not a PNG")
    w, h = struct.unpack(">II", data[16:24])
    return w, h


def positions(gltf: dict, prim: dict) -> list[tuple[float, float, float]]:
    raw = accessor_bytes(gltf, prim["attributes"]["POSITION"])
    out = []
    for i in range(0, len(raw), 12):
        out.append(struct.unpack_from("<fff", raw, i))
    return out


def uvs(gltf: dict, prim: dict) -> list[tuple[float, float]]:
    raw = accessor_bytes(gltf, prim["attributes"]["TEXCOORD_0"])
    out = []
    for i in range(0, len(raw), 8):
        out.append(struct.unpack_from("<ff", raw, i))
    return out


def check_label_uvs(asset: str, gltf: dict) -> None:
    """Lobby-facing +Z face: text reads left to right, glyph top at the top of the sign.

    The viewer stands on +Z and looks toward -Z, so screen-left is -X. Glyph tops are
    drawn at the top of the PNG. This export samples that top at V=0, so the top edge
    of the sign must use V=0 and the bottom edge V=1. U runs 0 at -X to 1 at +X.
    """
    checked = 0
    for mesh, mat in zip(gltf["meshes"], gltf["materials"]):
        if not str(mat.get("name", "")).startswith("Label"):
            continue
        prim = mesh["primitives"][0]
        if "TEXCOORD_0" not in prim["attributes"]:
            fail(f"{asset}: label face has no UVs")
        pts = positions(gltf, prim)
        tex = uvs(gltf, prim)
        z_front = max(p[2] for p in pts)
        face = [
            (p, uv)
            for p, uv in zip(pts, tex)
            if abs(p[2] - z_front) < 0.02 and -0.01 <= uv[0] <= 1.01 and -0.01 <= uv[1] <= 1.01
        ]
        if len(face) < 4:
            fail(f"{asset}: lobby-facing label face is missing 0-1 UVs")
        min_x = min(p[0] for p, _uv in face)
        max_x = max(p[0] for p, _uv in face)
        min_y = min(p[1] for p, _uv in face)
        max_y = max(p[1] for p, _uv in face)
        for p, (u, v) in face:
            if abs(p[0] - min_x) < 0.02 and u > 0.05:
                fail(f"{asset}: left edge U={u:.3f}, expected 0 so the word reads left to right")
            if abs(p[0] - max_x) < 0.02 and u < 0.95:
                fail(f"{asset}: right edge U={u:.3f}, expected 1 so the word reads left to right")
            if abs(p[1] - max_y) < 0.02 and v > 0.05:
                fail(f"{asset}: glyph top V={v:.3f}, expected 0 at the top of the lobby-facing sign")
            if abs(p[1] - min_y) < 0.02 and v < 0.95:
                fail(f"{asset}: glyph bottom V={v:.3f}, expected 1 at the bottom of the lobby-facing sign")
        # Front-face normal must point toward the lobby (+Z).
        raw = indices(gltf, prim)
        facing = 0
        for i in range(0, len(raw), 3):
            a, b, c = pts[raw[i]], pts[raw[i + 1]], pts[raw[i + 2]]
            if min(a[2], b[2], c[2]) < z_front - 0.02:
                continue
            ax, ay, az = b[0] - a[0], b[1] - a[1], b[2] - a[2]
            bx, by, bz = c[0] - a[0], c[1] - a[1], c[2] - a[2]
            nz = ax * by - ay * bx
            if nz > 0.0:
                facing += 1
            elif nz < 0.0:
                fail(f"{asset}: lobby label face normal points away from the lobby")
        if facing < 1:
            fail(f"{asset}: no lobby-facing label triangles")
        checked += 1
    if checked != 1:
        fail(f"{asset}: expected one label face material, found {checked}")


def indices(gltf: dict, prim: dict) -> list[int]:
    acc = gltf["accessors"][prim["indices"]]
    raw = accessor_bytes(gltf, prim["indices"])
    fmt = "<H" if acc["componentType"] == 5123 else "<I"
    step = 2 if acc["componentType"] == 5123 else 4
    return [struct.unpack_from(fmt, raw, i)[0] for i in range(0, len(raw), step)]


def node_identity(node: dict) -> bool:
    if "matrix" in node:
        return False
    if node.get("translation") not in (None, [0, 0, 0]):
        return False
    if node.get("rotation") not in (None, [0, 0, 0, 1]):
        return False
    if node.get("scale") not in (None, [1, 1, 1]):
        return False
    return True


def bounds(gltf: dict) -> tuple[list[float], list[float]]:
    mins = [1e9, 1e9, 1e9]
    maxs = [-1e9, -1e9, -1e9]
    for mesh in gltf["meshes"]:
        for prim in mesh["primitives"]:
            for x, y, z in positions(gltf, prim):
                mins[0], mins[1], mins[2] = min(mins[0], x), min(mins[1], y), min(mins[2], z)
                maxs[0], maxs[1], maxs[2] = max(maxs[0], x), max(maxs[1], y), max(maxs[2], z)
    return mins, maxs


def _signed_volume(pts: list[tuple[float, float, float]], tris: list[tuple[int, int, int]]) -> float:
    vol = 0.0
    for i, j, k in tris:
        ax, ay, az = pts[i]
        bx, by, bz = pts[j]
        cx, cy, cz = pts[k]
        vol += ax * (by * cz - bz * cy) + ay * (bz * cx - bx * cz) + az * (bx * cy - by * cx)
    return vol / 6.0


def closed_part_volumes(gltf: dict) -> tuple[int, int, list[str]]:
    """Return closed-part count, inward count, and failure notes.

    A closed part is a connected triangle island whose every edge is shared twice.
    Positive signed volume means the faces point out.
    """
    closed = 0
    inward = 0
    notes: list[str] = []
    for mesh in gltf["meshes"]:
        for prim in mesh["primitives"]:
            pts = positions(gltf, prim)
            raw = indices(gltf, prim)
            tris = [(raw[i], raw[i + 1], raw[i + 2]) for i in range(0, len(raw), 3)]
            parent = list(range(len(tris)))

            def find(a: int) -> int:
                while parent[a] != a:
                    parent[a] = parent[parent[a]]
                    a = parent[a]
                return a

            def union(a: int, b: int) -> None:
                ra, rb = find(a), find(b)
                if ra != rb:
                    parent[rb] = ra

            edge_tris: dict[tuple[tuple[float, float, float], tuple[float, float, float]], list[int]] = {}
            for ti, (i, j, k) in enumerate(tris):
                corners = []
                for idx in (i, j, k):
                    x, y, z = pts[idx]
                    corners.append((round(x, 4), round(y, 4), round(z, 4)))
                for a, b in ((0, 1), (1, 2), (2, 0)):
                    key = tuple(sorted((corners[a], corners[b])))
                    edge_tris.setdefault(key, []).append(ti)
            for owners in edge_tris.values():
                for other in owners[1:]:
                    union(owners[0], other)
            groups: dict[int, list[int]] = {}
            for ti in range(len(tris)):
                groups.setdefault(find(ti), []).append(ti)
            for members in groups.values():
                edge_count: dict[tuple, int] = {}
                for ti in members:
                    i, j, k = tris[ti]
                    corners = []
                    for idx in (i, j, k):
                        x, y, z = pts[idx]
                        corners.append((round(x, 4), round(y, 4), round(z, 4)))
                    for a, b in ((0, 1), (1, 2), (2, 0)):
                        key = tuple(sorted((corners[a], corners[b])))
                        edge_count[key] = edge_count.get(key, 0) + 1
                if not edge_count or any(count != 2 for count in edge_count.values()):
                    continue
                closed += 1
                vol = _signed_volume(pts, [tris[ti] for ti in members])
                if vol <= 1e-5:
                    inward += 1
                    notes.append(f"{mesh.get('name')} closed part volume {vol:.4f}")
    return closed, inward, notes


def coplanar_mixed_materials(gltf: dict) -> str | None:
    """Fail when two materials share a plane and overlap on that plane."""
    faces: list[tuple[str, tuple[float, float, float], float, tuple[float, float, float, float], int]] = []
    mats = gltf.get("materials", [])
    for mesh in gltf["meshes"]:
        for prim in mesh["primitives"]:
            mat = mats[prim["material"]].get("name", "")
            pts = positions(gltf, prim)
            raw = indices(gltf, prim)
            for i in range(0, len(raw), 3):
                a, b, c = pts[raw[i]], pts[raw[i + 1]], pts[raw[i + 2]]
                ax, ay, az = b[0] - a[0], b[1] - a[1], b[2] - a[2]
                bx, by, bz = c[0] - a[0], c[1] - a[1], c[2] - a[2]
                nx, ny, nz = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
                ln = math.sqrt(nx * nx + ny * ny + nz * nz) or 1.0
                n = (nx / ln, ny / ln, nz / ln)
                d = n[0] * a[0] + n[1] * a[1] + n[2] * a[2]
                # Axis of the plane for a 2D overlap test.
                if abs(n[1]) >= abs(n[0]) and abs(n[1]) >= abs(n[2]):
                    box = (min(a[0], b[0], c[0]), max(a[0], b[0], c[0]), min(a[2], b[2], c[2]), max(a[2], b[2], c[2]))
                    axis = 1
                elif abs(n[0]) >= abs(n[2]):
                    box = (min(a[1], b[1], c[1]), max(a[1], b[1], c[1]), min(a[2], b[2], c[2]), max(a[2], b[2], c[2]))
                    axis = 0
                else:
                    box = (min(a[0], b[0], c[0]), max(a[0], b[0], c[0]), min(a[1], b[1], c[1]), max(a[1], b[1], c[1]))
                    axis = 2
                faces.append((mat, (round(n[0], 2), round(n[1], 2), round(n[2], 2)), round(d, 2), box, axis))
    for i, (mat_a, n_a, d_a, box_a, axis_a) in enumerate(faces):
        for mat_b, n_b, d_b, box_b, axis_b in faces[i + 1 :]:
            if mat_a == mat_b or axis_a != axis_b:
                continue
            same = n_a == n_b and abs(d_a - d_b) < 0.03
            flip = n_a == (-n_b[0], -n_b[1], -n_b[2]) and abs(d_a + d_b) < 0.03
            if not (same or flip):
                continue
            overlap_u = min(box_a[1], box_b[1]) - max(box_a[0], box_b[0])
            overlap_v = min(box_a[3], box_b[3]) - max(box_a[2], box_b[2])
            if overlap_u > 0.04 and overlap_v > 0.04:
                return f"{mat_a} overlaps {mat_b}"
    return None


def glow_clusters(gltf: dict) -> int:
    pts: list[tuple[float, float, float]] = []
    mats = gltf.get("materials", [])
    for mesh in gltf["meshes"]:
        for prim in mesh["primitives"]:
            mat = mats[prim["material"]]
            name = mat.get("name", "")
            if not name.startswith("Glow"):
                continue
            pts.extend(positions(gltf, prim))
    if not pts:
        return 0
    used = [False] * len(pts)
    clusters = 0
    for i, p in enumerate(pts):
        if used[i]:
            continue
        clusters += 1
        stack = [i]
        used[i] = True
        while stack:
            j = stack.pop()
            q = pts[j]
            for k, r in enumerate(pts):
                if used[k]:
                    continue
                if (q[0] - r[0]) ** 2 + (q[1] - r[1]) ** 2 + (q[2] - r[2]) ** 2 <= 1.05 ** 2:
                    used[k] = True
                    stack.append(k)
    return clusters


def check_dir(folder: Path, finished: bool) -> tuple[int, dict]:
    total = 0
    orientation: dict[str, dict[str, int]] = {}
    for asset in REQUIRED:
        path = folder / f"{asset}.glb"
        if not path.exists():
            fail(f"missing {path}")
        gltf = read_glb(path)
        if len(gltf["meshes"]) != len(gltf["materials"]):
            fail(f"{asset}: mesh count {len(gltf['meshes'])} != material count {len(gltf['materials'])}")
        for node in gltf["nodes"]:
            if not node_identity(node):
                fail(f"{asset}: node {node.get('name')} has rotation, scale, or translation")
        for mesh, mat in zip(gltf["meshes"], gltf["materials"]):
            if len(mesh["primitives"]) != 1:
                fail(f"{asset}: mesh {mesh.get('name')} is not a single primitive")
        for mat in gltf["materials"]:
            name = mat.get("name", "")
            pbr = mat.get("pbrMetallicRoughness", {})
            if name.startswith("Glow"):
                color = pbr.get("baseColorFactor", [0, 0, 0, 1])
                if any(abs(c - 1.0) > 1e-4 for c in color[:3]):
                    fail(f"{asset}: glow material {name} is not pure white")
                if "baseColorTexture" in pbr:
                    fail(f"{asset}: glow material {name} is textured")
                if "emissiveFactor" not in mat:
                    fail(f"{asset}: glow material {name} has no material color")
        mins, maxs = bounds(gltf)
        if asset == "terrace_floor":
            if abs(maxs[1] - 0.0) > 0.02:
                fail(f"terrace_floor top is {maxs[1]}, expected Y=0")
            if abs((maxs[0] - mins[0]) - 144.0) > 0.05 or abs((maxs[2] - mins[2]) - 100.0) > 0.05:
                fail("terrace_floor is not 144 x 100")
            top_up = 0
            bottom_down = 0
            for mesh in gltf["meshes"]:
                for prim in mesh["primitives"]:
                    pts = positions(gltf, prim)
                    raw = indices(gltf, prim)
                    for i in range(0, len(raw), 3):
                        a, b, c = pts[raw[i]], pts[raw[i + 1]], pts[raw[i + 2]]
                        ax, ay, az = b[0] - a[0], b[1] - a[1], b[2] - a[2]
                        bx, by, bz = c[0] - a[0], c[1] - a[1], c[2] - a[2]
                        ny = az * bx - ax * bz
                        if all(abs(p[1] - 0.0) < 0.02 for p in (a, b, c)):
                            if ny <= 0.0:
                                fail("terrace_floor top does not face up")
                            top_up += 1
                        if all(abs(p[1] + 2.0) < 0.02 for p in (a, b, c)):
                            if ny >= 0.0:
                                fail("terrace_floor underside does not face down")
                            bottom_down += 1
            if top_up < 2 or bottom_down < 2:
                fail("terrace_floor is missing top or underside faces")
        elif asset != "vista_tower" and asset not in PORTAL_ASSETS:
            if mins[1] > 0.02:
                fail(f"{asset}: floats, min Y={mins[1]}")
            sink_limit = -8.0 if asset == "terrace_parapet" else -0.55
            if mins[1] < sink_limit:
                fail(f"{asset}: sinks too far, min Y={mins[1]}")
        if asset in ("campaign_portal", "limitless_portal"):
            if (maxs[2] - mins[2]) < 1.2:
                fail(f"{asset}: portal depth {maxs[2] - mins[2]:.2f} < 1.2")
            if maxs[0] - mins[0] > 9.6 or maxs[1] > 13.6:
                fail(f"{asset}: portal exceeds the 10 x 14 opening")
            if mins[1] < 0.15:
                fail(f"{asset}: portal sinks into the floor")
            mixed = coplanar_mixed_materials(gltf)
            if mixed:
                fail(f"{asset}: coplanar mixed-material faces: {mixed}")
        if asset in ("campaign_label", "limitless_label"):
            if mins[1] < 14.2:
                fail(f"{asset}: overhead label drops to Y={mins[1]}, expected above 14.2")
            mixed = coplanar_mixed_materials(gltf)
            if mixed:
                fail(f"{asset}: coplanar mixed-material faces: {mixed}")
            if finished:
                check_label_uvs(asset, gltf)
        if asset.startswith("tower_bay_") or asset.startswith("limitless_bay_"):
            # Pad is the lowest disc; count glow clusters for 1/2/3/4.
            count = int(asset.rsplit("_", 1)[1])
            clusters = glow_clusters(gltf)
            if clusters != count:
                fail(f"{asset}: expected {count} glow markers, found {clusters}")
            if maxs[1] > 6.0:
                pass
            # Pad height: vertices near Y=0.12
            pad_top = 0.0
            for mesh in gltf["meshes"]:
                for prim in mesh["primitives"]:
                    mat = gltf["materials"][prim["material"]]["name"]
                    if mat.startswith("Glow"):
                        continue
                    for x, y, z in positions(gltf, prim):
                        if (x * x + z * z) <= 3.6 ** 2 and y > pad_top and y < 0.3:
                            pad_top = y
            if pad_top > 0.15 + 1e-4:
                fail(f"{asset}: pad height {pad_top} > 0.15")
        if asset == "dummy_ring":
            ring_top = 0.0
            for mesh in gltf["meshes"]:
                for prim in mesh["primitives"]:
                    for x, y, z in positions(gltf, prim):
                        if (x * x + z * z) <= 8.1 ** 2 and y < 0.3:
                            ring_top = max(ring_top, y)
            if ring_top > 0.15 + 1e-4:
                fail(f"dummy_ring floor height {ring_top} > 0.15")
        if asset in ("tower_gatehouse", "limitless_observatory"):
            # Opening: no solid wall verts inside |x|<4.9 and 0.2<y<12 and z>4
            blocked = False
            for mesh in gltf["meshes"]:
                for prim in mesh["primitives"]:
                    mat = gltf["materials"][prim["material"]]["name"]
                    if mat.startswith("Glow"):
                        continue
                    for x, y, z in positions(gltf, prim):
                        if abs(x) < 4.9 and 0.3 < y < 11.8 and z > 4.2:
                            blocked = True
            if blocked:
                fail(f"{asset}: doorway is blocked below 10 x 12")
        closed, inward, notes = closed_part_volumes(gltf)
        if inward:
            fail(f"{asset}: {inward} closed parts face inward: {notes[0]}")
        orientation[asset] = {"closed_parts": closed, "inward_parts": inward}
        total += mesh_triangles(gltf)
        if finished:
            for mat in gltf["materials"]:
                tex = mat.get("pbrMetallicRoughness", {}).get("baseColorTexture")
                if tex is None:
                    continue
                img = gltf["images"][gltf["textures"][tex["index"]]["source"]]
                # Embedded image: decode IHDR from buffer view
                view = gltf["bufferViews"][img["bufferView"]]
                blob = gltf["_blob"][view.get("byteOffset", 0) : view.get("byteOffset", 0) + view["byteLength"]]
                w, h = struct.unpack(">II", blob[16:24])
                if w != h or w not in (256, 512):
                    fail(f"{asset}: texture {img.get('name')} is {w}x{h}")
        if asset == "limitless_observatory":
            for mesh in gltf["meshes"]:
                for prim in mesh["primitives"]:
                    for x, y, z in positions(gltf, prim):
                        if (x * x + z * z) < 2.2 ** 2 and y > 1.0:
                            fail("limitless_observatory middle is not free")
        if asset == "terrace_parapet":
            # The walkable wall stays low. Cliff silhouettes and mist may rise past it.
            if maxs[1] > 14.0:
                fail(f"terrace_parapet cliff silhouette is {maxs[1]} high, expected at most 14")
            for mesh in gltf["meshes"]:
                for prim in mesh["primitives"]:
                    for x, y, z in positions(gltf, prim):
                        if abs(x) < 70.0 and abs(z) < 49.0 and y > 6.0:
                            fail(f"visual parapet rose to {y} inside the terrace, expected about 3.5 plus low merlons")
    if total > 60000:
        fail(f"triangle total {total} exceeds 60000")
    return total, orientation


def png_average(path: Path) -> tuple[float, float, float]:
    data = path.read_bytes()
    pos = 8
    width = height = 0
    idat = b""
    while pos < len(data):
        n = struct.unpack(">I", data[pos : pos + 4])[0]
        tag = data[pos + 4 : pos + 8]
        chunk = data[pos + 8 : pos + 8 + n]
        if tag == b"IHDR":
            width, height = struct.unpack(">II", chunk[:8])
        elif tag == b"IDAT":
            idat += chunk
        elif tag == b"IEND":
            break
        pos += 12 + n
    import zlib

    raw = zlib.decompress(idat)
    stride = 1 + width * 3
    rs = gs = bs = 0
    count = width * height
    for y in range(height):
        row = raw[y * stride + 1 : (y + 1) * stride]
        rs += sum(row[0::3])
        gs += sum(row[1::3])
        bs += sum(row[2::3])
    return rs / count, gs / count, bs / count


def check_collisions() -> None:
    data = json.loads((HERE / "lobby_collisions.json").read_text(encoding="utf-8"))
    boxes = data["boxes"]
    names = {b["name"] for b in boxes}
    if any("vista" in n for n in names):
        fail("vista_tower must have no collision")
    if any("portal" in n or "label" in n for n in names):
        fail("portals and overhead labels must have no collision")
    for box in boxes:
        for key in ("center", "size", "turn"):
            if key not in box:
                fail(f"collision {box.get('name')} missing {key}")
        if len(box["center"]) != 3 or len(box["size"]) != 3:
            fail(f"collision {box['name']} center/size must be 3 numbers")
    # Closed outer wall
    for needed in ("parapet_north", "parapet_south", "parapet_west", "parapet_east", "terrace_floor"):
        if needed not in names:
            fail(f"missing collision {needed}")
    # Doorway from gate boxes
    by = {b["name"]: b for b in boxes}
    for prefix in ("tower_gate", "limitless_gate"):
        left, right, lintel = by[f"{prefix}_left"], by[f"{prefix}_right"], by[f"{prefix}_lintel"]
        gap = (right["center"][0] - right["size"][0] * 0.5) - (left["center"][0] + left["size"][0] * 0.5)
        if gap < 10.0 - 1e-4:
            fail(f"{prefix} opening {gap} < 10")
        lintel_bottom = lintel["center"][1] - lintel["size"][1] * 0.5
        if lintel_bottom < 12.0 - 1e-4:
            fail(f"{prefix} lintel bottom {lintel_bottom} < 12")


def check_layout() -> None:
    layout = json.loads((HERE / "lobby_layout.json").read_text(encoding="utf-8"))
    if layout.get("north") != "-Z" or layout.get("width") != 144 or layout.get("depth") != 100:
        fail("layout frame is not concept C")
    for name, xyz in ANCHORS.items():
        got = layout["anchors"][name]
        if any(abs(got[i] - xyz[i]) > 1e-6 for i in range(3)):
            fail(f"anchor {name} moved: {got} != {list(xyz)}")
        if abs(xyz[0]) % 4 > 1e-6 or abs(xyz[2]) % 4 > 1e-6:
            fail(f"anchor {name} is off the 4-stud grid")
    if layout["placements"]["tower_gatehouse"] != [-40.0, 0.0, -28.0]:
        fail("tower_gatehouse placement drifted")
    if layout["placements"]["shop_stall"] != [-52.0, 0.0, 24.0]:
        fail("shop_stall placement drifted")
    if layout["placements"].get("campaign_portal") != [-40.0, 0.0, -28.0]:
        fail("campaign_portal placement drifted")
    if layout["placements"].get("limitless_portal") != [40.0, 0.0, -28.0]:
        fail("limitless_portal placement drifted")
    if layout["placements"].get("campaign_label") != [-40.0, 0.0, -28.0]:
        fail("campaign_label placement drifted")
    if layout["placements"].get("limitless_label") != [40.0, 0.0, -28.0]:
        fail("limitless_label placement drifted")


def main() -> None:
    check_layout()
    check_collisions()
    block_tris, block_orient = check_dir(HERE / "blockout", finished=False)
    finished_dir = HERE / "exports"
    finished_tris = None
    finished_orient = None
    if finished_dir.exists() and (finished_dir / "terrace_floor.glb").exists():
        finished_tris, finished_orient = check_dir(finished_dir, finished=True)
        tex_dir = HERE / "textures"
        for png in sorted(tex_dir.glob("*.png")):
            w, h = png_size(png)
            if w != h or w not in (256, 512):
                fail(f"{png.name} is {w}x{h}")
        for name in ("lobby_c_wall.png", "lobby_c_floor.png", "lobby_c_obsidian.png"):
            avg = png_average(tex_dir / name)
            if any(v < 70.0 or v > 90.0 for v in avg):
                fail(f"{name} average {tuple(round(v, 1) for v in avg)} is outside 70-90")
    import hashlib

    digest = hashlib.sha256((HERE / "lobby_collisions.json").read_bytes()).hexdigest()
    if digest != "31cd070d1cd77b288d81d9d256e739ff6e016f5d69d2e0faa372efa0bcfae871":
        fail("lobby_collisions.json changed")
    fx_path = HERE / "portal_fx.json"
    if not fx_path.exists():
        fail("missing portal_fx.json")
    fx = json.loads(fx_path.read_text(encoding="utf-8"))
    high = fx["presets"]["High"]["particlesPerPortal"]
    low = fx["presets"]["Low"]["particlesPerPortal"]
    if high > 12 or low > 4:
        fail(f"particle counts too high: High {high}, Low {low}")
    if fx["presets"]["Low"]["emittersPerPortal"] > 1:
        fail("Low preset must use at most one emitter per portal")
    print(
        json.dumps(
            {
                "result": "PASS",
                "blockout_triangles": block_tris,
                "finished_triangles": finished_tris,
                "face_orientation": {
                    "blockout_closed_parts": sum(v["closed_parts"] for v in block_orient.values()),
                    "blockout_inward_parts": sum(v["inward_parts"] for v in block_orient.values()),
                    "finished_closed_parts": None
                    if finished_orient is None
                    else sum(v["closed_parts"] for v in finished_orient.values()),
                    "finished_inward_parts": None
                    if finished_orient is None
                    else sum(v["inward_parts"] for v in finished_orient.values()),
                    "finished_by_asset": finished_orient,
                },
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
