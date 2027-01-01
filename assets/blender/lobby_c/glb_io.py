"""Minimal GLB writer and reader for ASCEND lobby C assets.

Y-up, 1 unit = 1 stud. Nodes are identity (no translation, rotation, or scale).
Each material is a separate mesh and node.
"""

from __future__ import annotations

import json
import math
import struct
from pathlib import Path
from typing import Any


def _pad4(data: bytes, pad: bytes = b"\x00") -> bytes:
    extra = (4 - (len(data) % 4)) % 4
    return data + pad * extra


def _align4(n: int) -> int:
    return (n + 3) & ~3


class Mesh:
    def __init__(self, name: str, material: str) -> None:
        self.name = name
        self.material = material
        self.positions: list[tuple[float, float, float]] = []
        self.normals: list[tuple[float, float, float]] = []
        self.uvs: list[tuple[float, float]] = []
        self.indices: list[int] = []

    def add_tri(
        self,
        a: tuple[float, float, float],
        b: tuple[float, float, float],
        c: tuple[float, float, float],
        uvs: tuple[tuple[float, float], tuple[float, float], tuple[float, float]] | None = None,
    ) -> None:
        ax, ay, az = b[0] - a[0], b[1] - a[1], b[2] - a[2]
        bx, by, bz = c[0] - a[0], c[1] - a[1], c[2] - a[2]
        nx, ny, nz = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
        ln = math.sqrt(nx * nx + ny * ny + nz * nz) or 1.0
        n = (nx / ln, ny / ln, nz / ln)
        base = len(self.positions)
        self.positions.extend((a, b, c))
        self.normals.extend((n, n, n))
        if uvs is None:
            self.uvs.extend(((0.0, 0.0), (1.0, 0.0), (0.0, 1.0)))
        else:
            self.uvs.extend(uvs)
        self.indices.extend((base, base + 1, base + 2))

    def add_quad(
        self,
        a: tuple[float, float, float],
        b: tuple[float, float, float],
        c: tuple[float, float, float],
        d: tuple[float, float, float],
        uv_scale: float = 0.18,
    ) -> None:
        pts = (a, b, c, d)
        nx = abs((b[1] - a[1]) * (c[2] - a[2]) - (b[2] - a[2]) * (c[1] - a[1]))
        ny = abs((b[2] - a[2]) * (c[0] - a[0]) - (b[0] - a[0]) * (c[2] - a[2]))
        nz = abs((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]))
        uvs = []
        for p in pts:
            if ny >= nx and ny >= nz:
                uvs.append((p[0] * uv_scale, p[2] * uv_scale))
            elif nx >= nz:
                uvs.append((p[2] * uv_scale, p[1] * uv_scale))
            else:
                uvs.append((p[0] * uv_scale, p[1] * uv_scale))
        self.add_tri(a, b, c, (uvs[0], uvs[1], uvs[2]))
        self.add_tri(a, c, d, (uvs[0], uvs[2], uvs[3]))

    @property
    def triangles(self) -> int:
        return len(self.indices) // 3


def add_box(
    mesh: Mesh,
    cx: float,
    cy: float,
    cz: float,
    sx: float,
    sy: float,
    sz: float,
) -> None:
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    x0, x1 = cx - hx, cx + hx
    y0, y1 = cy - hy, cy + hy
    z0, z1 = cz - hz, cz + hz
    # Outward winding. add_tri takes the normal from point order.
    mesh.add_quad((x0, y1, z1), (x1, y1, z1), (x1, y1, z0), (x0, y1, z0))
    mesh.add_quad((x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1))
    mesh.add_quad((x1, y0, z1), (x1, y1, z1), (x0, y1, z1), (x0, y0, z1))
    mesh.add_quad((x0, y0, z0), (x0, y1, z0), (x1, y1, z0), (x1, y0, z0))
    mesh.add_quad((x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1))
    mesh.add_quad((x0, y0, z1), (x0, y1, z1), (x0, y1, z0), (x0, y0, z0))


