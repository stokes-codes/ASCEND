"""Eye-height Eevee renders of lobby C. Not a Roblox Studio capture.

blender --background --factory-startup --python assets/blender/lobby_c/render_lobby_c.py -- --mode finished
"""

from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent


def game_to_blender(x: float, y: float, z: float) -> Vector:
    return Vector((x, -z, y))


def look_at(obj, target: Vector) -> None:
    direction = target - obj.location
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def import_asset(path: Path, place: tuple[float, float, float]) -> None:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    added = [o for o in bpy.data.objects if o not in before]
    root = bpy.data.objects.new(path.stem + "_root", None)
    bpy.context.scene.collection.objects.link(root)
    root.location = game_to_blender(*place)
    for obj in added:
        if obj.parent is None:
            obj.parent = root


def _add_light(name: str, kind: str, energy: float, color: tuple[float, float, float], loc=None, rot=None, size=None):
    data = bpy.data.lights.new(name, kind)
    data.energy = energy
    data.color = color
    if size is not None and hasattr(data, "shadow_soft_size"):
        data.shadow_soft_size = size
    if kind != "SUN" and hasattr(data, "use_shadow"):
        data.use_shadow = False
    if kind == "AREA" and hasattr(data, "size"):
        data.size = size or 8.0
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    if loc is not None:
        obj.location = game_to_blender(*loc)
    if rot is not None:
        obj.rotation_euler = rot
    return obj


