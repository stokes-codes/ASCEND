# ART-04 (Wave 3B) - Floor 4: Hollow Choir Modular Kit

> **STATUS: EXECUTABLE BLENDER PYTHON - UNTESTED IN BLENDER.** No `.blend`/`.glb`/renders generated or claimed.
> Provisional; nothing here is wired into the game. No uploads without Joshua's approval.

- **Branch:** `feature/gemini-blender-art04-hollow-choir` (base `main` @ `71ddd7d`)
- **Files:** `assets/blender/gemini/hollow_choir_kit.py`, `validate_hollow_choir.py`, this doc (zero overlap with other PRs).
- **Spec source:** PR #94 `FLOORS_2_5_ENVIRONMENT.md` Floor 4; lessons from Claude `8142026400` / Astra C25.

## Layout
| Constraint | Target | Kit value |
|---|---|---|
| Well | ~84-stud circle | 84-stud round center floor, 16 perimeter wall bays (south bay open for gate) |
| Galleries | 2, +3 studs | East/West, 18x40, walking surface `#48454C`, basalt `#26222F` sides |
| Ramps | 12 wide | 4 true wedge ramps (12x12, 3 rise, no vertical step) |
| Cover | 4 squat stones | 2.2 studs high, staggered on an 8-16 stud ring; center (r < 8) stays open |
| Pipes | sealed, tall | 5 asymmetric stone pipe groups (LoreProps, visual only) |
| Rails | thin gold | 1.4 studs visual; 4 invisible 4.5-stud edge proxies on gallery open edges |
| Hazards | none | no pits, no fall damage |
| Roof | Z >= 24 | `RoofVisual` rib exported separately (`_roof.glb`) |
| Budget | 18,000 tris, 10 MeshParts | 9 modules, ~6,920 planned tris |

Orientation: raw glTF `Roblox = (X, Z, -Y)`, zero room yaw; south entry at Roblox +Z. `CollisionProxies` are hidden in renders/viewport.

## Commands
```sh
python3 assets/blender/gemini/validate_hollow_choir.py
blender --background --factory-startup --python-exit-code 1 --python assets/blender/gemini/hollow_choir_kit.py -- \
  --out-dir /tmp/ascend-test/hollow_choir_v1 --seed 2026
```

## Open items
Not Blender-tested. Spawn/slot coordinates for the 2 Stalker + 2 Cantor + 1 Warden encounter are Claude/Astra's call; this kit only guarantees an open r<8 center and gallery sightlines. Galleries must not block the camera (fade near-side dressing is ART-02's runtime work).
