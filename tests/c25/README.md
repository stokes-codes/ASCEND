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
