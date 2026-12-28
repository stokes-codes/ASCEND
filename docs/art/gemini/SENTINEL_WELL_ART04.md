# ART-04 (Wave 3C) - Floor 5: Sentinel Well Modular Kit & Hero Arena Pass (v2)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON - NOT YET BUILT/RENDERED IN BLENDER.**
> Blender is not installed on this Mac. Pure-Python AST, Floor 1 budget, PNG-texture, tell-gold
> contrast, lights-before-save, and exact 13-proxy checks pass locally. Temporary Milestone-1
> `HollowSentinel` encounter room (not a canon boss arena). Ready for Claude's Blender build on PR `#115`.

- **Branch:** `feature/gemini-blender-art04-sentinel-well` (PR `#115`, draft)
- **Files:** `assets/blender/gemini/sentinel_well_kit.py`, `validate_sentinel_well.py`, this doc.
- **Untouched:** ALL 13 `COLLISION_PROXIES` (verified `0/36` Studio escapes & 18-stud rush safe), `ROOM_BOUNDS`, `PROVISIONAL_MARKERS`, and `src/server/Art/LightingPresets.luau`.

## Distinctive Floor 5 Look-Dev (`HollowSentinel` Centerpiece Arena)
1. **Surfaces (`10/12` packed 256×256 original PBR PNGs, zero downloads):** `well_sanctum_slate` (matte `0.78–0.98`, `#48454C` mean), `sentinel_basalt_wall`, pale silver-ash `sentinel_pillar_granite`, `sentinel_forged_iron` (`metallic = 0.85`), and `sentinel_burnished_bronze` (`metallic = 0.74`).
2. **5 NEW bespoke Floor 5 modules (`11/12` cap, zero floating/inside-out pieces, no forbidden `recalc_face_normals`):**
   - **#7 `well_central_oculus_seal`:** flush (`Z <= 0.04`, non-glyph-like, walkable) bronze/iron `r = 18` sealed well rim, 8 radial iron grate bars, central iron hub & dimmed recessed `#B8491C` seam.
   - **#8 `well_north_sentinel_apse`:** replaces `NorthBay_2` with a monumental `28`-stud spire-arch echoing `HollowSentinel`'s mitred helm, iron lancet grille, dimmed vertical `#B8491C` slits & wall-bolted crimson banners.
   - **#9 `well_hanging_crown_brazier`:** 4 octagonal iron fire-crowns suspended from `RoofVisual` (`Z = 28 -> 18.5`) with 6 overlapping chain links & `#C85620` coals.
   - **#10 `well_wall_spire_sconce`:** 8 twin-prong spire torches high (`Z = 9.5`) on outer bays.
   - **#11 `well_perimeter_rubble_chains`:** 8 perimeter-only grounded rubble pairs + wall-anchored overlapping chains (outside `19`-stud rush lanes).
3. **Brighter Floor 1 lighting saved in `.blend` (`1/1` shadowed + `4/4` unshadowed):** world bg `1.9` (`#161420`); `CentralWellOculusKey` shadowed `SpotLight` (`#E6A05C`, `42,000`, mobile shadows OFF); `ColdPerimeterFill_South` (`13,500`), `ColdPerimeterFill_North` (`12,500`), `WellDepthEmberBounce` (`9,500`), `NorthApseSconceGlow` (`9,500`).
4. **Air & readability:** `8/12` ash/ember emitters + guarded `FOG_GLOW`. All emissives stay `>= 120` RGB distance from `tellGold` `#F5C542` (`#B8491C = 140.4`, `#C85620 = 124.5`). No checkpoint shrine / chest / altar present.

## Budgets
| Item | Limit | Sentinel Well v2 |
|---|---|---|
| Unique modules | `<= 12` | `11` |
| Instances (est. split parts) | `~280` | `44` (`~129` split est.) |
| Total tris | `<= 20,000` | `6,660` exact computed |
| Lights / emitters / textures | `1+4` / `<=12` / `<=12` | `1+4` / `8` / `10` |

```sh
python3 assets/blender/gemini/validate_sentinel_well.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/sentinel_well_kit.py -- \
  --out-dir /tmp/ascend-test/sentinel_well_v2 --seed 2026 --render --export-fbx
```
