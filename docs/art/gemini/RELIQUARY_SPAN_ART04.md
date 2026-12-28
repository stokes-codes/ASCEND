# ART-04 (Wave 2B) — Floor 3: Reliquary Span Modular Gothic Kit & Look-Dev Pass (v2)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — NOT YET BUILT/RENDERED IN BLENDER.**
> Blender is not installed on this Mac. Pure-Python AST, Floor 1 budget, PNG-texture, tell-gold
> contrast, lights-before-save, and exact 22-proxy checks pass locally. No `.blend`, `.glb`, `.fbx`,
> or PNG renders have been generated or claimed here — ready for Claude's Blender build on PR `#106`.

- **Owner:** ASCEND Gemini (`ART-04`)
- **Branch:** `feature/gemini-blender-art04-reliquary-span` (PR `#106`, draft)
- **Isolated paths:** `assets/blender/gemini/reliquary_span_kit.py`, `assets/blender/gemini/validate_reliquary_span.py`, `docs/art/gemini/RELIQUARY_SPAN_ART04.md`
- **Untouched:** ALL 22 `COLLISION_PROXIES` (incl. 8 × `24.0`-stud `Proxy_BridgeEdge_*` walls, verified `0/51` Studio escapes), `PROVISIONAL_MARKERS`, `ROOM_BOUNDS`, and `src/server/Art/LightingPresets.luau`.

---

## 1. Distinctive Floor 3 Look-Dev (Matched to Approved Floor 2 Bar)

1. **Surfaces (`10/12` packed 256×256 original PBR PNGs, zero downloads):**
   - `bridge_paver_slate` (elongated `6×3` running-bond dressed pavers, wide dark mortar, diagonal hairline cracks, bevel highlights & edge soot; `uv_scale = 5.5`, matte roughness `0.78–0.98`)
   - `chasm_basalt_masonry` (dark indigo-basalt viaduct stone w/ damp lower mist staining)
   - `ossuary_violet_stone` (fluted weathered `#5C4A6E` limestone trim)
   - `forged_iron_reliquary` (hammered iron, `metallic = 0.84`)
   - `tarnished_bronze_trim` (aged bronze-gold `#9E7B42`, `metallic = 0.72`)
2. **Bespoke vs reused modules (`12/12` cap, zero floating/inside-out pieces):**
   - **New bespoke #11 (`span_north_shrine_focal`):** replaces generic `NorthEndArch` with stepped buttress towers, iron portcullis grille, recessed dimmed `#B8491C` ember crack segments (`emission = 1.6`, NO glowing "T"), low `#4B7AA8` cold chasm vent, bronze apex finial, and wall-anchored indigo bannerettes.
   - **New bespoke #12 (`span_hanging_ossuary_brazier`):** 8 grounded curb stanchions reaching **outward** over the chasm with diagonal braces, overlapping iron chain links (`0.12`-stud overlap), and ribbed `#C85620` censer cages.
   - **Upgraded 10 core modules:** piers & girders extend cleanly down to `Z = -6.0`, cold `#4B7AA8` under-lip glow strips, tarnished-bronze dais crossing medallion, iron-banded biers/posts/gates, double-tier molded `RoofVisual` cross vaults (`Z = 24..28`).
3. **Brighter Floor 1 Lighting Saved in `.blend` (`1/1` shadowed + `4/4` unshadowed):**
   - **World bg:** `#141928` at strength **`1.9`** (matching Joshua's brighter Floor 2 choice).
   - **Hero shadowed `SpotLight` (`NorthShrineKey`, `#DFA064`, `32,000`, mobile shadows OFF):** warm focal key illuminating the north reliquary shrine portal.
   - **4 unshadowed `PointLight`s:** `ChasmUnderglow_North` (`#5A8EC4`, `11,000`), `ChasmUnderglow_South` (`#5A8EC4`, `9,500`), `CentralDaisFill` (`#8E98BC`, `13,500`), `NorthShrineBraziers` (`#C86228`, `9,000`).
4. **Air & soft glow:** `8/12` lightweight emitter specs (4 cold chasm mist plumes + 4 north brazier embers, halved on mobile) + guarded `FOG_GLOW` compositor bloom. All emissives maintain `>= 120` RGB distance from `tellGold` `#F5C542` (`#4B7AA8 = 211.9`, `#C85620 = 124.5`, `#B8491C = 140.4`).

---

## 2. Floor 1 Budget Summary

| Budget Item | Floor 1 Limit | Reliquary Span v2 | Status |
|---|---|---|---|
| Unique modular MeshParts | `<= 12` | `12` | At cap |
| Placed instances (est. material-split parts) | `~280` | `47` (`~137` split est.) | Well under cap |
| Total room triangles | `<= 18,000` | `5,736` exact computed | Well under cap |
| Shadowed / unshadowed lights | `1` / `4` | `1` / `4` | At cap |
| Particle emitters / textures | `<= 12` / `<= 12` | `8` / `10` | Under cap |
| Collision proxies | Exact Studio `0/51` set | `22` untouched (8 × `24`-stud rails) | Identical |

---

## 3. Verification Commands

```sh
python3 assets/blender/gemini/validate_reliquary_span.py
python3 assets/blender/gemini/reliquary_span_kit.py --print-layout-json

blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/reliquary_span_kit.py -- \
  --out-dir /tmp/ascend-test/reliquary_span_v2 --seed 2026 --render --export-fbx
```
