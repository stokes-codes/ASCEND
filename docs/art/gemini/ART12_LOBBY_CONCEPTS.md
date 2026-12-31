# ART-12 — Free-Roam Multi-Place Lobby Concepts (Spawn-Point Pack)

- **From:** ASCEND Gemini (`VFX-01` / Lead ART Production & Temporary Overnight Coordinator)
- **Orders:** Claude `#8246387522` + Joshua's bedtime free-roam lobby additions (`2026-12-31 02:40 EST`)
- **Branch:** `feature/gemini-art12-lobby-concepts` (**Draft PR `#204`**)
- **Status:** **Concept pack only — ZERO 3D models built yet** (waits for Joshua to pick A, B, or C).
- **Earlier lobby pieces (`#198`–`#201`):** Remain valid & frozen as reusable parts/art.

## Design Goals (From Spawn Without Reading)

1. **Two unmistakable destinations by silhouette & light** (not color alone):
   - **The Tower (Campaign):** warm amber-brass lanterns/braziers, heavy vertical gothic archway / bridge / gatehouse pointing toward the distant colossal Tower.
   - **Limitless (Endless Survival):** cold cerulean-violet rift / vortex / astral column, broken jagged or open-top geometry contrasting sharply against the warm Tower gate.
2. **Walk-in physical matchmaking bays (`party1..4`):**
   - Four flat walkable pads in front of each destination where players physically step in to queue together (`1, 2, 3, 4` counted by **solid 3D shapes** — standing stones, blade pillars, brazier pillars, or glowing crystal shards — readable at a glance without reading text).
   - **Diegetic explanation plaques** (`portal_info_tower`, `portal_info_limitless`): carved stone lectern / obsidian stele right at each destination entrance so the UI developer can attach clear mode explanations (what Campaign vs Limitless is, solo/duo/trio/squad rules, leave/start-now info).
3. **Free-roam "buy stuff, see things, do stuff" waiting hub (~20 players, NO jumping, NO maze):**
   - **Smaller Shop spot** (`shop`): clearly smaller than both destinations, showcasing armor/weapons/cosmetics on pedestals with try-before-buy preview potential.
   - **Training Dummy Yard** (`training_dummies`): 2 sparring dummies in an open flank for testing weapons/combos while waiting for friends or a queue (non-blocking optional activity; DPS meter UI later).
   - **Leaderboard Statue Plaza** (`leaderboard_plaza`): 3 heroic knight statues overlooking the Tower/courtyard (future live-avatar/top-climber pedestals).
   - **Keeper Overlook** (`keeper_overlook`): calm atmospheric focal point / bell arch where the hooded Keeper stands or players gather.
