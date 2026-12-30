# ART-07 V2 Group 5 — Fallen Kingdom (F76–F100) Seven Sculpted Monsters

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — VERIFIED OFFLINE, PENDING REAL BLENDER 5.3.1 REVIEW.**
> **Completes 35/35 F6–F100 V2 sculpted monsters!** Applies all approved lessons from `#183`/`#185`/`#187`: zero pointed hoods, 7 distinct non-barrel torsos, **`14/14` arms solidly socketed (`<= -0.15` inside torso) + flared cuffs & clenched gauntlets**, pale ivory marble/bone plate + dark blued-iron/antique royal trim (`#5B6478` / `#C8B17C`–`#D2BC86`), `#B8D4FF` chests, **`containsFalseSummitReveal = false` strictly on all 7 enemies**, and 100% exact `#169`/`#170` part/parent/pivot contracts.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-v2-group5-fallen-kingdom` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_v2_group5_fallen_enemies.py`
  - `assets/blender/gemini/validate_art07_v2_group5_fallen.py`
  - `docs/art/gemini/ART07_V2_GROUP5_FALLEN_ENEMIES.md`

## Included Sculpted Silhouettes (7 Enemies — `<= 3,500` Tris, `reveal = false`)

| Enemy | Parts | Dims (`W×D×H`) | Exact Tris / Cap | Albedo Luma (`main / trim`) |
|---|---:|---|---:|---|
| **`OathbreakerKnight`** | `10` | `3.60×6.06×7.24` | **`1,492 / 3,500`** | `162 / 180` |
| **`DecreeHerald`** | `12` | `3.08×2.46×7.08` | **`1,360 / 3,500`** | `167 / 185` |
| **`CrownlessScout`** | `12` | `2.78×4.69×5.62` | **`1,584 / 3,500`** | `151 / 101` |
| **`ThroneWarden`** | `11` | `5.09×2.66×7.82` | **`1,228 / 3,500`** | `156 / 179` |
| **`BannerSquire`** | `10` | `4.80×2.57×6.51` | **`1,482 / 3,500`** | `164 / 108` |
| **`CenserSeneschal`** | `10` | `3.69×2.14×6.72` | **`1,384 / 3,500`** | `154 / 180` |
| **`RegentHollow`** *(Elite)* | `13` | `4.44×6.63×9.60` | **`1,372 / 3,500`** | `172 / 189` |

**Blender 5.3.1 look note fixes (`#8231292057`):**
1. Replaced blotchy trim noise with sleek low-noise brushed metal (`Metallic = 0.82`) + smooth lighter bevel edge highlights (`ed <= 0.17`).
2. Redesigned **`BannerSquire`** silhouette (exact `#169`/`#170` contracts preserved!) to read completely distinctly from `MortarBinder`: flared royal surcoat/tabard cuirass, **wide V-splayed sweeping winged swallowtail pennants** (`4.80W` vs `3.23W`), pointed heraldic sallet helm w/ sweeping plume, and low asymmetric arm pose (left low/forward at hip, right wide/low-outward).
