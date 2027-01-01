"""Author the Limitless portal in Blender and export limitless_portal.glb.

Run from the repo root:

    blender --background --factory-startup --python assets/blender/lobby_c/scripts/build_limitless_portal.py -- --mode finished
    blender --background --factory-startup --python assets/blender/lobby_c/scripts/build_limitless_portal.py -- --mode blockout

Add --render to build the finished portal, export it, and render the Limitless
gate, the wide lobby shot, and the Limitless animation from that scene.
Blender 5.2.6. Game coordinates are Y-up studs. The front vortex sheet stays
on local Z 8.7.
"""

from __future__ import annotations

import json
import math
import struct
import sys
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parents[1]
TEX = HERE / "textures"
Z_FRONT = 8.98
CY = 6.35


def game_to_blender(x: float, y: float, z: float) -> tuple[float, float, float]:
    return (x, -z, y)


class MeshBuild:
    def __init__(self) -> None:
        self.verts: list[tuple[float, float, float]] = []
        self.faces: list[tuple[int, ...]] = []
        self.uvs: list[tuple[tuple[float, float], ...]] = []

    def _add(self, points: tuple[tuple[float, float, float], ...], uvs: tuple[tuple[float, float], ...]) -> None:
        base = len(self.verts)
        self.verts.extend(game_to_blender(*p) for p in points)
        self.faces.append(tuple(range(base, base + len(points))))
        self.uvs.append(uvs)

    def tri(self, a, b, c, uvs=None) -> None:
        if uvs is None:
            uvs = ((0.0, 0.0), (1.0, 0.0), (0.0, 1.0))
        self._add((a, b, c), uvs)

    def quad(self, a, b, c, d, uv_scale: float = 0.18, uvs=None) -> None:
        if uvs is None:
            pts = (a, b, c, d)
            nx = abs((b[1] - a[1]) * (c[2] - a[2]) - (b[2] - a[2]) * (c[1] - a[1]))
            ny = abs((b[2] - a[2]) * (c[0] - a[0]) - (b[0] - a[0]) * (c[2] - a[2]))
            nz = abs((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]))
            mapped = []
            for p in pts:
                if ny >= nx and ny >= nz:
                    mapped.append((p[0] * uv_scale, p[2] * uv_scale))
                elif nx >= nz:
                    mapped.append((p[2] * uv_scale, p[1] * uv_scale))
                else:
                    mapped.append((p[0] * uv_scale, p[1] * uv_scale))
            uvs = tuple(mapped)
        self._add((a, b, c, d), uvs)


def add_box(mesh: MeshBuild, cx, cy, cz, sx, sy, sz) -> None:
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    x0, x1 = cx - hx, cx + hx
    y0, y1 = cy - hy, cy + hy
    z0, z1 = cz - hz, cz + hz
    mesh.quad((x0, y1, z1), (x1, y1, z1), (x1, y1, z0), (x0, y1, z0))
    mesh.quad((x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1))
    mesh.quad((x1, y0, z1), (x1, y1, z1), (x0, y1, z1), (x0, y0, z1))
    mesh.quad((x0, y0, z0), (x0, y1, z0), (x1, y1, z0), (x1, y0, z0))
    mesh.quad((x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1))
    mesh.quad((x0, y0, z1), (x0, y1, z1), (x0, y1, z0), (x0, y0, z0))


def rolled_box(mesh: MeshBuild, cx, cy, cz, sx, sy, sz, roll) -> None:
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    c, s = math.cos(roll), math.sin(roll)

    def rot(x, y, z):
        return cx + x * c - y * s, cy + x * s + y * c, cz + z

    corners = []
    for z in (-hz, hz):
        for x, y in ((-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy)):
            corners.append(rot(x, y, z))
    b = corners[0:4]
    t = corners[4:8]
    mesh.quad(t[0], t[1], t[2], t[3])
    mesh.quad(b[3], b[2], b[1], b[0])
    mesh.quad(b[3], t[3], t[2], b[2])
    mesh.quad(b[1], t[1], t[0], b[0])
    mesh.quad(b[2], t[2], t[1], b[1])
    mesh.quad(b[0], t[0], t[3], b[3])