def add_cylinder(
    mesh: Mesh,
    cx: float,
    cy: float,
    cz: float,
    radius: float,
    height: float,
    segs: int = 12,
    y0: float | None = None,
) -> None:
    bottom = cy - height * 0.5 if y0 is None else y0
    top = bottom + height
    ring_b = []
    ring_t = []
    for i in range(segs):
        ang = (i / segs) * math.tau
        x = cx + math.cos(ang) * radius
        z = cz + math.sin(ang) * radius
        ring_b.append((x, bottom, z))
        ring_t.append((x, top, z))
    cb = (cx, bottom, cz)
    ct = (cx, top, cz)
    for i in range(segs):
        j = (i + 1) % segs
        mesh.add_quad(ring_b[i], ring_t[i], ring_t[j], ring_b[j])
        mesh.add_tri(cb, ring_b[i], ring_b[j])
        mesh.add_tri(ct, ring_t[j], ring_t[i])


def add_oriented_box(
    mesh: Mesh,
    cx: float,
    cy: float,
    cz: float,
    sx: float,
    sy: float,
    sz: float,
    yaw: float,
) -> None:
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    c, s = math.cos(yaw), math.sin(yaw)

    def rot(x: float, z: float) -> tuple[float, float]:
        return cx + x * c - z * s, cz + x * s + z * c

    corners = []
    for y in (cy - hy, cy + hy):
        for x, z in ((-hx, -hz), (hx, -hz), (hx, hz), (-hx, hz)):
            rx, rz = rot(x, z)
            corners.append((rx, y, rz))
    b = corners[0:4]
    t = corners[4:8]
    mesh.add_quad(t[3], t[2], t[1], t[0])
    mesh.add_quad(b[0], b[1], b[2], b[3])
    mesh.add_quad(b[2], t[2], t[3], b[3])
    mesh.add_quad(b[0], t[0], t[1], b[1])
    mesh.add_quad(b[1], t[1], t[2], b[2])
    mesh.add_quad(b[3], t[3], t[0], b[0])


def add_rotated_box(
    mesh: Mesh,
    cx: float,
    cy: float,
    cz: float,
    sx: float,
    sy: float,
    sz: float,
    yaw: float,
    pitch: float = 0.0,
) -> None:
    """Closed box with yaw around Y and pitch around local X. Outward winding."""
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    cyaw, syaw = math.cos(yaw), math.sin(yaw)
    cp, sp = math.cos(pitch), math.sin(pitch)

    def rot(x: float, y: float, z: float) -> tuple[float, float, float]:
        y2 = y * cp - z * sp
        z2 = y * sp + z * cp
        return cx + x * cyaw - z2 * syaw, cy + y2, cz + x * syaw + z2 * cyaw

    corners = []
    for y in (-hy, hy):
        for x, z in ((-hx, -hz), (hx, -hz), (hx, hz), (-hx, hz)):
            corners.append(rot(x, y, z))
    b = corners[0:4]
    t = corners[4:8]
    mesh.add_quad(t[3], t[2], t[1], t[0])
    mesh.add_quad(b[0], b[1], b[2], b[3])
    mesh.add_quad(b[2], t[2], t[3], b[3])
    mesh.add_quad(b[0], t[0], t[1], b[1])
    mesh.add_quad(b[1], t[1], t[2], b[2])
    mesh.add_quad(b[3], t[3], t[0], b[0])


