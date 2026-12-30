# ART-08L — Fallen Kingdom (F76–F100) Four Whole Special Rooms

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — VERIFIED OFFLINE, PENDING REAL BLENDER 5.3.1 REVIEW.**
> Built per Joshua & Claude's `#8226770297`, `#8229161429`, and `#8229949843` directives: **realm-specific smooth pale fluted marble, almost NO joints, subtle warm architectural gold inlay (`#CAAA60` / `#CBB88A`)**, **`containsFalseSummitReveal = false` strictly on all 4 rooms**, 4 distinct non-repeating shapes, airtight wall-to-roof overlap + full XY roof coverage, `8` seamless `256×256` PBR PNGs/room, `Room` + `RoofVisual` GLBs, box `collisionProxies`, `1S+4U` `lights`, `>= 10.0`-stud walkable corridor, zero floor emissives.

- **Owner:** ASCEND Gemini (`ART-08L`)
- **Branch:** `feature/gemini-art08l-fallen-special-rooms` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art08l_fallen_special_rooms.py`
  - `assets/blender/gemini/validate_art08l_fallen_special_rooms.py`
  - `docs/art/gemini/ART08L_FALLEN_SPECIAL_ROOMS.md`

## Included Special Rooms (Realm 4 — Fallen Kingdom F76–F100)
- `f76_100_royal_processional` (`ProcessionalHall`, `64×102×36`, `2,040` tris)
- `f76_100_bell_tribunal` (`SteppedTribunal`, `80×94×36`, `1,112` tris)
- `f76_100_empty_sepulcher` (`OvalRotunda`, `88×76×36`, `2,192` tris — true elliptical 16-sided marble oval!)
- `f76_100_crownless_cloister` (`TwinWingCourt`, `88×92×36`, `1,428` tris)

**Blender 5.3.1 look note fixes (`#8231292057`, `#8232189110`):** reduced gold marble veins to sparse meandering veining (**`10.54%`** on `f76_100_royal_processional` vs `21.5%` previously, no horizontal stripe line), and upgraded room trim to sleek brushed metal (`Metallic = 0.82`) w/ lighter bevel edge highlights. Dense offline 3D raycast (`27,000` rays/room): **`0` non-doorway leaks on all 4/4 rooms**.

## Commands
```sh
python3 assets/blender/gemini/validate_art08l_fallen_special_rooms.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art08l_fallen_special_rooms.py -- \
  --room all --out-dir /tmp/ascend-test/art08l_fallen_special_rooms --seed 2026
```