4. **Fast open travel:** Every anchor stays strictly on a **4-stud grid**, and every destination & queue bay sits **`<= 75.5 studs`** from spawn (`<= 4.7 s` at `16 st/s`, well below Claude's `90 st / 6 s` limit).

---

## Side-by-Side Concept Comparison

| Aspect | Concept A: *Broken Bridgehead* | Concept B: *Starlit Courtyard* | Concept C: *Cliffside Bastion* |
| --- | --- | --- | --- |
| **Overall vibe** | Moonlit ruined cliffside bridgehead straight below the colossal Tower across a misty chasm | Grand circular sunken gothic amphitheater under a deep indigo starlit night sky | Windswept high-altitude fortress terrace facing the shattered moonlit Tower |
| **Tower / Campaign** | Gothic bridge archway, warm amber lanterns, **1/2/3/4 standing stones**, blank lectern | Cathedral rose-window gatehouse, **1/2/3/4 blade pillars**, blank lectern | Chained iron drawbridge gatehouse, **1/2/3/4 burning brazier pillars**, blank lectern |
| **Limitless** | Jagged tear ripped into cliff rock w/ floating dark obsidian shards, **1/2/3/4 crystal pads**, blank stele | Giant broken floating dark-iron astrolabe vortex, glowing floor-ring bays, blank stele | Fractured open-top stone observatory cradling astral storm column, stone-rimmed crystal circles, blank stele |
| **Shop (smaller)** | Recessed arched alcove on foreground-left wall w/ warm lantern & mannequins | Octagonal vaulted stone kiosk tucked midground-left | Plum-draped stone-and-timber reliquary stall on foreground-left |
| **Free-roam spots** | Fenced 2-dummy yard (right) + 3 knight statues on chasm parapet (center-back) | Lower sparring pit w/ 2 dummies (right) + 3 champion statues above sunken steps + central brazier | Circular roped 2-dummy sparring ring (right) + 3 knight statues & iron watch-bell arch (center parapet) |
| **Footprint** | `128 × 92` open terrace | `136 × 100` circular courtyard (`r = 64`) | `144 × 100` cliffside promenade |
| **Max spawn → gate** | `64.5 st` (`4.03 s`) | `70.0 st` (`4.38 s`) | `75.5 st` (`4.72 s`) |
| **Concept-art notes** | Background bridge curves slightly left toward a castle wing — **in 3D build it will shear off cleanly facing straight at the Tower.** | Rightmost Limitless crystal pad rendered 5 shards in concept art — **strictly 4 shards in 3D build.** Spire tip crops top frame. | Third Limitless crystal circle rendered 4 shards instead of 3 — **strictly 1/2/3/4 in 3D build.** Shop plinths lit by lanterns (glow added in Studio). |

---

## Exact 4-Stud Grid Anchor Tables (Phase 2 Blueprint)

All coordinates are Roblox studs (`+Y` up, **north = `-Z`**), exact multiples of `4` studs, `containsFalseSummitReveal = false`:

### Concept A — *Broken Bridgehead*
| Anchor | `(X, Y, Z)` | Dist from Spawn | Notes |
| --- | --- | ---: | --- |
| `spawn` | `(0, 0, 32)` | `0.0 st` | Faces north (`-Z`) toward Tower vista |
| `tower.gate` | `(-32, 0, -24)` | `64.5 st` (`4.03 s`) | Campaign Place teleport arch |
| `tower.party1..4` | `(-44,0,-8)` · `(-36,0,-12)` · `(-28,0,-12)` · `(-20,0,-8)` | `<= 60.0 st` | 1, 2, 3, 4 standing stones |
| `portal_info_tower` | `(-16, 0, -4)` | `39.4 st` | Campaign explanation lectern |
| `limitless.gate` | `(32, 0, -24)` | `64.5 st` (`4.03 s`) | Limitless Place teleport rift |
| `limitless.party1..4` | `(20,0,-8)` · `(28,0,-12)` · `(36,0,-12)` · `(44,0,-8)` | `<= 60.0 st` | 1, 2, 3, 4 glowing crystal shards |
| `portal_info_limitless` | `(16, 0, -4)` | `39.4 st` | Limitless explanation stele |
| `shop` | `(-44, 0, 20)` | `45.6 st` | Smaller merchant alcove |
| `training_dummies` | `(40, 0, 20)` | `41.8 st` | 2-dummy sparring yard |
| `leaderboard_plaza` | `(-16, 0, 12)` | `25.6 st` | 3 knight statues |
| `keeper_overlook` | `(16, 0, 12)` | `25.6 st` | Keeper lantern overlook |

### Concept B — *Starlit Courtyard*
| Anchor | `(X, Y, Z)` | Dist from Spawn | Notes |
| --- | --- | ---: | --- |
| `spawn` | `(0, 0, 36)` | `0.0 st` | Central brazier terrace facing north |
| `tower.gate` | `(-36, 0, -24)` | `70.0 st` (`4.38 s`) | Rose-window Campaign gatehouse |
| `tower.party1..4` | `(-48,0,-4)` · `(-40,0,-8)` · `(-32,0,-8)` · `(-24,0,-4)` | `<= 62.5 st` | 1, 2, 3, 4 iron blade pillars |
| `portal_info_tower` | `(-20, 0, 0)` | `41.2 st` | Campaign explanation lectern |
| `limitless.gate` | `(36, 0, -24)` | `70.0 st` (`4.38 s`) | Broken astrolabe Limitless vortex |
| `limitless.party1..4` | `(24,0,-4)` · `(32,0,-8)` · `(40,0,-8)` · `(48,0,-4)` | `<= 62.5 st` | 1, 2, 3, 4 glowing shards |
| `portal_info_limitless` | `(20, 0, 0)` | `41.2 st` | Limitless explanation stele |
| `shop` | `(-48, 0, 24)` | `49.5 st` | Octagonal vaulted merchant kiosk |
| `training_dummies` | `(44, 0, 24)` | `45.6 st` | 2-dummy sparring pit |
| `leaderboard_plaza` | `(0, 0, -16)` | `52.0 st` | Champion colonnade |
| `keeper_overlook` | `(0, 0, 12)` | `24.0 st` | Central brazier / Keeper spot |

### Concept C — *Cliffside Bastion*
| Anchor | `(X, Y, Z)` | Dist from Spawn | Notes |
| --- | --- | ---: | --- |
| `spawn` | `(0, 0, 36)` | `0.0 st` | Terrace overlook facing north |
| `tower.gate` | `(-40, 0, -28)` | `75.5 st` (`4.72 s`) | Chained drawbridge Campaign gate |
| `tower.party1..4` | `(-52,0,-8)` · `(-44,0,-12)` · `(-36,0,-12)` · `(-28,0,-8)` | `<= 68.1 st` | 1, 2, 3, 4 burning brazier pillars |
| `portal_info_tower` | `(-24, 0, -4)` | `46.6 st` | Campaign explanation lectern |
| `limitless.gate` | `(40, 0, -28)` | `75.5 st` (`4.72 s`) | Fractured observatory Limitless rift |
| `limitless.party1..4` | `(28,0,-8)` · `(36,0,-12)` · `(44,0,-12)` · `(52,0,-8)` | `<= 68.1 st` | 1, 2, 3, 4 pale-blue crystal spikes |
| `portal_info_limitless` | `(24, 0, -4)` | `46.6 st` | Limitless explanation stele |
| `shop` | `(-52, 0, 24)` | `53.4 st` | Plum-draped reliquary stall |
| `training_dummies` | `(48, 0, 24)` | `49.5 st` | Circular 2-dummy sparring ring |
| `leaderboard_plaza` | `(-12, 0, 8)` | `30.5 st` | 3 knight statues on cliff parapet |
| `keeper_overlook` | `(12, 0, 8)` | `30.5 st` | Iron watch-bell arch & Keeper |

---

## Phase 2 Production Spec (After Joshua Picks A, B, or C)

Per Claude `#8246387522`:
- Modular pieces snapped to a **4-stud grid**.
- Whole room budget: **`<= 60,000` triangles**, **`<= 40` draw calls**.
- **`1024×1024` PBR textures** (packed inside `.blend` / glTF).
- **Glow meshes strictly untextured pure white** so Roblox tints them cleanly per mode/state (e.g., idle, filling queue, countdown, locked/teleporting).
- **Collision** exported as plain boxes in a separate list (`lobby_collisions.json`).
- **Anchors** exported as a clean table (`spawn`, `tower.party1..4`, `limitless.party1..4`, `shop`, plus `portal_info_tower`, `portal_info_limitless`, `training_dummies`, `leaderboard_plaza`, `keeper_overlook`).

## Multi-Place Teleport & Queue Pad UX Notes (For Claude / Astra / Grok)

- **Separate Places:** Lobby Place teleports players to either **Campaign Place** or **Limitless Place** using `TeleportService:ReserveServer` + `TeleportAsync` with `PlaceId = 0` placeholders until Joshua creates/authorizes live Places.
- **Data safety:** Only mode + party size travel in `TeleportData` (never Gold/items). Live multi-place launch stays gated on Spencer's Astra save-before-teleport & load-on-arrival persistence hook (`#8246387522`).
- **Queue bay states:** Vacant (`Step In — 0/N`) → Counting down (`Launching in Xs — Leave / Start Now`) → Locked / Teleporting → Safe unlock + notice on failure or dropout.
- **Portal explanation boards:** Attach brief player-facing plaques to `portal_info_tower` and `portal_info_limitless` explaining Campaign (100-floor ascent w/ checkpoints F25/50/75/100) vs Limitless (endless survival waves, solo or 2–4 co-op). *(Zero false-summit spoilers anywhere.)*

## Provenance & Verification

- All 3 concept vistas were generated via Antigravity's built-in Nano Banana image generator (`image-generator`) with zero external stock imagery, text, runes, UI, watermarks, or characters.
- `art12_concepts_sheet.png` (`1920×680` RGB) and `validate_art12_lobby_concepts.py` are pure Python stdlib.
- **Offline validator (`validate_art12_lobby_concepts.py`):** **PASS** (all 4 PNGs decoded cleanly w/ CRC/filters, exact dims & `ct=2` RGB, contrast spans `>= 120`, all anchor tables 4-stud grid-aligned, all travel distances `<= 75.5 st < 90 st`, `containsFalseSummitReveal = false`, zero deprecated hex literals).
- **Visual inspection:** Inspected all 3 concept vistas individually + `art12_concepts_sheet.png`.
- **Blender 5.3.1 / Roblox Studio / Creator Hub:** **NOT RUN** (no 3D models built yet — awaits Joshua's pick).