def setup_world(fast: bool = False) -> None:
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 640 if fast else 1280
    scene.render.resolution_y = 360 if fast else 720
    scene.render.image_settings.file_format = "PNG"
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = -0.22
    scene.view_settings.gamma = 1.0
    if hasattr(scene, "eevee"):
        scene.eevee.taa_render_samples = 4 if fast else 16
        if hasattr(scene.eevee, "use_bloom"):
            scene.eevee.use_bloom = True
            scene.eevee.bloom_intensity = 0.08
            scene.eevee.bloom_threshold = 1.0
        if hasattr(scene.eevee, "use_gtao"):
            scene.eevee.use_gtao = True
            scene.eevee.gtao_distance = 1.2
    world = bpy.data.worlds.new("LobbyWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.16, 0.19, 0.28, 1.0)
    bg.inputs[1].default_value = 0.55
    if hasattr(scene.world, "mist_settings"):
        scene.world.mist_settings.use_mist = True
        scene.world.mist_settings.start = 42.0
        scene.world.mist_settings.depth = 90.0
        scene.world.mist_settings.falloff = "QUADRATIC"

    # Cool moonlight from the south-east so vertical stone faces read, not only the floor.
    _add_light(
        "Moon",
        "SUN",
        1.35,
        (0.72, 0.80, 1.0),
        rot=(math.radians(32), math.radians(-36), math.radians(12)),
    )
    _add_light(
        "SkyFill",
        "SUN",
        0.72,
        (0.64, 0.72, 0.90),
        rot=(math.radians(72), math.radians(48), math.radians(-8)),
    )
    _add_light("WallFill", "AREA", 240.0, (0.72, 0.78, 0.94), loc=(0.0, 14.0, 22.0), size=56.0)
    look_at(bpy.data.objects["WallFill"], game_to_blender(0.0, 6.0, -28.0))
    _add_light("ArchFill", "AREA", 180.0, (0.70, 0.76, 0.92), loc=(0.0, 18.0, -8.0), size=40.0)
    look_at(bpy.data.objects["ArchFill"], game_to_blender(0.0, 12.0, -40.0))
    _add_light("ObsFill", "AREA", 340.0, (0.62, 0.70, 0.95), loc=(40.0, 14.0, -8.0), size=22.0)
    look_at(bpy.data.objects["ObsFill"], game_to_blender(40.0, 10.0, -28.0))
    _add_light("GateFill", "AREA", 280.0, (0.78, 0.74, 0.82), loc=(-40.0, 14.0, -8.0), size=22.0)
    look_at(bpy.data.objects["GateFill"], game_to_blender(-40.0, 10.0, -28.0))
    _add_light("StatueFill", "AREA", 260.0, (0.74, 0.76, 0.88), loc=(-12.0, 8.0, 18.0), size=14.0)
    look_at(bpy.data.objects["StatueFill"], game_to_blender(-12.0, 3.5, 8.0))
    _add_light("StatueBack", "AREA", 220.0, (0.70, 0.74, 0.88), loc=(-12.0, 7.0, -2.0), size=12.0)
    look_at(bpy.data.objects["StatueBack"], game_to_blender(-12.0, 3.5, 8.0))
    _add_light("CliffNorth", "AREA", 620.0, (0.74, 0.80, 0.94), loc=(0.0, 18.0, -64.0), size=56.0)
    look_at(bpy.data.objects["CliffNorth"], game_to_blender(0.0, 10.0, -58.0))
    _add_light("CliffSouth", "AREA", 540.0, (0.74, 0.80, 0.94), loc=(0.0, 18.0, 64.0), size=56.0)
    look_at(bpy.data.objects["CliffSouth"], game_to_blender(0.0, 10.0, 58.0))
    _add_light("VistaFill", "AREA", 520.0, (0.74, 0.76, 0.90), loc=(0.0, 28.0, -70.0), size=36.0)
    look_at(bpy.data.objects["VistaFill"], game_to_blender(0.0, 28.0, -92.0))

    # Warm focal lights at the gates, shop, bays, and vista windows. Fire stays Claude's in code.
    warm_spots = [
        ("GateWarmL", (-46.0, 9.0, -22.0), 900.0),
        ("GateWarmR", (-34.0, 9.0, -22.0), 900.0),
        ("GateArch", (-40.0, 11.0, -20.0), 700.0),
        ("CampaignPortal", (-40.0, 6.4, -21.2), 1400.0),
        ("LimitlessPortal", (40.0, 8.0, -8.0), 280.0),
        ("ShopWarmA", (-56.0, 4.2, 27.0), 360.0),
        ("ShopWarmB", (-48.0, 4.2, 27.0), 360.0),
        ("BayWarm1", (-52.0, 4.2, -10.0), 420.0),
        ("BayWarm2", (-44.0, 4.2, -14.0), 420.0),
        ("BayWarm3", (-36.0, 4.2, -14.0), 420.0),
        ("BayWarm4", (-28.0, 4.2, -10.0), 420.0),
        ("VistaWinA", (-2.6, 22.0, -84.0), 1400.0),
        ("VistaWinB", (2.6, 22.0, -84.0), 1400.0),
        ("VistaWinC", (0.0, 34.0, -84.0), 1100.0),
        ("ObsCoolA", (34.0, 10.0, -22.0), 520.0),
        ("ObsCoolB", (46.0, 10.0, -22.0), 520.0),
    ]
    for name, loc, energy in warm_spots:
        if name.startswith("Obs") or name.startswith("Limitless"):
            color = (0.78, 0.04, 0.07)
        elif name.startswith("Gate") or name.startswith("Campaign") or name.startswith("Bay"):
            color = (0.62, 0.34, 1.0)
        else:
            color = (1.0, 0.62, 0.28)
        _add_light(name, "POINT", energy, color, loc=loc, size=1.6)

    for mat in bpy.data.materials:
        if not mat.use_nodes:
            continue
        principled = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if principled is None:
            continue
        if mat.name.startswith("Glow") and "Emission Strength" in principled.inputs:
            principled.inputs["Emission Strength"].default_value = 6.5
        if mat.name == "Mist" and "Alpha" in principled.inputs:
            principled.inputs["Alpha"].default_value = 0.78
        if hasattr(mat, "use_backface_culling"):
            mat.use_backface_culling = mat.name not in ("Mist", "BannerWarm", "BannerCold")


def render_views(out_dir: Path, only: str | None = None, diag: bool = False) -> None:
    cam_data = bpy.data.cameras.new("Eye")
    cam = bpy.data.objects.new("Eye", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    views = {
        "spawn_north": ((0.0, 5.0, 36.0), (0.0, 6.0, -20.0)),
        "lobby_portals": ((0.0, 7.4, 46.0), (0.0, 8.2, -26.0)),
        "gate_tower": ((-40.0, 5.0, 2.0), (-40.0, 10.0, -28.0)),
        "gate_limitless": ((40.0, 5.0, 2.0), (40.0, 10.0, -28.0)),
        "shop": ((-28.0, 5.0, 36.0), (-52.0, 4.0, 24.0)),
        "back_to_spawn": ((0.0, 5.0, -16.0), (0.0, 5.0, 36.0)),
        "overview": ((0.0, 38.0, 68.0), (0.0, 6.0, -18.0)),
        "night_concept": ((6.0, 16.0, 46.0), (0.0, 8.0, -24.0)),
    }
    if diag:
        views = {
            "knights": ((-12.0, 5.0, 22.0), (-12.0, 4.2, 8.0)),
            "knights_three_quarter": ((-4.0, 5.0, 20.0), (-12.0, 4.0, 8.0)),
            "observatory_break": ((58.0, 16.0, -8.0), (40.0, 16.0, -28.0)),
            "vista": ((0.0, 18.0, -42.0), (0.0, 32.0, -92.0)),
            "outside_north": ((0.0, 6.0, -62.0), (0.0, 4.0, -50.0)),
            "outside_south": ((0.0, 6.0, 62.0), (0.0, 4.0, 50.0)),
            "outside_gate": ((-40.0, 6.0, -42.0), (-40.0, 10.0, -28.0)),
        }
    out_dir.mkdir(parents=True, exist_ok=True)
    for name, (eye, target) in views.items():
        if only and name != only:
            continue
        cam_data.lens = 18 if name == "lobby_portals" else 28
        night = name == "night_concept"
        bpy.context.scene.view_settings.exposure = -0.36 if night else -0.24
        bg = bpy.context.scene.world.node_tree.nodes["Background"]
        if night:
            bg.inputs[0].default_value = (0.06, 0.08, 0.14, 1.0)
            bg.inputs[1].default_value = 0.42
        else:
            bg.inputs[0].default_value = (0.14, 0.17, 0.24, 1.0)
            bg.inputs[1].default_value = 0.48
        cam.location = game_to_blender(*eye)
        look_at(cam, game_to_blender(*target))
        bpy.context.scene.render.filepath = str(out_dir / f"{name}.png")
        bpy.ops.render.render(write_still=True)


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    mode = "finished"
    if "--mode" in argv:
        mode = argv[argv.index("--mode") + 1]
    out_name = mode
    if "--out" in argv:
        out_name = argv[argv.index("--out") + 1]
    only = argv[argv.index("--only") + 1] if "--only" in argv else None
    fast = "--fast" in argv
    folder = HERE / ("exports" if mode == "finished" else "blockout")
    layout = json.loads((HERE / "lobby_layout.json").read_text(encoding="utf-8"))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    setup_world(fast=fast)
    placements = layout["placements"]
    for asset, place in placements.items():
        src = "training_dummy" if asset.startswith("training_dummy") else asset
        import_asset(folder / f"{src}.glb", tuple(place))
    # Material tweaks after import, once the GLB materials exist.
    for mat in bpy.data.materials:
        if not mat.use_nodes:
            continue
        principled = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if principled is None:
            continue
        if mat.name.startswith("Glow") and "Emission Strength" in principled.inputs:
            principled.inputs["Emission Strength"].default_value = 6.5
        if mat.name.startswith("Portal") and "Emission Strength" in principled.inputs:
            if mat.name in ("PortalCold", "PortalLimitlessDeep"):
                principled.inputs["Emission Strength"].default_value = 1.4 if "Deep" in mat.name else 1.8
                tex = next((n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE"), None)
                if tex is not None and "Emission Color" in principled.inputs:
                    mat.node_tree.links.new(tex.outputs["Color"], principled.inputs["Emission Color"])
            else:
                principled.inputs["Emission Strength"].default_value = 0.72 if "Deep" in mat.name else 0.48
            if "Alpha" in principled.inputs:
                # Keep the texture alpha so the swirl and rim stay visible.
                principled.inputs["Alpha"].default_value = 1.0
            if "Roughness" in principled.inputs:
                principled.inputs["Roughness"].default_value = 0.08
        if mat.name.startswith("GlowCampaign"):
            if "Emission Strength" in principled.inputs:
                principled.inputs["Emission Strength"].default_value = 5.5
        if mat.name.startswith("GlowLimitless") and "Base Color" in principled.inputs:
            # GLB glow bases stay white. The preview darkens them so accents read red, not pink.
            principled.inputs["Base Color"].default_value = (0.28, 0.02, 0.03, 1.0)
        if mat.name.startswith("GlowLimitlessShard"):
            if "Emission Strength" in principled.inputs:
                principled.inputs["Emission Strength"].default_value = 1.05
        elif mat.name.startswith("GlowLimitless"):
            if "Emission Strength" in principled.inputs:
                principled.inputs["Emission Strength"].default_value = 2.8
        if mat.name == "Mist" and "Alpha" in principled.inputs:
            principled.inputs["Alpha"].default_value = 0.78
        if hasattr(mat, "use_backface_culling"):
            mat.use_backface_culling = mat.name not in (
                "Mist",
                "BannerWarm",
                "BannerCold",
                "BannerCampaign",
                "PortalWarm",
                "PortalCold",
                "PortalCampaignDeep",
                "PortalLimitlessDeep",
            )
    diag = "--diag" in argv
    anim = "--anim" in argv
    signs = "--signs" in argv
    out = HERE / "renders" / ("portals" if anim or signs else ("diag" if diag else out_name))
    if signs:
        render_sign_closeups(out)
    elif anim:
        render_portal_anim(out, only)
    else:
        render_views(out, only, diag=diag)
    print(f"wrote renders to {out}")


def _scroll_portals(offset: float) -> None:
    for mat in bpy.data.materials:
        if not mat.use_nodes or not mat.name.startswith("Portal"):
            continue
        nodes = mat.node_tree.nodes
        mapping = nodes.get("PortalMapping")
        tex = next((n for n in nodes if n.type == "TEX_IMAGE"), None)
        if tex is None:
            continue
        if mapping is None:
            mapping = nodes.new("ShaderNodeMapping")
            mapping.name = "PortalMapping"
            coord = nodes.new("ShaderNodeTexCoord")
            mat.node_tree.links.new(coord.outputs["UV"], mapping.inputs["Vector"])
            mat.node_tree.links.new(mapping.outputs["Vector"], tex.inputs["Vector"])
        direction = -1.0 if "Deep" in mat.name else 1.0
        angle = direction * offset * math.tau
        mapping.inputs["Rotation"].default_value[2] = angle
        if mat.name in ("PortalCold", "PortalLimitlessDeep"):
            # Rotate around the UV center so the vortex stays in the opening.
            cosine, sine = math.cos(angle), math.sin(angle)
            mapping.inputs["Location"].default_value[0] = 0.5 - (0.5 * cosine - 0.5 * sine)
            mapping.inputs["Location"].default_value[1] = 0.5 - (0.5 * sine + 0.5 * cosine)
            tex.extension = "EXTEND"
        else:
            mapping.inputs["Location"].default_value[0] = direction * offset * 0.15
    pulse = 0.72 + 0.28 * math.sin(offset * math.tau)
    for mat in bpy.data.materials:
        if not mat.use_nodes or not mat.name.startswith("GlowCampaign") and not mat.name.startswith("GlowLimitless"):
            continue
        principled = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if principled and "Emission Strength" in principled.inputs:
            if mat.name.startswith("GlowLimitlessShard"):
                principled.inputs["Emission Strength"].default_value = 0.9 + 0.3 * pulse
            elif mat.name.startswith("GlowLimitless"):
                # Keep Limitless accents red. A strong pulse washed the underline toward pink.
                principled.inputs["Emission Strength"].default_value = 3.0 + 0.6 * pulse
            else:
                principled.inputs["Emission Strength"].default_value = 4.2 + 2.4 * pulse


def render_sign_closeups(out_dir: Path) -> None:
    """Straight-on lobby-side close-ups of the overhead signs."""
    out_dir.mkdir(parents=True, exist_ok=True)
    # Face centers from the label builders: campaign z=6.15+0.28, limitless z=9.55+0.28.
    views = {
        "campaign_label_close": ((-40.0, 16.55, -11.6), (-40.0, 16.45, -21.57)),
        "limitless_label_close": ((40.0, 15.95, -8.2), (40.0, 15.85, -18.17)),
    }
    cam_data = bpy.data.cameras.new("SignEye")
    cam_data.lens = 32
    cam = bpy.data.objects.new("SignEye", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    bpy.context.scene.view_settings.exposure = -0.18
    for name, (eye, target) in views.items():
        cam.location = game_to_blender(*eye)
        look_at(cam, game_to_blender(*target))
        bpy.context.scene.render.filepath = str(out_dir / f"{name}.png")
        bpy.ops.render.render(write_still=True)


def render_portal_anim(out_dir: Path, only: str | None = None) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    views = {
        "campaign": ((-40.0, 5.0, 2.0), (-40.0, 10.0, -28.0)),
        "limitless": ((40.0, 5.0, 2.0), (40.0, 10.0, -28.0)),
    }
    cam_data = bpy.data.cameras.new("PortalEye")
    cam_data.lens = 28
    cam = bpy.data.objects.new("PortalEye", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    for name, (eye, target) in views.items():
        if only and name != only:
            continue
        cam.location = game_to_blender(*eye)
        look_at(cam, game_to_blender(*target))
        for frame in range(12):
            _scroll_portals(frame / 12.0)
            bpy.context.scene.render.filepath = str(out_dir / f"{name}_{frame:02d}.png")
            bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
