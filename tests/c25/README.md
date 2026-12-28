# C25 · Offline staging and floor checks

No production mapping. Run from repository root with Python 3 and Luau.

```sh
python3 -B tests/c25/check_stage.py
luau tests/c25/check.luau
luau-analyze --solver=new tests/c25/check.luau
luau-analyze --solver=old tests/c25/check.luau
luau-compile --null tests/c25/check.luau
```

## ART-03 handoff

Use disposable checkouts of #102 fc0690a and #103 b681af1 separately.
Each Python validator passes in isolation. Combined, validate_scripts.py
scans the literal in validate_muted_nave.py and incorrectly reports a removed
API. See [the handoff](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8141903875)
for exact Blender commands and ownership. With generated files only, run

```sh
python3 tests/c25/stage.py ash_cantor_v1/PROPOSED_IMPORT_MANIFEST.json
python3 tests/c25/stage.py muted_nave_v1/PROPOSED_ROOM_MANIFEST.json
```

A nonzero result holds the candidate. The read-only check inspects selected
metadata, including per-limb center minus pivot in Roblox axes, budget totals,
roof grouping and the #101 draft markers. It cannot authenticate measurements
or inspect geometry. Do not change a manifest to make a mismatch disappear.

Expect #103 to fail registration. Its Blender Y -39 becomes Roblox Z +39
for NorthDais. #101 places the dais at negative Z. A rotation also affects
east cover and the slot positions differ independently. Agree on one transform
and marker set with Claude and ART-02. Verify the stepped approach against
walkable collision. Floor and wall proxies alone do not cover ramp, dais,
column or pews. Inspect roof membership after GLB export. Keep server collision
separate from visual meshes. No model imports or runtime changes in this PR.

Claude should capture Blender build and log, measured per-part triangles,
material slots, bounds, feet, weld offsets, texture paths and side/top renders.
In a private Studio copy check unit scale, facing, poses, spawn clearance,
camera fade and tell sightlines before sign-off. Nothing here establishes
Blender execution or Studio results.

## Proposed upper rooms

Reuse tests/solo/Catalog and its wave deadline. Coordinates are feet in
studs with +Y up. The harness assumes Floor 2 has already cleared. Exit resets
that synthetic precondition. Each simulated session owns its local IDs.

- Floor 3 uses a 72 × 72 cross with 24-wide bridges, two opposite Cantors
  and one central Warden. Allow space for the slam circle and evasive movement.
- Floor 4 uses an 84-diameter well. Two Stalkers precede two Cantors on
  3-stud galleries and one Warden. Test the early clear and overlapping timer.
- Floor 5 uses a 90 × 90 square with a circular focal area. Keep four pillars
  outside the planned rush lanes. The solo temporary Sentinel ends the fixture.

For #100 cd4985f Claude owns floor-scaled Warden initialization, directional
guard, Cantor hazards and the Sentinel's separate unscaled constructor and
health transitions. Check kneel immunity and locked directions with gameplay
review. This fixture tests slots, stale timers, fallback, cleanup and order
only. Studio still needs actual movement, gallery ramps, bridge edges, pillar
clearance, two-client isolation and departure during casts. No progression
writes, balance decisions or authorization to activate.

## Before Blender

In the respective isolated generator checkouts run these Python commands.
Use the resulting JSON files as inputs to the third command in this branch.

```sh
python3 assets/blender/gemini/generate_ash_cantor.py --print-blockout-json > actor.json
python3 assets/blender/gemini/muted_nave_kit.py --print-layout-json > room.json
python3 -B tests/c25/compare_plans.py actor.json room.json
```

At #102 fc0690a and #103 b681af1 expect a hold. A 180-degree yaw puts
the focus on the game's left and the east column on the west. The wave B
Stalker lands at (12, 0, -18) instead of (-8, 2, -35). Agree on the room
transform independently of the enemy facing. The table uses exact proposed
anchors in #101, in slot order, and compares cover footprints in XZ only.
It does not measure physical overlap. The generated room gate assumes the
final exported coordinates already match #101 without another rotation.

Claude confirmed whole-part tinting. Require separate LeftForearm and
RightForearm parts under their corresponding source arms for this draft.
Other naming needs explicit mapping review. A material slot alone cannot
isolate a warning color. Verify tint, casting hand and facing in Studio.

C26 proposes twelve solid rail proxies, 4 studs high and 1 stud thick,
along the outside of the Floor 3 cross. The test samples both axes, exposed
edges, bridge mouths and 10-stud outward retreats from ±22. These are proposed
dimensions only. Claude and ART-02 should verify server ray height, query
filters, corner clearance, camera and traversal in Studio.

### Floor 4 registration with #112 at 77d2a00

Reserve three studs on every side of each proposed spawn center. The previous
east Stalker at (6,0,12) had only 1.4 studs to the southeast stone along X.
The previous Cantors at X ±24 stood on the inner gallery edges. Use (±5,0,17)
and (±28,3,0) respectively for this rehearsal. The Warden stays at (0,0,-12).
The footprint test uses the four stone boxes and excludes ramp and gallery
edges. It does not establish live player spacing or wall continuity. Verify
in Studio after collision proxy orientation and ramp joins are reviewed.

### Floor 4 traversal handoff

The future adapter must provide AshCantor Body.hasFloor(from, to) from
[#100 bbe32ae](https://github.com/stokes-codes/ASCEND/pull/100). The hook is
optional for flat rooms. On both galleries, check support along the path
at the current walkable height. Return false for an unsupported drop even
when the lower well floor is directly below. Return true for a connected
walkable ramp in either direction. Keep the inner edge open for bolts.

In Studio, put the player in the center and each Cantor at X ±28, Y 3.
Verify it stops before the inner edge at |X| 24, stays supported during
a backstep, and traverses each ramp without jumping. Check the boundary
between the ramp and platform in both directions. A floor check cannot
repair a wall collision gap or a reversed visual ramp. The 2-stud lookahead
is provisional. Separately check the #111 Stalker activation rule against a
stationary player and after movement or parry. Do not apply it to Cantors.
