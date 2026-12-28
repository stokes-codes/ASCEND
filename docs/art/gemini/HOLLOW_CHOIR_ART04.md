# ART-04 (Wave 3B) - Floor 4: Hollow Choir Modular Kit & Look-Dev Pass (v2)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON - NOT YET BUILT/RENDERED IN BLENDER.**
> Blender is not installed on this Mac. Pure-Python AST, Floor 1 budget, PNG-texture, tell-gold
> contrast, lights-before-save, and exact 36-proxy checks pass locally. No `.blend`/`.glb`/renders
> claimed here — ready for Claude's Blender build on PR `#112`.

- **Branch:** `feature/gemini-blender-art04-hollow-choir` (PR `#112`, draft)
- **Files:** `assets/blender/gemini/hollow_choir_kit.py`, `validate_hollow_choir.py`, this doc.
- **Untouched:** ALL 36 `COLLISION_PROXIES` (verified `0/36` Studio escapes), `ROOM_BOUNDS`, `PROVISIONAL_MARKERS`, and `src/server/Art/LightingPresets.luau`.

## Distinctive Floor 4 Look-Dev
1. **Surfaces (`10/12` packed 256×256 original PBR PNGs, zero downloads):** `choir_rotunda_floor` (ashlar stone disc, galleries, and matching wedge ramps — matte `0.78–0.98`, `#48454C` mean), `choir_obsidian_wall`, brushed `organ_pewter_pipe` (`metallic = 0.78`), `choir_carved_stone`, and `choir_forged_iron` (`metallic = 0.84`).
2. **Bespoke vs reused (`10/10` cap, zero floating/inside-out pieces):**
   - **NEW #10 `choir_north_grand_organ`:** replaces `WallBay_04` with 9 towering octagonal pewter organ pipes ascending in a gothic V-crown (`Z = 4.0..22.8`), stepped windchest plinth w/ dimmed `#8F62C8` uplight grate (`emission = 1.65`), iron clamps anchored into wall backing, flanking warm `#C85620` sconces & wall-bracketed violet acoustic drapes.
   - **Upgraded 9 core modules:** 5 octagonal pewter `PipeGroup` clusters w/ dimmed uplight slits, matching `choir_rotunda_floor` ramps & gallery caps, iron-banded choir stones, closed `Z = 24` south gate, wall sconces, and double-tier `RoofVisual` ribs.
3. **Brighter Floor 1 lighting saved in `.blend` (`1/1` shadowed + `4/4` unshadowed):** world bg `1.9` (`#171424`); `GrandOrganUplightKey` shadowed `SpotLight` (`#DF8A4E`, `34,000`, **uplights grand organ from below**, mobile shadows OFF); `OrganVioletUnderwash` (`11,500`), `CenterRotundaFill` (`15,500`), `WestGalleryGlow` (`7,500`), `EastGalleryGlow` (`7,500`).
4. **Air & readability:** `8/12` mist/mote/ember emitters + guarded `FOG_GLOW`. All emissives stay `>= 120` RGB distance from `tellGold` `#F5C542` (`#8F62C8 = 195.4`, `#C85620 = 124.5`).

## Budgets
| Item | Limit | Hollow Choir v2 |
|---|---|---|
| Unique modules | `<= 10` | `10` |
| Instances (est. split parts) | `~280` | `41` (`~132` split est.) |
| Total tris | `<= 18,000` | `6,220` exact computed |
| Lights / emitters / textures | `1+4` / `<=12` / `<=12` | `1+4` / `8` / `10` |

```sh
python3 assets/blender/gemini/validate_hollow_choir.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/hollow_choir_kit.py -- \
  --out-dir /tmp/ascend-test/hollow_choir_v2 --seed 2026 --render --export-fbx
```
