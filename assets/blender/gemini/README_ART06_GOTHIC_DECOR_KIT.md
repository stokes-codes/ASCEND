# ART-06 — Reusable Gothic Environment Decoration Kit

> **PROPOSED REUSABLE DECORATION KIT — NOT IMPORTED OR WIRED INTO RUNTIME.**
> Zero new gameplay hazards, zero baked PointLights, zero cloth simulation, and zero edits to `assets/blender/IMPORT_MANIFEST.json`.

## Contents
- `gothic_decor_kit.py` — Deterministic Blender 4.x/5.x (`bpy` + `bmesh`) generator (runs offline via `--print-manifest-json`).
- `validate_art06_gothic_decor_kit.py` — Offline AST & manifest validator (no Blender required).

## 1. Modules (7 Reusable Pieces — `780 / 2,210` Combined Planned Tris)

| Module ID | Size X×Y×Z (studs) | Planned / Budget Tris | Collision Proxy | Notes |
|---|---|---|---|---|
| `gothic_door` | 10.0 × 1.8 × 12.0 | 156 / 450 | `Proxy_GothicDoor` (`box`) | Fits `10×12` room south gates |
| `gothic_wall_lantern` | 1.4 × 1.8 × 3.2 | 120 / 280 | None (small wall prop) | Separate pure-white `LanternGlow` (`emission = 0.0`) |
| `gothic_pillar` | 3.0 × 3.0 × 18.0 | 124 / 320 | `Proxy_GothicPillar` (`box`) | Beveled octagonal shaft + 4 vertical ribs |
| `gothic_banner` | 3.2 × 0.4 × 9.0 | 120 / 260 | None (rigid visual) | Tattered banner on iron crossbar; zero cloth sim |
| `gothic_ruined_statue` | 3.6 × 3.6 × 9.5 | 128 / 520 | `Proxy_RuinedStatue` (`box`) | Austere headless sentinel plinth; no crown/boss motif |
| `gothic_floor_trim` | 12.0 × 1.0 × 0.16 | 48 / 120 | None (flush trim) | Low-profile border strip |
| `gothic_modular_stairs` | 8.0 × 8.0 × 4.0 | 84 / 260 | `Proxy_ModularStairs` (`wedge_north_up`) | Smooth 4-step rise toward `+Y` |

All collision proxies live in `CollisionProxies` with `hide_render = True`, `hide_viewport = True`, and are excluded from visual `.glb` exports.

## 2. Low-Cost Palette Variants & `LanternGlow` Tints
Palette swaps change only Principled BSDF colors (zero extra textures or draw calls):
- `sanctuary_slate` (default)
- `muted_nave_basalt`
- `hollow_choir_amethyst`

`LanternGlow` exports **pure white `#FFFFFF` untextured (`emission = 0.0`)** so Roblox multiplies cleanly by `Part.Color` (all resting options verified **>= 120 RGB distance** from hostile `tellGold` `#F5C542`):
- `sanctuaryAmethyst`: `#966EDC` (`200.8` RGB dist)
- `sanctuarySteel`: `#6A8A9E` (`176.8` RGB dist)
- `agedBronze`: `#8E7546` (`130.5` RGB dist)

## 3. Placement Examples
- **Sanctuary & Gate Entryways:** Pair `gothic_door` with flanking `gothic_wall_lantern` and `gothic_banner` pairs along outer wall pilasters (keep center combat lanes clear).
- **Floor 2–5 Side Alcoves:** Use `gothic_pillar` and `gothic_ruined_statue` outside main rush lanes (preserve Floor 5's `>= 18`-stud lanes and zero checkpoint shrine rule).
- **Floor Transitions & Dais Edges:** Snap `gothic_floor_trim` flush at `Z = 0.0` and pair `gothic_modular_stairs` with its `wedge_north_up` proxy (zero vertical snag lips).

## 4. Build & Validation Commands

Offline validator (no Blender needed):
```sh
python3 assets/blender/gemini/validate_art06_gothic_decor_kit.py
python3 assets/blender/gemini/gothic_decor_kit.py --print-manifest-json
```

Blender 4.x/5.x headless build:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/gothic_decor_kit.py -- \
  --out-dir /tmp/ascend-test/art06_v1 --seed 2026 --palette sanctuary_slate --only all
```

## 5. Verification Status
- **Verified offline:** `validate_art06_gothic_decor_kit.py`, `--print-manifest-json`, `check_art_manifest.py`, `check_place.py` (Rojo), `check_isolation.py`, `git diff --check`.
- **Not yet run:** Blender 5.3.1 exports/renders and Roblox Studio import/traversal checks. Zero Creator Hub uploads without Joshua's explicit approval.