def add_ring_slice(
    mesh: Mesh,
    cx: float,
    cz: float,
    r_inner: float,
    r_outer: float,
    y0: float,
    y1: float,
    a0: float,
    a1: float,
    steps: int = 3,
    caps: bool = True,
) -> None:
    def pt(radius: float, ang: float, y: float) -> tuple[float, float, float]:
        return (cx + math.cos(ang) * radius, y, cz + math.sin(ang) * radius)

    for i in range(steps):
        t0 = a0 + (a1 - a0) * i / steps
        t1 = a0 + (a1 - a0) * (i + 1) / steps
        mesh.add_quad(pt(r_outer, t0, y1), pt(r_outer, t1, y1), pt(r_outer, t1, y0), pt(r_outer, t0, y0))
        mesh.add_quad(pt(r_inner, t1, y1), pt(r_inner, t0, y1), pt(r_inner, t0, y0), pt(r_inner, t1, y0))
        mesh.add_quad(pt(r_inner, t1, y1), pt(r_outer, t1, y1), pt(r_outer, t0, y1), pt(r_inner, t0, y1))
        mesh.add_quad(pt(r_inner, t0, y0), pt(r_outer, t0, y0), pt(r_outer, t1, y0), pt(r_inner, t1, y0))
    if caps:
        mesh.add_quad(pt(r_inner, a0, y1), pt(r_outer, a0, y1), pt(r_outer, a0, y0), pt(r_inner, a0, y0))
        mesh.add_quad(pt(r_outer, a1, y1), pt(r_inner, a1, y1), pt(r_inner, a1, y0), pt(r_outer, a1, y0))


def add_disc(mesh: Mesh, cx: float, cz: float, radius: float, height: float, segs: int = 16) -> None:
    add_cylinder(mesh, cx, height * 0.5, cz, radius, height, segs=segs, y0=0.0)


def add_taper(
    mesh: Mesh,
    cx: float,
    cz: float,
    r0: float,
    r1: float,
    y0: float,
    y1: float,
    segs: int = 8,
) -> None:
    if y1 < y0:
        y0, y1 = y1, y0
        r0, r1 = r1, r0
    ring_b = []
    ring_t = []
    for i in range(segs):
        ang = (i / segs) * math.tau
        ring_b.append((cx + math.cos(ang) * r0, y0, cz + math.sin(ang) * r0))
        ring_t.append((cx + math.cos(ang) * r1, y1, cz + math.sin(ang) * r1))
    cb = (cx, y0, cz)
    ct = (cx, y1, cz)
    for i in range(segs):
        j = (i + 1) % segs
        mesh.add_quad(ring_b[i], ring_t[i], ring_t[j], ring_b[j])
        mesh.add_tri(cb, ring_b[i], ring_b[j])
        mesh.add_tri(ct, ring_t[j], ring_t[i])


def add_rock(
    mesh: Mesh,
    cx: float,
    cy: float,
    cz: float,
    sx: float,
    sy: float,
    sz: float,
    seed: int,
) -> None:
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    corners = []
    for ix, x in enumerate((-hx, hx)):
        for iy, y in enumerate((-hy, hy)):
            for iz, z in enumerate((-hz, hz)):
                n = ((seed * 17 + ix * 13 + iy * 7 + iz * 3) % 11) / 11.0
                corners.append(
                    (
                        cx + x * (0.82 + 0.28 * n),
                        cy + y * (0.78 + 0.3 * ((n * 3) % 1)),
                        cz + z * (0.8 + 0.3 * ((n * 5) % 1)),
                    )
                )
    # corners index: x major, then y, then z -> 0..7
    faces = (
        (1, 3, 7, 5),
        (0, 4, 6, 2),
        (2, 6, 7, 3),
        (0, 1, 5, 4),
        (4, 5, 7, 6),
        (0, 2, 3, 1),
    )
    for a, b, c, d in faces:
        mesh.add_quad(corners[d], corners[c], corners[b], corners[a])


def add_banner(
    mesh: Mesh,
    cx: float,
    top: float,
    cz: float,
    width: float,
    height: float,
    facing: str = "z",
) -> None:
    hw = width * 0.5
    y0 = top - height
    if facing == "z":
        mesh.add_quad((cx - hw, top, cz), (cx + hw, top, cz), (cx + hw, y0, cz), (cx - hw, y0, cz))
        mesh.add_quad((cx - hw, y0, cz + 0.04), (cx + hw, y0, cz + 0.04), (cx + hw, top, cz + 0.04), (cx - hw, top, cz + 0.04))
    else:
        mesh.add_quad((cx, top, cz - hw), (cx, top, cz + hw), (cx, y0, cz + hw), (cx, y0, cz - hw))
        mesh.add_quad((cx + 0.04, y0, cz - hw), (cx + 0.04, y0, cz + hw), (cx + 0.04, top, cz + hw), (cx + 0.04, top, cz - hw))


