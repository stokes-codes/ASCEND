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
    ) -> None:
        self.add_tri(a, b, c, ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0)))
        self.add_tri(a, c, d, ((0.0, 0.0), (1.0, 1.0), (0.0, 1.0)))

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
    # +Y, -Y, +Z, -Z, +X, -X
    mesh.add_quad((x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1))
    mesh.add_quad((x0, y0, z1), (x1, y0, z1), (x1, y0, z0), (x0, y0, z0))
    mesh.add_quad((x0, y0, z1), (x0, y1, z1), (x1, y1, z1), (x1, y0, z1))
    mesh.add_quad((x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z0))
    mesh.add_quad((x1, y0, z1), (x1, y1, z1), (x1, y1, z0), (x1, y0, z0))
    mesh.add_quad((x0, y0, z0), (x0, y1, z0), (x0, y1, z1), (x0, y0, z1))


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
        mesh.add_quad(ring_b[i], ring_b[j], ring_t[j], ring_t[i])
        mesh.add_tri(cb, ring_b[j], ring_b[i])
        mesh.add_tri(ct, ring_t[i], ring_t[j])


def add_disc(mesh: Mesh, cx: float, cz: float, radius: float, height: float, segs: int = 16) -> None:
    add_cylinder(mesh, cx, height * 0.5, cz, radius, height, segs=segs, y0=0.0)


def write_glb(
    path: Path,
    meshes: list[Mesh],
    materials: dict[str, dict[str, Any]],
    images: dict[str, bytes] | None = None,
) -> None:
    images = images or {}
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
        if spec.get("emissiveFactor"):
            mat["emissiveFactor"] = spec["emissiveFactor"]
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