def jagged_shard(mesh: MeshBuild, cx, cy, cz, length, width, depth, roll) -> None:
    c, s = math.cos(roll), math.sin(roll)

    def rot(x, y, z):
        return cx + x * c - y * s, cy + x * s + y * c, cz + z

    hw, hd = width * 0.5, depth * 0.5
    base = [
        rot(-hw * 0.92, -length * 0.40, -hd * 0.62),
        rot(hw * 0.78, -length * 0.48, -hd),
        rot(hw, -length * 0.28, -hd * 0.15),
        rot(hw * 0.42, -length * 0.36, hd),
        rot(-hw * 0.55, -length * 0.44, hd * 0.72),
    ]
    tip = rot(width * 0.18, length * 0.62, depth * 0.06)
    mesh.tri(base[0], base[1], base[2])
    mesh.tri(base[0], base[2], base[3])
    mesh.tri(base[0], base[3], base[4])
    for i in range(5):
        mesh.tri(base[i], tip, base[(i + 1) % 5])


def add_cylinder(mesh: MeshBuild, cx, cy, cz, radius, height, segs=24, y0=None) -> None:
    bottom = cy - height * 0.5 if y0 is None else y0
    top = bottom + height
    ring_b = []
    ring_t = []
    for i in range(segs):
        ang = (i / segs) * math.tau
        ring_b.append((cx + math.cos(ang) * radius, bottom, cz + math.sin(ang) * radius))
        ring_t.append((cx + math.cos(ang) * radius, top, cz + math.sin(ang) * radius))
    cb = (cx, bottom, cz)
    ct = (cx, top, cz)
    for i in range(segs):
        j = (i + 1) % segs
        mesh.quad(ring_b[i], ring_t[i], ring_t[j], ring_b[j])
        mesh.tri(cb, ring_b[i], ring_b[j])
        mesh.tri(ct, ring_t[j], ring_t[i])


def portal_fill(mesh: MeshBuild, cz, half, y0, y1, peak) -> None:
    outline = [(-half, y0), (half, y0), (half, y1)]
    steps = 10
    for i in range(steps + 1):
        x = half - (2.0 * half) * (i / steps)
        arch = (peak - y1) * (1.0 - (abs(x) / max(half, 0.01)) ** 1.25)
        arch += 0.18 * math.sin(i * 1.7)
        outline.append((x, y1 + arch))
    outline.append((-half, y1))
    cx = 0.0
    cy = (y0 + peak) * 0.5
    span_y = max(peak - y0, 0.01)

    def uv(x, y):
        return ((x / half) * 0.5 + 0.5, (y - y0) / span_y)

    for front, sign in ((True, 1.0), (False, -1.0)):
        z = cz + 0.02 * sign
        center = (cx, cy, z)
        for i in range(len(outline)):
            x0, ya = outline[i]
            x1, yb = outline[(i + 1) % len(outline)]
            a = (x0, ya, z)
            b = (x1, yb, z)
            if front:
                mesh.tri(center, a, b, (uv(cx, cy), uv(x0, ya), uv(x1, yb)))
            else:
                mesh.tri(center, b, a, (uv(cx, cy), uv(x1, yb), uv(x0, ya)))