def write_glb(
    path: Path,
    meshes: list[Mesh],
    materials: dict[str, dict[str, Any]],
    images: dict[str, bytes] | None = None,
) -> None:
    images = images or {}
    used_images: set[str] = set()
    for mesh in meshes:
        spec = materials[mesh.material]
        for key in ("texture", "roughnessTexture", "normalTexture", "emissiveTexture"):
            name = spec.get(key)
            if name:
                used_images.add(name)
    images = {name: png for name, png in images.items() if name in used_images}
    bin_parts: list[bytes] = []
    buffer_views: list[dict[str, Any]] = []
    accessors: list[dict[str, Any]] = []
    gltf_images: list[dict[str, Any]] = []
    textures: list[dict[str, Any]] = []
    image_index: dict[str, int] = {}

    def add_blob(blob: bytes, target: int | None = None) -> int:
        offset = sum(len(p) for p in bin_parts)
        pad = _align4(offset) - offset
        if pad:
            bin_parts.append(b"\x00" * pad)
            offset += pad
        bin_parts.append(blob)
        view: dict[str, Any] = {"buffer": 0, "byteOffset": offset, "byteLength": len(blob)}
        if target is not None:
            view["target"] = target
        buffer_views.append(view)
        return len(buffer_views) - 1

    for name, png in images.items():
        view = add_blob(png)
        gltf_images.append({"name": name, "mimeType": "image/png", "bufferView": view})
        textures.append({"source": len(gltf_images) - 1})
        image_index[name] = len(textures) - 1

    gltf_materials: list[dict[str, Any]] = []
    mat_index: dict[str, int] = {}
    for mesh in meshes:
        if mesh.material in mat_index:
            continue
        spec = materials[mesh.material]
        mat: dict[str, Any] = {
            "name": mesh.material,
            "pbrMetallicRoughness": {
                "baseColorFactor": spec.get("baseColorFactor", [1, 1, 1, 1]),
                "metallicFactor": spec.get("metallicFactor", 0.0),
                "roughnessFactor": spec.get("roughnessFactor", 0.85),
            },
        }
        tex_name = spec.get("texture")
        if tex_name:
            mat["pbrMetallicRoughness"]["baseColorTexture"] = {"index": image_index[tex_name]}
        rough_name = spec.get("roughnessTexture")
        if rough_name:
            mat["pbrMetallicRoughness"]["metallicRoughnessTexture"] = {"index": image_index[rough_name]}
        normal_name = spec.get("normalTexture")
        if normal_name:
            mat["normalTexture"] = {"index": image_index[normal_name], "scale": spec.get("normalScale", 1.0)}
        if spec.get("emissiveFactor"):
            mat["emissiveFactor"] = spec["emissiveFactor"]
        emissive_name = spec.get("emissiveTexture")
        if emissive_name:
            mat["emissiveTexture"] = {"index": image_index[emissive_name]}
        if spec.get("alphaMode"):
            mat["alphaMode"] = spec["alphaMode"]
            if spec.get("alphaCutoff") is not None:
                mat["alphaCutoff"] = spec["alphaCutoff"]
        if spec.get("doubleSided"):
            mat["doubleSided"] = True
        gltf_materials.append(mat)
        mat_index[mesh.material] = len(gltf_materials) - 1

    gltf_meshes: list[dict[str, Any]] = []
    nodes: list[dict[str, Any]] = []
    for mesh in meshes:
        pos = b"".join(struct.pack("<fff", *p) for p in mesh.positions)
        nrm = b"".join(struct.pack("<fff", *n) for n in mesh.normals)
        uv = b"".join(struct.pack("<ff", *t) for t in mesh.uvs)
        if len(mesh.positions) > 65535:
            idx = b"".join(struct.pack("<I", i) for i in mesh.indices)
            idx_type = 5125
        else:
            idx = b"".join(struct.pack("<H", i) for i in mesh.indices)
            idx_type = 5123
        xs = [p[0] for p in mesh.positions]
        ys = [p[1] for p in mesh.positions]
        zs = [p[2] for p in mesh.positions]
        pv = add_blob(pos, 34962)
        nv = add_blob(nrm, 34962)
        tv = add_blob(uv, 34962)
        iv = add_blob(idx, 34963)
        accessors.append(
            {
                "bufferView": pv,
                "componentType": 5126,
                "count": len(mesh.positions),
                "type": "VEC3",
                "min": [min(xs), min(ys), min(zs)],
                "max": [max(xs), max(ys), max(zs)],
            }
        )
        accessors.append({"bufferView": nv, "componentType": 5126, "count": len(mesh.normals), "type": "VEC3"})
        accessors.append({"bufferView": tv, "componentType": 5126, "count": len(mesh.uvs), "type": "VEC2"})
        accessors.append({"bufferView": iv, "componentType": idx_type, "count": len(mesh.indices), "type": "SCALAR"})
        gltf_meshes.append(
            {
                "name": mesh.name,
                "primitives": [
                    {
                        "attributes": {
                            "POSITION": len(accessors) - 4,
                            "NORMAL": len(accessors) - 3,
                            "TEXCOORD_0": len(accessors) - 2,
                        },
                        "indices": len(accessors) - 1,
                        "material": mat_index[mesh.material],
                    }
                ],
            }
        )
        nodes.append({"name": mesh.name, "mesh": len(gltf_meshes) - 1})

    blob = _pad4(b"".join(bin_parts))
    gltf = {
        "asset": {"version": "2.0", "generator": "ASCEND lobby C builder"},
        "scene": 0,
        "scenes": [{"nodes": list(range(len(nodes)))}],
        "nodes": nodes,
        "meshes": gltf_meshes,
        "materials": gltf_materials,
        "accessors": accessors,
        "bufferViews": buffer_views,
        "buffers": [{"byteLength": len(blob)}],
    }
    if gltf_images:
        gltf["images"] = gltf_images
        gltf["textures"] = textures
    json_bytes = _pad4(json.dumps(gltf, separators=(",", ":")).encode("utf-8"), b" ")
    total = 12 + 8 + len(json_bytes) + 8 + len(blob)
    header = struct.pack("<4sII", b"glTF", 2, total)
    json_chunk = struct.pack("<I4s", len(json_bytes), b"JSON") + json_bytes
    bin_chunk = struct.pack("<I4s", len(blob), b"BIN\x00") + blob
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(header + json_chunk + bin_chunk)


