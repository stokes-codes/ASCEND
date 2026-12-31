"""Eye-height Cycles/Eevee renders of lobby C. Not a Roblox Studio capture.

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


def setup_world() -> None:
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.image_settings.file_format = "PNG"
    scene.render.film_transparent = False
    scene.view_settings.exposure = 1.55
    scene.view_settings.gamma = 1.0
    if hasattr(scene, "eevee"):
        scene.eevee.taa_render_samples = 24
    world = bpy.data.worlds.new("LobbyWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.16, 0.18, 0.24, 1.0)
    bg.inputs[1].default_value = 1.15
    if hasattr(scene.world, "mist_settings"):
        scene.world.mist_settings.use_mist = True
        scene.world.mist_settings.start = 28.0
        scene.world.mist_settings.depth = 70.0
    sun = bpy.data.lights.new("Moon", "SUN")
    sun.energy = 3.4
    sun.color = (0.82, 0.86, 1.0)
    sun_obj = bpy.data.objects.new("Moon", sun)
    bpy.context.scene.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = (math.radians(42), math.radians(18), math.radians(25))
    fill = bpy.data.lights.new("Fill", "SUN")
    fill.energy = 1.8
    fill.color = (0.7, 0.74, 0.85)
    fill_obj = bpy.data.objects.new("Fill", fill)
    bpy.context.scene.collection.objects.link(fill_obj)
    fill_obj.rotation_euler = (math.radians(70), math.radians(-30), math.radians(-10))
    warm = bpy.data.lights.new("Warm", "POINT")
    warm.energy = 2500
    warm.color = (1.0, 0.62, 0.28)
    warm_obj = bpy.data.objects.new("Warm", warm)
    bpy.context.scene.collection.objects.link(warm_obj)
    warm_obj.location = game_to_blender(-40, 12, -18)
    cold = bpy.data.lights.new("Cold", "POINT")
    cold.energy = 2500
    cold.color = (0.5, 0.7, 1.0)
    cold_obj = bpy.data.objects.new("Cold", cold)
    bpy.context.scene.collection.objects.link(cold_obj)
    cold_obj.location = game_to_blender(40, 12, -18)
    shop = bpy.data.lights.new("Shop", "POINT")
    shop.energy = 1800
    shop.color = (1.0, 0.7, 0.4)
    shop_obj = bpy.data.objects.new("Shop", shop)
    bpy.context.scene.collection.objects.link(shop_obj)
    shop_obj.location = game_to_blender(-48, 8, 26)
    mid = bpy.data.lights.new("Mid", "POINT")
    mid.energy = 2200
    mid.color = (0.85, 0.82, 0.9)
    mid_obj = bpy.data.objects.new("Mid", mid)
    bpy.context.scene.collection.objects.link(mid_obj)
    mid_obj.location = game_to_blender(0, 14, 8)


def render_views(out_dir: Path) -> None:
    cam_data = bpy.data.cameras.new("Eye")
    cam_data.lens = 28
    cam = bpy.data.objects.new("Eye", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    views = {
        "spawn_north": ((0.0, 5.0, 36.0), (0.0, 6.0, -20.0)),
        "gate_tower": ((-40.0, 5.0, 2.0), (-40.0, 10.0, -28.0)),
        "gate_limitless": ((40.0, 5.0, 2.0), (40.0, 10.0, -28.0)),
        "shop": ((-28.0, 5.0, 36.0), (-52.0, 4.0, 24.0)),
        "back_to_spawn": ((0.0, 5.0, -16.0), (0.0, 5.0, 36.0)),
        "overview": ((0.0, 38.0, 68.0), (0.0, 6.0, -18.0)),
        "night_concept": ((6.0, 16.0, 46.0), (0.0, 8.0, -24.0)),
    }
    out_dir.mkdir(parents=True, exist_ok=True)
    for name, (eye, target) in views.items():
        night = name == "night_concept"
        bpy.context.scene.view_settings.exposure = 0.95 if night else 0.85
        bg = bpy.context.scene.world.node_tree.nodes["Background"]
        if night:
            bg.inputs[0].default_value = (0.05, 0.06, 0.11, 1.0)
            bg.inputs[1].default_value = 0.7
        else:
            bg.inputs[0].default_value = (0.16, 0.18, 0.24, 1.0)
            bg.inputs[1].default_value = 1.15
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
    folder = HERE / ("exports" if mode == "finished" else "blockout")
    layout = json.loads((HERE / "lobby_layout.json").read_text(encoding="utf-8"))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    setup_world()
    placements = layout["placements"]
    for asset, place in placements.items():
        src = "training_dummy" if asset.startswith("training_dummy") else asset
        import_asset(folder / f"{src}.glb", tuple(place))
    out = HERE / "renders" / out_name
    render_views(out)
    print(f"wrote renders to {out}")


if __name__ == "__main__":
    main()
