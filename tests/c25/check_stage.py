"""Synthetic metadata only. No generated models or measured performance."""
from copy import deepcopy
from stage import LIMBS, validate


def reject(m, path, value):
    bad = deepcopy(m)
    target = bad
    for key in path[:-1]:
        target = target[key]
    target[path[-1]] = value
    try:
        validate(bad)
    except (ValueError, KeyError):
        return
    raise AssertionError(path)


parents = {**{k:k for k in LIMBS}, "LeftForearm":"LeftArm", "RightForearm":"RightArm"}
actor = dict(assetId="ash_cantor_v1", status="PROPOSED_GENERATED_ASSET",
             units=dict(blenderUnit="1 Roblox stud", blenderUp="Z"),
             triangles=dict(parts=dict.fromkeys(parents, 10), total=90),
             feetLowestVertexZ=0, parentLimb=parents,
             pivotsBlender=dict.fromkeys(parents, [0,1,2]),
             boundingBoxesBlender=dict.fromkeys(parents, dict(center=[1,3,5])),
             weldOffsetsRoblox=dict.fromkeys(parents, [1,3,-2]))
validate(actor)
reject(actor, ["parentLimb","LeftForearm"], "RightArm")
reject(actor, ["triangles", "total"], 3501)
reject(actor, ["parentLimb","Head"], "Chest")
reject(actor, ["weldOffsetsRoblox","Torso"], [1,3,2])
reject(actor, ["pivotsBlender","LeftArm"], [0,0,float("nan")])
room = dict(assetId="muted_nave_v1", status="PROPOSED_GENERATED_ROOM",
            roomBounds=dict(width=52, length=96, daisRise=2, centerAisleClearWidth=16),
            measuredTotalTriangles=100, placedInstanceCount=2, placements=[
                dict(instanceName="NorthDais", moduleId="nave_dais_platform",
                     locationBlender=[0,39,0], locationRoblox=[0,0,-39]),
                dict(instanceName="Vault", moduleId="nave_vault_rib", collection="RoofVisual",
                     locationBlender=[0,0,24], locationRoblox=[0,24,0])],
            provisionalMarkers=dict(playerSouthEntranceBlender=[0,-36,0],
                                    waveAStalkerSpawnsBlender=[[-6,-14,0],[6,-14,0]],
                                    waveBStalkerSpawnBlender=[-8,35,2],
                                    waveBAshCantorDaisSpawnBlender=[6,35,2]))
validate(room)
reject(room, ["status"], "PROPOSED_ROOM_LAYOUT")
reject(room, ["measuredTotalTriangles"], 18001)
reject(room, ["placements",1,"collection"], "VisualRoom")
reject(room, ["provisionalMarkers","playerSouthEntranceBlender"], [0,42,0])
reject(room, ["placements",0], dict(room["placements"][0],
       locationBlender=[0,-39,0], locationRoblox=[0,0,39]))
print("C25 synthetic staging checks passed")

# Plans are checked separately from measured manifests.
from compare_plans import compare, turned

spec = dict(assetId="ash_cantor_v1", status="PROPOSED_BLOCKOUT_SPEC", facingBlender="-Y",
            parts={k: dict(parentLimb=v) for k, v in parents.items()})
plan = deepcopy(room)
plan["status"] = "PROPOSED_ROOM_LAYOUT"
plan["placements"][0]["locationBlender"] = [0,38,0]
plan["placements"].append(dict(instanceName="EastCollapsedColumn", locationBlender=[16,13,0]))
assert turned([16,4,2]) == [-16,2,4]
assert not compare(spec, plan)
plan["placements"][-1]["locationBlender"] = [16.5,4,0]
assert len(compare(spec, plan)) == 1
del spec["parts"]["RightForearm"]
assert len(compare(spec, plan)) == 2
print("C25 plan comparison checks passed")
