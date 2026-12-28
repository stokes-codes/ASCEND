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


actor = dict(assetId="ash_cantor_v1", status="PROPOSED_GENERATED_ASSET",
             units=dict(blenderUnit="1 Roblox stud", blenderUp="Z"),
             triangles=dict(parts=dict.fromkeys(LIMBS, 10), total=70),
             feetLowestVertexZ=0, parentLimb={k:k for k in LIMBS},
             pivotsBlender=dict.fromkeys(LIMBS, [0,1,2]),
             boundingBoxesBlender=dict.fromkeys(LIMBS, dict(center=[1,3,5])),
             weldOffsetsRoblox=dict.fromkeys(LIMBS, [1,3,-2]))
validate(actor)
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
