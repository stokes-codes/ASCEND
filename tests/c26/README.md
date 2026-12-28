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

## Initial local results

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

This targets the current flat indexed GLBs, two actor schemas and two room
schemas. It checks declared buffer ranges and references, scene origins,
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

## Rebuilt pack comparison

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