def read_glb(path: Path) -> dict[str, Any]:
    data = path.read_bytes()
    magic, version, length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF" or version != 2:
        raise ValueError(f"{path} is not a GLB v2 file")
    offset = 12
    json_len, json_type = struct.unpack_from("<I4s", data, offset)
    offset += 8
    gltf = json.loads(data[offset : offset + json_len].decode("utf-8"))
    offset += json_len
    blob = b""
    if offset < length:
        bin_len, bin_type = struct.unpack_from("<I4s", data, offset)
        offset += 8
        blob = data[offset : offset + bin_len]
    gltf["_blob"] = blob
    return gltf


def accessor_bytes(gltf: dict[str, Any], index: int) -> bytes:
    acc = gltf["accessors"][index]
    view = gltf["bufferViews"][acc["bufferView"]]
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    comps = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[acc["type"]]
    width = {5121: 1, 5123: 2, 5125: 4, 5126: 4}[acc["componentType"]]
    size = acc["count"] * comps * width
    return gltf["_blob"][start : start + size]


def mesh_triangles(gltf: dict[str, Any]) -> int:
    total = 0
    for mesh in gltf.get("meshes", []):
        for prim in mesh.get("primitives", []):
            acc = gltf["accessors"][prim["indices"]]
            total += acc["count"] // 3
    return total