def build_meshes(mode: str) -> dict[str, MeshBuild]:
    finished = mode == "finished"
    iron = MeshBuild()
    cold = MeshBuild()
    deep = MeshBuild()
    glow = MeshBuild()
    cracks = MeshBuild()
    segs = 20 if finished else 12
    gaps = {2, 3, 9, 14, 15}
    for i in range(segs):
        if i in gaps:
            continue
        ang = (i + 0.5) / segs * math.tau
        jagged = 3.7 + (0.22 if i % 3 == 0 else 0.0) + (0.12 if i % 5 == 0 else 0.0)
        x = math.cos(ang) * jagged
        y = CY + math.sin(ang) * (jagged + 0.75)
        if y > 13.0 or y < 0.75 or abs(x) > 4.15:
            continue
        if abs(x) > 4.05:
            x = 4.05 if x > 0 else -4.05
        rolled_box(iron, x, y, Z_FRONT - 0.05, 1.48, 0.98, 0.84, ang)
        if finished and i % 2 == 0:
            add_box(glow, x * 0.9, CY + (y - CY) * 0.9, Z_FRONT + 0.5, 0.08, 0.42, 0.05)
    if finished:
        for ang in (0.4, 1.9, 3.5, 5.1):
            x = math.cos(ang) * 4.05
            y = CY + math.sin(ang) * 4.7
            if 0.8 < y < 12.6 and abs(x) < 4.2:
                rolled_box(iron, x, y, Z_FRONT + 0.95, 0.22, 1.15, 0.22, ang)
                rolled_box(iron, x * 0.92, y, Z_FRONT + 1.12, 0.7, 0.18, 0.18, ang + 0.7)
    fills = (
        (Z_FRONT - 0.28, 3.48, 0.46, 11.55),
        (Z_FRONT - 0.72, 3.48, 0.46, 11.55),
        (Z_FRONT - 0.96, 3.48, 0.46, 11.55),
        (Z_FRONT - 1.44, 3.48, 0.46, 11.55),
        (Z_FRONT - 1.92, 3.48, 0.46, 11.55),
    )
    for index, (z, half, y0, y1) in enumerate(fills):
        target = deep if index >= 2 else cold
        portal_fill(target, z, half, y0, y1, y1 + 0.85)
    if finished:
        gap_angs = (
            (2.5 / 20) * math.tau,
            (3.5 / 20) * math.tau,
            (9.5 / 20) * math.tau,
            (14.5 / 20) * math.tau,
            (15.5 / 20) * math.tau,
        )
        for i, ang in enumerate(gap_angs):
            reach = 3.35
            x = math.cos(ang) * reach
            y = CY + math.sin(ang) * (reach + 0.45)
            y = min(11.4, max(1.8, y))
            x = max(-3.55, min(3.55, x))
            roll = ang - math.pi * 0.5 + (0.16 if i % 2 == 0 else -0.12)
            z = Z_FRONT + 0.92 + 0.04 * (i % 2)
            jagged_shard(iron, x, y, z, 1.85, 0.88, 0.42, roll)
            rolled_box(cracks, x * 0.98, y, z + 0.24, 0.028, 0.62, 0.022, roll)
        add_cylinder(glow, 0.0, 0.22, Z_FRONT + 1.85, 2.35, 0.05, segs=24, y0=0.18)
    if mode == "blockout":
        gray = MeshBuild()
        gray.verts = iron.verts
        gray.faces = iron.faces
        gray.uvs = iron.uvs
        # Blockout keeps the broken ring and the full vortex depth, without shards or glow.
        sheets = MeshBuild()
        sheets.verts = cold.verts + deep.verts
        sheets.faces = cold.faces + [tuple(i + len(cold.verts) for i in face) for face in deep.faces]
        sheets.uvs = cold.uvs + deep.uvs
        return {"BlockGray": gray, "PortalCold": sheets}
    return {
        "Iron": iron,
        "PortalCold": cold,
        "PortalLimitlessDeep": deep,
        "GlowLimitless": glow,
        "GlowLimitlessShard": cracks,
    }


def _image(name: str):
    path = TEX / name
    image = bpy.data.images.load(str(path), check_existing=True)
    image.colorspace_settings.name = "sRGB"
    return image


def make_material(name: str, mode: str):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    principled = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    principled.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    if name == "BlockGray":
        principled.inputs["Base Color"].default_value = (0.45, 0.45, 0.47, 1.0)
        principled.inputs["Roughness"].default_value = 0.9
        principled.inputs["Metallic"].default_value = 0.0
        return mat
    if name == "Iron":
        principled.inputs["Metallic"].default_value = 0.78
        principled.inputs["Roughness"].default_value = 0.42
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = _image("lobby_c_iron.png")
        links.new(tex.outputs["Color"], principled.inputs["Base Color"])
        return mat
    if name in ("PortalCold", "PortalLimitlessDeep"):
        deep = name == "PortalLimitlessDeep"
        principled.inputs["Metallic"].default_value = 0.0
        principled.inputs["Roughness"].default_value = 0.1 if deep else 0.12
        tex_name = "lobby_c_portal_limitless_deep.png" if deep else "lobby_c_portal_cold.png"
        if mode == "finished":
            tex = nodes.new("ShaderNodeTexImage")
            tex.image = _image(tex_name)
            links.new(tex.outputs["Color"], principled.inputs["Base Color"])
            links.new(tex.outputs["Alpha"], principled.inputs["Alpha"])
            if "Emission Color" in principled.inputs:
                links.new(tex.outputs["Color"], principled.inputs["Emission Color"])
        emit = (0.48, 0.02, 0.04, 1.0) if deep else (0.62, 0.03, 0.05, 1.0)
        if "Emission Color" in principled.inputs and mode != "finished":
            principled.inputs["Emission Color"].default_value = emit
        if "Emission Strength" in principled.inputs:
            principled.inputs["Emission Strength"].default_value = 1.4 if deep else 1.8
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"
        if hasattr(mat, "surface_render_method"):
            mat.surface_render_method = "BLENDED"
        mat.use_backface_culling = False
        return mat
    # Glow bases stay white in the GLB. Emissive color carries the crimson.
    principled.inputs["Metallic"].default_value = 0.0
    principled.inputs["Roughness"].default_value = 0.32 if name == "GlowLimitlessShard" else 0.28
    emit = (0.42, 0.025, 0.03, 1.0) if name == "GlowLimitlessShard" else (0.95, 0.03, 0.045, 1.0)
    if "Emission Color" in principled.inputs:
        principled.inputs["Emission Color"].default_value = emit
    if "Emission Strength" in principled.inputs:
        principled.inputs["Emission Strength"].default_value = 1.0
    return mat


