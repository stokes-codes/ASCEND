# ART-07 V2 Group 3 — Crimson Abyss (F26–F50) Seven Sculpted Monsters (V3 Polish)

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — V3 VERIFIED OFFLINE, PENDING REAL BLENDER 5.3.1 REVIEW.**
> Addresses all 3 fixes from Claude's `#8228696677` review:
> 1. **Solidly socketed arms + sculpted hands (`14/14`):** Every `LeftArm` / `RightArm` overlaps inside the torso X span (`-0.50` to `-0.94` studs, enforced in validator `<= -0.15`), plus a flared silvered-mirror cuff & clenched gauntlet/hand at every wrist.
> 2. **Zero shared barrel torsos + belt rings:** Distinct structural silhouettes across the roster — inverted-V fencer doublet, overlapping diamond shard-plates, corseted hourglass bodice + split cape, faceted hexagonal breastplate, **hollow open-ribbed glass-organ ribcage**, hunched breaker frame + asymmetric broken harness, and fluted imperial stole + shoulder wing-buttresses.
> 3. **Unmistakable glass/mirror + ONE strong crimson:** Deep ruby-crimson glass `main` (`#B61D39`–`#CC2141`, diagonal facet specular bands, `Metallic = 0.22`) paired with bright silvered-mirror `trim` (`#D2DCEB`–`#E6EEF8`, glossy low roughness `~32–96`, `Metallic = 0.60`) and strong crimson `#E31E4A` chest glows.
>
> Exact `#165`/`#166` part/parent/pivot contracts preserved, `<= 3,500` tris each, `0` inside-out, `0` degens, seamless `256×256` PBR PNGs.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-v2-group3-crimson-abyss` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_v2_group3_crimson_enemies.py`
  - `assets/blender/gemini/validate_art07_v2_group3_crimson.py`
  - `docs/art/gemini/ART07_V2_GROUP3_CRIMSON_ENEMIES.md`

## Included Sculpted Silhouettes (V3 — 7 Enemies)

| Enemy | Unique Torso / Head Build | Arm Socket (`L / R`) | Exact Tris / Cap | Albedo Luma (`main / trim`) |
|---|---|---:|---:|---|
| **`MirrorDuelist`** | Inverted-V doublet + peplum tails; Venetian half-mask + basket rapier | `-0.55 / -0.58` | **`1,294 / 3,500`** | `72 / 219` |
| **`ShardLancer`** | Overlapping diamond shard-plates; split-prism crown helm | `-0.89 / -0.79` | **`1,548 / 3,500`** | `68 / 223` |
| **`CrimsonVeil`** | Corseted hourglass + split cape; mourning dish-hat + fringe | `-0.57 / -0.61` | **`1,732 / 3,500`** | `74 / 218` |
| **`PrismAegis`** | Faceted hexagonal breastplate + lames; casket visor helm | `-0.91 / -0.91` | **`1,598 / 3,500`** | `66 / 220` |
| **`EchoCantor`** | Hollow open-ribbed glass-organ ribcage; tuning-fork head | `-0.50 / -0.50` | **`1,408 / 3,500`** | `70 / 225` |
| **`PaneShatterer`** | Hunched breaker frame + broken iron harness; glazier cage-visor | `-0.88 / -0.88` | **`1,706 / 3,500`** | `68 / 211` |
| **`GlassTribune`** *(Elite)* | Fluted imperial stole + wing-buttresses; sunburst diadem | `-0.94 / -0.92` | **`1,612 / 3,500`** | `72 / 225` |
