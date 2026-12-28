# C26 offline export acceptance

Use Python 3.10+ from the repository root. Pass the original generated manifest
in each pack directory. File references must resolve inside that directory.
No Blender launch, uploads, Studio sync or project changes are involved.

```sh
python3 -B tests/c26/check.py
python3 -B tests/c26/pack.py "$ACTOR/PROPOSED_IMPORT_MANIFEST.json" "$ROOM/PROPOSED_ROOM_MANIFEST.json"
python3 -B tests/c26/check.py "$ACTOR/PROPOSED_IMPORT_MANIFEST.json" "$ROOM/PROPOSED_ROOM_MANIFEST.json"
```

Set ACTOR and ROOM to the local output folders. Repeat for each pair.
The first command needs only the tracked Stalker GLB. The second checks actual
exports. The third also injects synthetic failures in memory. A failed check
returns nonzero. Keep the existing greybox and send the failure to the owner.
This tool does not implement a runtime fallback or authorize publishing.

## Initial local results (historical wall coordinates)

Read-only check of Claude's Blender outputs, identified by folder and matched
to his reported build counts. Generator commit provenance was not embedded in
the exports. Counts include every indexed mesh instance in the main scene,
plus the separate roof for rooms. Kit and chest duplicates are excluded.

| Folder | Mesh instances | Triangles | Proposed cap |
| --- | ---: | ---: | ---: |
| ash_cantor_v3 | 9 | 2924 | 3500 |
| vault_warden_v3 | 11 | 3072 | 5000 |
| muted_nave_v3 | 52 | 2804 | 18000 |
| reliquary_span_v2 | 39 | 2148 | 18000 |

All four passed and 14 synthetic mutations were rejected. First-generation
Cantor and Nave packs were held for missing forearms and proxy metadata.
These builds have no baked map set. The PNG path and signature checks apply
only to declared maps. A geometry pass does not certify texture readiness.

## Limits

This targets the current flat indexed GLBs, three actor profiles and four room
layouts. It checks declared buffer ranges and references, scene origins,
reported bounds-to-pivot offsets, handedness, material references, separate
roof and kit files, and selected collision footprint samples. It does not
parse Blender scenes, recompute bounds from vertices, validate every index,
test normals, simulate physics or inspect visual quality. It uses the room
manifest's proxy declarations. It cannot prove those colliders exist in Studio.

Keep Claude's visual findings open until reviewed on corrected builds. Check
collar normals, arch orientation, lectern and vault attachments. After owner
approval for private Studio import, check facing, pivots, individual warning
tints, ramp traversal without jumping, rail blocking at retreat height, camera
clearance, spawn visibility, reset and two independent clients.

## Rebuilt pack comparison (historical wall coordinates)

On the subsequent local outputs, AshCantor v4 had 2,836 placed triangles
and VaultWarden v4 had 3,160. Both passed. The room count is the sum of
indexed triangles over each placed node in the room and roof GLBs. Every
placement must also match its individual kit module's triangle count.

| Local room | Room + roof | One copy of each kit module | Manifest estimate |
|---|---:|---:|---:|
| Muted Nave v4 | 2,552 + 252 = 2,804 | 656 | 9,380 |
| Reliquary Span v3 | 1,968 + 180 = 2,148 | 516 | 6,664 |

Use the room plus roof total against the 18,000 cap. The estimate uses
planned module weights. A module count match cannot prove identical topology.
All 16 synthetic mutations of the four rebuilt manifests were rejected,
including unknown module IDs. No imports or renderer performance tests.

## Current room checks after wall and gallery revisions

The revised walls sit inside the visual bounds. Older packs can fail this
new placement gate. Use the matching outputs below. Pass each room manifest
to both commands above. Choir and Well omit the files index, so the tool
reads exports/<assetId>.blend, exports/<assetId>.glb and the separate
exports/<assetId>_roof.glb. These checks cover assembled exports only for
those two rooms. No per-piece kit verification is claimed there.

| Local folder | Placed triangles including roof | Sampled checks |
|---|---:|---|
| muted_nave_v6 | 2852 / 18000 | Interior walls, cover, north ramp and dais |
| reliquary_span_v5 | 2196 / 18000 | Interior walls, crossing and bridge rails |
| hollow_choir_v3 | 2908 / 18000 | Gallery surface at spawn and retreat, ramp direction, edge guards, wall orientation |
| sentinel_well_v2 | 1620 / 20000 | Interior walls, four pillars and boss start |

All four plus the two v4 actors passed. The earlier hollow_choir_v2 failed
at the west gallery. All 32 synthetic mutations across six manifests were
rejected. Collision samples use declared proxies. In Studio, verify continuous
support on both gallery approaches and backsteps, each wall seam, dash
clearance, line of sight and real player collision before accepting the rooms.

## Spawn clearance

The room gate also checks 18 positions from #101 and #104 against the actual
manifest proxies. The snapshot covers 13 enemy starts, four Floor 2 fallbacks
and the Nave entrance. Update clearance.py when either fixture moves slots.
Require three studs of flat support in each direction and a three-stud
horizontal gap from blockers in the first six studs above the feet. Rotated
wall boxes are checked in local coordinates. Treat ramp volumes as blockers
for spawn purposes. All 18 passed on the current room folders. Each of four
extra synthetic room blockers was rejected (36 mutations total).

The exit and retreat endpoints are movement targets, outside this spawn
gate. The Nave exit is 2.9 studs from the north wall. The two 10-stud Cantor
retreats on each floor leave 1.8 studs on Span and 2 on Choir. Test those
with actual body extents, steering and dash collision in Studio.

## Floor 3 jump regression and Sentinel rig

The earlier six-pack results above predate [Claude’s player movement
test](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8148189659).
**Hold Reliquary Span v5** from #106 at 150f43e. Its eight 4.5-stud collision
rails pass the old walk and spawn checks but allow a normal jump into the
shaft. The [floor proposal](../../docs/MILESTONE_1_FLOOR_VARIATIONS.md)
calls for a visual shaft only. The new screen requires each edge proxy to
begin at or below floor height and extend above the observed 7-stud jump.
This is a minimum regression check. It does not determine the final height.
After a corrected export passes, jump and dodge at every edge, seam and
corner in Studio. Verify camera and hit queries still work across the span.

Hollow Sentinel v2 passed the nine-part hip-crouch rig check at 2,896 triangles
against the proposed 8,000 cap. Its bar and warning glow attach to the source
left arm, which turns to the game right. Alternate rigs need review. Test
actual kneeling, weapon motion and tint in Studio. With this revision the
three actor packs and Nave, Choir and Well pass, with 32 rejected manifest
mutations across those six packs. Use pack.py to see the separate Span hold.

### Corrected Span v6

For #106 f7f09c9 use reliquary_span_v6. The exported proxies span Y 0–24
on all eight edges. The checker accepts v6 and still rejects v5. Rechecking
the seven current packs passed with 39 rejected synthetic mutations.
[Claude's Studio repeat](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8148922306)
recorded no exits in six targeted and 45 random jump-dodges on anchored
collision copies. Retain the check when binding the final room. Enemy
retreats, physical devices and two real clients still need testing.