def object_from_build(asset: str, material: str, build: MeshBuild, mode: str):
    mesh = bpy.data.meshes.new(f"{asset}_{material}")
    mesh.from_pydata(build.verts, [], build.faces)
    mesh.update()
    uv_layer = mesh.uv_layers.new(name="UVMap")
    for face, uvs in zip(mesh.polygons, build.uvs):
        for loop_index, uv in zip(face.loop_indices, uvs):
            uv_layer.data[loop_index].uv = uv
    mesh.materials.append(make_material(material, mode))
    obj = bpy.data.objects.new(f"{asset}_{material}", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def export_glb(path: Path, objects) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_unused_images=False,
        export_unused_textures=False,
        export_cameras=False,
        export_lights=False,
        export_animations=False,
    )


def patch_exported_materials(path: Path) -> None:
    """Blender omits default white glow bases and can flatten portal emission to white.

    The mesh, UVs, and images stay as Blender exported them. This only restores
    the material factors the lobby validator and portal_fx colors expect.
    """
    data = path.read_bytes()
    json_len, json_type = struct.unpack_from("<I4s", data, 12)
    gltf = json.loads(data[20 : 20 + json_len].decode("utf-8"))
    bin_offset = 20 + json_len
    blob = data[bin_offset:]
    wanted = {
        "PortalCold": [0.62, 0.03, 0.05],
        "PortalLimitlessDeep": [0.48, 0.02, 0.04],
    }
    for mat in gltf.get("materials", []):
        name = mat.get("name", "")
        pbr = mat.setdefault("pbrMetallicRoughness", {})
        if name.startswith("Glow"):
            pbr["baseColorFactor"] = [1, 1, 1, 1]
        if name in wanted:
            mat["emissiveFactor"] = wanted[name]
            pbr.setdefault("baseColorFactor", [1, 1, 1, 1])
    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    json_bytes += b" " * ((4 - (len(json_bytes) % 4)) % 4)
    total = 12 + 8 + len(json_bytes) + len(blob)
    path.write_bytes(
        struct.pack("<4sII", b"glTF", 2, total)
        + struct.pack("<I4s", len(json_bytes), b"JSON")
        + json_bytes
        + blob
    )


def triangle_count(path: Path) -> tuple[int, list[str], list[str]]:
    sys.path.insert(0, str(HERE))
    from glb_io import read_glb

    gltf = read_glb(path)
    tris = 0
    for mesh in gltf["meshes"]:
        for prim in mesh["primitives"]:
            acc = gltf["accessors"][prim["indices"]]
            tris += acc["count"] // 3
    return tris, [m.get("name", "") for m in gltf["meshes"]], [m.get("name", "") for m in gltf["materials"]]


def update_triangle_report(mode: str, glb: Path) -> None:
    report_path = glb.parent / "TRIANGLES.json"
    report = json.loads(report_path.read_text(encoding="utf-8"))
    tris, meshes, materials = triangle_count(glb)
    previous = report["assets"]["limitless_portal"]["triangles"]
    report["assets"]["limitless_portal"] = {"triangles": tris, "meshes": meshes, "materials": materials}
    report["triangles"] = report["triangles"] - previous + tris
    report_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")


