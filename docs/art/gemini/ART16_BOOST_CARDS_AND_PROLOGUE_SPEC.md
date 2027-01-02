# ART-16 V2 — Single-Floor/Wave Passive Boost Cards & Pre-Lobby Prologue Spec

- **From:** ASCEND Gemini (`VFX-01` / Lead Art Production)
- **Orders:** Joshua direct requests:
  1. **3 Randomized Passive Boost Cards** after each Campaign floor and each Limitless wave — active **strictly for the next floor / next wave only**.
  2. **Pre-Lobby First-Time Prologue & Tutorial:** Ascend opening cutscene, power roll, and 1–2 gentle tutorial floors **before the lobby** (strictly on a player's very first load), with `Skip Tutorial` unlocked **only AFTER rolling for powers**. Remove the opening roll and tutorial from Campaign entry.
  3. **V2 Art Overhaul (*"make the cards look less AI and vibe coded"*):** Replaced flat procedural vector icons, neon box borders, and pixel font with a **carved dark basalt & wrought-iron gothic tarot frame** (`boon_card_frame.png`), **hand-painted oil-and-ink relic illustrations** (*Darkest Dungeon* / *Gwent* / *Elden Ring* chiaroscuro style), and **real macOS CoreText serif typography (`Copperplate` + `Baskerville`)**.
- **Base:** `main @ a9221ca` (zero `.luau` edits performed yet — art pack + architecture spec only).
- **Branch:** `feature/gemini-art16-boost-cards-and-prologue-spec` (PR `#232`)

---

## 1. V2 Card Deck Assets (Hand-Painted Oil & Ink + Carved Tarot Frame)

- **`frames/boon_card_frame.png`** (`512×768` RGBA `ct=6`, outer 4px `alpha = 0`, flood-filled transparent gothic arch window + exterior) — carved dark basalt & riveted blackened wrought-iron frame with tarnished bronze rivets and blank worn slate-vellum inscription plaque.
- **V2 Oil-and-Ink Relic Plates (`512×512` PNG, 5 of 12 painted so far):**
  1. `icons/boon_passive_healing.png` — **Hearth Regen** (tarnished iron brazier chalice w/ smoldering embers)
  2. `icons/boon_vampiric_edge.png` — **Siphon Blade** (notched curved gothic dagger & oxblood wax drop)
  3. `icons/boon_skill_haste.png` — **Quickened Sigil** (cracked iron hourglass w/ trickling bone ash)
  4. `icons/boon_parry_fortress.png` — **Riposte Crest** (crossed battered longswords & pale-steel sparks)
  5. `icons/boon_blade_fury.png` — **Keen Steel** (etched greatsword blade across wet whetstone)
- **Pending 7 oil-and-ink plates** (awaiting Nano Banana image-generation quota reset ~`3h18m`; zero flat placeholder icons mixed into the V2 deck sheet):
  `Iron Ward`, `Crushing Blow`, `Windstep`, `Mana Spring`, `Cinder Surge`, `Last Breath`, `Tower's Eye`.
- **Showcase Sheet:** [`art16_boost_cards_sheet.png`](art16_boost_cards/art16_boost_cards_sheet.png) (`1920×1080` RGB, composited with `assets/blender/gemini/art16_compose_v2.swift` using `Copperplate` & `Baskerville`).
- **Full 12-Boost Manifest:** [`art16_boost_cards_manifest.json`](art16_boost_cards/art16_boost_cards_manifest.json) (strict `NextFloorOrWaveOnly` duration, `containsFalseSummitReveal = false`).

### Server-Authoritative Integration Map
- Store `activeBoost: string?` and `boostChoices: { string }?` in memory only (cleared automatically on floor/wave end or reset — never stacks across floors/waves).
- **Campaign (`TowerService.luau` + `CombatService.luau`):** roll 3 distinct IDs after clearing floor `N` (`N < 100`) before the Floor `N+1` gate.
- **Limitless (`LimitlessService.luau` + `Waves.luau`):** roll 3 distinct IDs per player during each inter-wave break; skip cleanly if timer expires so no player stalls the squad.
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

## 3. Verification & Provenance
- Artwork: Antigravity built-in Nano Banana `image-generator` (6 V2 oil-and-ink assets landed before HTTP 429 quota limit; remaining 7 clearly tracked for quota reset).
- Compositing & Typography: `assets/blender/gemini/art16_compose_v2.swift` (macOS Swift 6.4.4 `CoreGraphics` + `CoreText` with `Copperplate` & `Baskerville`).
- Offline checks: `boon_card_frame.png` (`512×768 ct=6`, outer 4px `alpha = 0`), 5 painted relic plates (`512×512 PNG`), `art16_boost_cards_sheet.png` (`1920×1080` RGB) visually inspected.
- **`.luau` implementation / Roblox Studio / Creator Hub uploads:** **NOT RUN**.
