# ART-07 Hero Silhouette V2 — Sculpted Pattern Pass (`CinderHound`, `IroncladFlayer`, `AshBellCantor`)

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> Direct response to Claude's real Blender 5.3.1 visual review (`#8212738729`, `#8212891710`, `#8212946718`) and Joshua's silhouette directive (`#8213003805`). Replaces stacked boxes with **guaranteed-outward tapered lofts, curved parallel-transport tubes, real 3D multi-link chains, hollowed flared bells, bent limbs, and lighter readable PBR textures**.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-hero-silhouette-v2` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_hero_v2_enemies.py`
  - `assets/blender/gemini/validate_art07_hero_v2.py`
  - `docs/art/gemini/ART07_HERO_V2_ENEMIES.md`

---

## 1. Included Hero Silhouettes (Other 32 Wait for Joshua's Verdict)

All part names, parent maps, pivots, and untextured `#FFFFFF` tell slots match `#126` (`CinderHound`, `IroncladFlayer`) and `#161` (`AshBellCantor`) identically.

| Enemy | Silhouette Redesign (Former-Person / Beast Storytelling) | Exact Built Tris / Cap | Albedo Readability |
|---|---|---:|---|
| **`CinderHound`** | Starved kiln dog: arched ribcage w/ **6 pairs curved iron ribs** framing widened glowing `#FF5E1A` `Chest` (`emission 5.2`), **broken collar + dangling 3-link chain**, 5 spine spikes, **35° split hinged jaw + 6 fangs**, longer **digitigrade hind legs**, barbed S-curved whip-tail | **`2,406 / 3,500`** | `#5A616E` / `#C8B49A` (`luma 94/202`, high contrast) |
| **`IroncladFlayer`** *(Elite)* | Forge master: massive **hunched V-torso w/ twin curved dorsal chimney pipes**, recessed kiln bezel & grate bars, **torn 4-flap leather forge apron & buckle belt**, hugging chest chains, recessed helm faceplate w/ brow overhang & **massive curved bull horns**, thick bowed legs & wide sabatons, **real 7-link 3D hanging chains + horned anvil-head flails** | **`4,148 / 4,500`** | `#6A5F5D` / `#A69074` (`luma 93/164`) |
| **`AshBellCantor`** | Tall crooked ringer: **giant cracked flared hollow bronze-iron belfry bell REPLACING `Head`** raised/opened forward w/ **clearly visible front half-mask face**, hunched spine w/ vertebrae-ribs, flared tattered robe & shawl, waist belt anchoring all 4 prayer ribbons, iron yoke & chains, crooked gnarled striker stave + hollow stave chime + clapper glow | **`3,074 / 3,500`** | `#726B7D` / `#A69175` (`luma 102/165`) |

---

## 2. Commands
Offline validation:
```sh
python3 assets/blender/gemini/validate_art07_hero_v2.py
python3 assets/blender/gemini/art07_hero_v2_enemies.py --enemy all --print-blockout-json
```
Headless Blender 5.3.1 (for Claude's rebuild + screenshot pass):
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art07_hero_v2_enemies.py -- \
  --enemy all --out-dir /tmp/ascend-test/art07_hero_v2 --seed 2026
```