def build(mode: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    builds = build_meshes(mode)
    objects = [object_from_build("limitless_portal", name, build, mode) for name, build in builds.items()]
    out = HERE / ("blockout" if mode == "blockout" else "exports") / "limitless_portal.glb"
    export_glb(out, objects)
    if mode == "finished":
        patch_exported_materials(out)
    update_triangle_report(mode, out)
    print(f"exported {out}")
    return objects


def _look_at(obj, target: Vector) -> None:
    direction = target - obj.location
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def render_from_scene(portal_objects) -> None:
    """Place the authored portal in the lobby and render from this Blender scene."""
    sys.path.insert(0, str(HERE))
    import render_lobby_c as render

    render.setup_world(fast=True)
    layout = json.loads((HERE / "lobby_layout.json").read_text(encoding="utf-8"))
    folder = HERE / "exports"
    for asset, place in layout["placements"].items():
        if asset == "limitless_portal":
            continue
        src = "training_dummy" if asset.startswith("training_dummy") else asset
        render.import_asset(folder / f"{src}.glb", tuple(place))
    root = bpy.data.objects.new("limitless_portal_root", None)
    bpy.context.scene.collection.objects.link(root)
    root.location = render.game_to_blender(40.0, 0.0, -28.0)
    for obj in portal_objects:
        obj.parent = root
    # Same preview tweaks the lobby renderer uses after GLB import.
    for mat in bpy.data.materials:
        if not mat.use_nodes:
            continue
        principled = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if principled is None:
            continue
        if mat.name.startswith("Glow") and "Emission Strength" in principled.inputs:
            principled.inputs["Emission Strength"].default_value = 6.5
        if mat.name.startswith("Portal") and mat.name not in ("PortalCold", "PortalLimitlessDeep"):
            if "Emission Strength" in principled.inputs:
                principled.inputs["Emission Strength"].default_value = 0.72 if "Deep" in mat.name else 0.48
        if mat.name.startswith("GlowCampaign") and "Emission Strength" in principled.inputs:
            principled.inputs["Emission Strength"].default_value = 5.5
        if mat.name.startswith("GlowLimitless") and "Base Color" in principled.inputs:
            principled.inputs["Base Color"].default_value = (0.28, 0.02, 0.03, 1.0)
        if mat.name.startswith("GlowLimitlessShard") and "Emission Strength" in principled.inputs:
            principled.inputs["Emission Strength"].default_value = 1.05
        elif mat.name.startswith("GlowLimitless") and "Emission Strength" in principled.inputs:
            principled.inputs["Emission Strength"].default_value = 2.8
        if mat.name == "Mist" and "Alpha" in principled.inputs:
            principled.inputs["Alpha"].default_value = 0.78
    out = HERE / "renders" / "portals"
    out.mkdir(parents=True, exist_ok=True)
    cam_data = bpy.data.cameras.new("Eye")
    cam = bpy.data.objects.new("Eye", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    views = {
        "gate_limitless": ((40.0, 5.0, 2.0), (40.0, 10.0, -28.0), 28),
        "lobby_portals": ((0.0, 7.4, 46.0), (0.0, 8.2, -26.0), 18),
    }
    for name, (eye, target, lens) in views.items():
        cam_data.lens = lens
        cam.location = render.game_to_blender(*eye)
        _look_at(cam, render.game_to_blender(*target))
        bpy.context.scene.render.filepath = str(out / f"{name}.png")
        bpy.ops.render.render(write_still=True)
    cam_data.lens = 28
    cam.location = render.game_to_blender(40.0, 5.0, 2.0)
    _look_at(cam, render.game_to_blender(40.0, 10.0, -28.0))
    for frame in range(12):
        render._scroll_portals(frame / 12.0)
        bpy.context.scene.render.filepath = str(out / f"limitless_{frame:02d}.png")
        bpy.ops.render.render(write_still=True)
    print(f"rendered from authored scene to {out}")


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    mode = "finished"
    if "--mode" in argv:
        mode = argv[argv.index("--mode") + 1]
    objects = build(mode)
    if "--render" in argv:
        if mode != "finished":
            raise SystemExit("--render needs --mode finished")
        render_from_scene(objects)


if __name__ == "__main__":
    main()
