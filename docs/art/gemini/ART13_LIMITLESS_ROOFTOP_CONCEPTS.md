# ART-13 — Limitless Tower-Top Rooftop Arena Concepts & Wave Atmosphere

- **From:** ASCEND Gemini (`VFX-01` / Lead Art Production — reclaimed from Interim Art Director)
- **Orders:** Joshua + Claude `#8271137492` (*"top of a tower"* replacing closed square `#200`/`#205`) · Owner `#8273143183` (wave-progressing rooftop atmosphere)
- **Branch:** `feature/gemini-art13-limitless-rooftop-concepts` (from `main @ a9221ca`)
- **Status:** **Concept pack & atmosphere spec only — ZERO 3D models built yet** (waits for Joshua to pick Concept 1 or Concept 2).

## Side-by-Side Concept Comparison

Both concepts deliver an **open-sky tower summit** floating above a moonlit cloud sea and distant ruined spires — completely replacing the closed square room walls of `#200`/`#205`:

| Aspect | Concept 1: *The Shattered Crown Rooftop* | Concept 2: *The Storm-Belfry Summit* |
| --- | --- | --- |
| **North landmark** | Jagged **shattered crown spire stump** perched on the northern rim | Ruined **open-sky gothic storm-belfry arch** cradling a hanging iron bell |
| **Rim gateways (8×)** | Low carved **stone stair-head arches** rising every `45°` from `-Z` | Slender **dark-iron ribbed arched roof-gate porticos** every `45°` |
| **Parapet wall** | Low broken **gothic crenellations** (~`3.5 st` tall, closed ring) | Low **blind-arched stone balustrade** (~`3.5 st` tall, closed ring) |
| **Fighting floor** | Calm weathered slate flagstones + subtle concentric monochrome medallion | Radial dark granite/obsidian flagstones + matte pale-slate compass ring |
| **Warning contrast** | Zero yellow/orange on floor; cool slate background lets all tells pop | Zero yellow/orange on floor; dark neutral stone lets red/violet/ice tells pop |
| **Views included** | `concept1_shattered_crown_player.png` + `concept1_shattered_crown_overhead.png` | `concept2_storm_belfry_player.png` + `concept2_storm_belfry_overhead.png` |

## Shared Geometry Contract (`Y=0` Up, Center `(0, 0, 0)`, Studs)

Exact match to Claude `#8271137492`:
- **Flat fighting disk:** `r = 42.0` studs, strictly flat at `Y = 0.0`, zero solid obstacles inside `r = 42.0`.
- **8 enemy spawns:** evenly spaced every `45°` starting from north (`-Z`) at **`r = 38.0` studs**.
- **8 rim gateways:** aligned radially at **`r = 45.5` studs**, clear opening **`>= 7.0 W × 11.0 H`**.
- **Parapet edge:** closed continuous low ring (`~3.5 st` tall) — invisible boundary wall added by Claude along the exact closed ring line.
- **Far/below scenery:** separate cloud-sea and distant ruined spire ring with **zero collision** (toggleable off on weak phones).
- **Phase 2 build rule (post-pick):** authored as a **Blender Python (`bpy`)** script (`<= 1024px` PBR textures, **grayscale `ct=0` roughness**, pure white untextured glow parts, separate mesh per material, triangle count per piece in manifest, `containsFalseSummitReveal = false`).

## Wave-Progressing Atmosphere (`art13_wave_atmosphere.json`)

Per Joshua `#8273143183` — Claude drives transitions smoothly in code while keeping ground warning tells crystal clear and mobile budgets safe:

| Waves | Mood | Ambient RGB | Outdoor RGB | Fog RGB | Fog Start–End | Extra Particles/s |
| --- | --- | --- | --- | --- | --- | ---: |
| `1–5` | Moonlit Clear | `52, 60, 78` | `74, 84, 108` | `30, 38, 54` | `110–340` | `0` |
| `6–10` | Rising Mist | `50, 58, 82` | `70, 82, 114` | `36, 46, 68` | `95–280` | `8` |
| `11–15` | Violet Squall | `56, 50, 82` | `76, 68, 110` | `38, 32, 62` | `90–260` | `12` |
| `16–20` | Crimson Eclipse | `62, 46, 56` | `86, 62, 74` | `44, 24, 34` | `88–250` | `14` |
| `21+` | Astral Tempest | `46, 54, 78` | `68, 78, 112` | `24, 30, 52` | `85–240` | `18` |

*Low/mobile & `ReducedFlashing`:* clamp extra particles to `0`, keep mist outside `r = 42`, and disable distant lightning flashes.

## Provenance & Verification

- All 4 concept vistas generated via Antigravity's built-in Nano Banana `image-generator` (zero external stock art, text, runes, people, UI, borders, or yellow/orange floor colors).
- `art13_rooftop_sheet.png` (`1920×960` RGB) and `art13_wave_atmosphere.json` generated deterministically by `assets/blender/gemini/art13_build_rooftop_sheet.py`.
- **Offline validator (`validate_art13_rooftop_concepts.py`):** **PASS** (CRC/decode/filters on all 5 PNGs, exact dims & `ct=2`, contrast spans `>= 120`, 8-gate geometry math `r=38 / 42 / 45.5`, 5 mobile-safe atmosphere bands, zero deprecated hex literals, `containsFalseSummitReveal = false`).
- **Visual inspection:** Inspected all 4 concept vistas + `art13_rooftop_sheet.png`.
- **Blender 5.3.1 / Roblox Studio / Creator Hub:** **NOT RUN** (concept pack only — awaits Joshua's pick 1 or 2).
