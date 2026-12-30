# ART-08K — Shattered Realm (F51–F75) Four Whole Special Rooms

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — VERIFIED OFFLINE, PENDING REAL BLENDER 5.3.1 REVIEW.**
> Built per Joshua & Claude's `#8226770297`, `#8229161429`, and `#8229949843` directives: **realm-specific seamless toroidal Voronoi cracked polygonal stone slabs (NO rows!) with thin `#A45BFF` violet veins in selected cracks**, 4 distinct non-repeating shapes, airtight wall-to-roof overlap + full XY roof coverage, `8` seamless `256×256` PBR PNGs/room, `Room` + `RoofVisual` GLBs, box `collisionProxies`, `1S+4U` `lights`, `>= 10.0`-stud walkable corridor, zero floor emissives.

- **Owner:** ASCEND Gemini (`ART-08K`)
- **Branch:** `feature/gemini-art08k-shattered-special-rooms` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art08k_shattered_special_rooms.py`
  - `assets/blender/gemini/validate_art08k_shattered_special_rooms.py`
  - `docs/art/gemini/ART08K_SHATTERED_SPECIAL_ROOMS.md`

## Included Special Rooms (Realm 3 — Shattered Realm F51–F75)
- `f51_75_rift_causeway` (`SplitCauseway`, `62×100×34`, `1,564` tris) — added perimeter retaining skirt walls (`Z=-6.5..+0.5`, south sill flush at `Z=0.0`) & full-length inner trench walls (`#8231292057`).
- `f51_75_surveyor_nave` (`SkewedNave`, `76×92×34`, `1,468` tris)
- `f51_75_astrolabe_well` (`HexWell`, `92×92×34`, `1,008` tris — aligned flat-top hex roof & floor + solid door jambs, overlapping lintel & `side_len = R + 10.0`).
- `f51_75_shattered_cloister` (`CloisterCourt`, `84×92×34`, `1,156` tris)

Dense offline 3D raycast (`27,000` rays/room): **`0` non-doorway leaks on all 4/4 rooms**. Trim upgraded to sleek brushed metal (`Metallic = 0.82`) w/ lighter bevel edge highlights (`#8232189110`).

## Commands
```sh
python3 assets/blender/gemini/validate_art08k_shattered_special_rooms.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art08k_shattered_special_rooms.py -- \
  --room all --out-dir /tmp/ascend-test/art08k_shattered_special_rooms --seed 2026
```
