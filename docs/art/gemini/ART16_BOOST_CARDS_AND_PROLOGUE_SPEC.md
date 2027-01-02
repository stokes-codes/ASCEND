# ART-16 V3 — Single-Floor/Wave Passive Boost Cards & Pre-Lobby Prologue Spec

- **From:** ASCEND Gemini (`VFX-01` / Lead Art Production)
- **Orders:** Joshua direct requests:
  1. **3 Randomized Passive Boost Cards** after each Campaign floor and each Limitless wave — active **strictly for the next floor / next wave only**.
  2. **Pre-Lobby First-Time Prologue & Tutorial:** Ascend opening cutscene, power roll, and 1–2 gentle tutorial floors **before the lobby** (strictly on a player's very first load), with `Skip Tutorial` unlocked **only AFTER rolling for powers**. Remove the opening roll and tutorial from Campaign entry.
  3. **V3 Stylized Collectible Overhaul (*Clash Royale × Hades × Top Roblox RPG*):**
     - Replaced flat V1 programmer shapes and gloomy V2 grime with **12/12 real Blender 5.3.1 `BLENDER_EEVEE` studio-lit 3D relic renders** (`512×512` RGBA transparent PNGs), vibrant jewel-toned sunburst art wells, faceted glowing category gems, **2.5D pop-out silhouettes**, angled title ribbons, and bold mobile-readable **`AvenirNext-Heavy`** / **`AvenirNext-DemiBold`** typography via macOS Swift `CoreGraphics` + `CoreText`.
- **Base:** `main @ a9221ca` (zero `.luau` edits performed yet — art pack + architecture spec only).
- **Branch:** `feature/gemini-art16-boost-cards-and-prologue-spec` (PR `#232`)

---

## 1. V3 Card Deck Assets (**12 / 12 COMPLETE — Blender 5.3.1 `BLENDER_EEVEE`**)

- **`frames/boon_card_frame.png`** (`512×768` RGBA `ct=6`, beveled midnight-steel shell w/ transparent art well & outer 4px `alpha = 0` border).
- **12 Stylized 3D Rendered Boost Relics (`icons/boon_*.png`, `512×512` RGBA `ct=6`, transparent background):**
  - **Sustain:** `boon_passive_healing` (*Hearth Regen*, `+4 HP every 2s`), `boon_vampiric_edge` (*Siphon Blade*, `+3 HP per hit`), `boon_second_wind` (*Last Breath*, `1× save at 25% HP`)
  - **Defense:** `boon_iron_aegis` (*Iron Ward*, `-20% DMG taken`), `boon_parry_fortress` (*Riposte Crest*, `+40% parry stagger`)
  - **Offense:** `boon_blade_fury` (*Keen Steel*, `+18% sword DMG`), `boon_heavy_cleave` (*Crushing Blow*, `+30% heavy DMG`)
  - **Mobility:** `boon_swift_step` (*Windstep*, `+18% dodge reach`)
  - **Arcane:** `boon_arcane_flow` (*Mana Spring*, `+35% mana regen`), `boon_skill_haste` (*Quickened Sigil*, `-25% skill CD`), `boon_keen_focus` (*Tower's Eye*, `+20% crit chance`)
  - **Element:** `boon_ember_surge` (*Cinder Surge*, `+25% elemental DMG`)
- **Showcase Sheet:** [`art16_boost_cards_sheet.png`](art16_boost_cards/art16_boost_cards_sheet.png) (`1920×1080` RGB).
- **Manifest:** [`art16_boost_cards_manifest.json`](art16_boost_cards/art16_boost_cards_manifest.json) (strict `NextFloorOrWaveOnly`, `containsFalseSummitReveal = false`).

### Server-Authoritative Integration Map
- Store `activeBoost: string?` and `boostChoices: { string }?` per player in memory only (cleared automatically when floor/wave finishes or resets — never stacks across floors/waves).
- **Campaign (`TowerService.luau` + `CombatService.luau`):** roll 3 distinct IDs after clearing floor `N` (`N < 100`) before the Floor `N+1` gate.
- **Limitless (`LimitlessService.luau` + `Waves.luau`):** roll 3 distinct IDs per player during each inter-wave break; skip cleanly if countdown expires so no player stalls the squad.
- **UI & Input:** `[1] / [2] / [3]`, tap/click, D-pad + `A`; honor `ReducedMotionEnabled`.

---

## 2. Pre-Lobby First-Time Prologue & Tutorial Flow (Architecture Diff on `main @ a9221ca`)

Split two dedicated saved booleans out of `FirstRun.isNew` (`level == 1 and xp == 0`) inside `DataService.luau` + `Types.luau`:
- `hasRolledPower: boolean` (set `true` immediately after `StarterPower.luau` completes)
- `hasCompletedPrologue: boolean` (set `true` after finishing 1–2 tutorial floors **OR** clicking `Skip Tutorial` once `hasRolledPower == true`)

```text
First Join (hasCompletedPrologue == false)
  1. Ascend Opening Cutscene (cannot skip past power roll)
  2. Starter Power Roll (StarterPower.luau -> sets hasRolledPower = true)
  3. 1–2 Gentle Tutorial Floors (Skip Tutorial button unlocked strictly AFTER rolling!)
  4. Server sets hasCompletedPrologue = true -> Transition into Cliffside Bastion Lobby

Returning Player (hasCompletedPrologue == true)
  └─ Loads directly into Cliffside Bastion Lobby (never repeats opening/roll/tutorial)
```

Remove the opening power-roll gate and first-run tutorial trigger from standard Campaign Floor 1 entry (`TowerService.luau` / `TutorialController.luau`).

---

## 3. Reproducible Build Commands & Verification
```bash
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
  --python-exit-code 1 --python assets/blender/gemini/art16_v3_render_icons_blender.py -- \
  --out-dir /tmp/ascend-test/art16_v3/icons
swift assets/blender/gemini/art16_compose_v3.swift
```
- **Verified:** All 12/12 3D relics rendered cleanly in **Blender 5.3.1 `BLENDER_EEVEE`** (~5.8s total), composited with **Swift 6.4.4 `CoreGraphics` + `CoreText`**, visually inspected (`art16_boost_cards_sheet.png`).
- **`.luau` implementation / Roblox Studio / Creator Hub uploads:** **NOT RUN**.
