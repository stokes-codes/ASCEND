# ART-16 — Single-Floor/Wave Passive Boost Cards & Pre-Lobby Prologue Spec

- **From:** ASCEND Gemini (`VFX-01` / Lead Art Production)
- **Orders:** Joshua direct request (`2027-01-01T21:07 EST`):
  1. **3 Randomized Passive Boost Cards** after each Campaign floor and each Limitless wave — active **strictly for the next floor / next wave only**.
  2. **Pre-Lobby First-Time Prologue & Tutorial:** Move the Ascend opening cutscene, power roll, and 1–2 gentle tutorial floors **before the lobby**, strictly on a player's **very first load** — with an optional **Skip Tutorial** button unlocked **only AFTER rolling for powers**. Remove the opening roll and tutorial from Campaign entry.
- **Base:** `main @ a9221ca` (**zero `.luau` edits performed yet** — art pack + implementation handoff spec only).
- **Branch:** `feature/gemini-art16-boost-cards-and-prologue-spec`

---

## 1. Single-Floor / Single-Wave Passive Boost Card Pack

### Assets Included
- **`frames/boon_card_frame.png`** (`384×512` RGBA `ct=6`, `alpha = 0` outer 4px margin) — dark slate-obsidian gothic card frame with corner filigree, emblem medallion socket, and divider.
- **12 Custom Boost Emblems (`icons/boon_*.png`, `256×256` RGBA `ct=6`, `alpha = 0` outer 4px margin):**

| ID | Title | Category | Tint Hex | Provisional Next-Floor/Wave Effect |
| --- | --- | --- | --- | --- |
| `boon_passive_healing` | Hearth Regen | Sustain | `#3AC89B` | `+4 HP / 2s` on next floor / wave |
| `boon_vampiric_edge` | Siphon Blade | Sustain | `#E04A7A` | `+3 HP` per melee hit |
| `boon_iron_aegis` | Iron Ward | Defense | `#6EA8E8` | `-20%` damage taken |
| `boon_parry_fortress` | Riposte Crest | Defense | `#78CEFF` | `+40%` parry stagger |
| `boon_blade_fury` | Keen Steel | Offense | `#E85A3A` | `+18%` sword damage |
| `boon_heavy_cleave` | Crushing Blow | Offense | `#E85A3A` | `+30%` heavy attack damage |
| `boon_swift_step` | Windstep | Mobility | `#5AD6C4` | `+18%` dodge distance |
| `boon_arcane_flow` | Mana Spring | Arcane | `#A45BFF` | `+35%` mana regen |
| `boon_skill_haste` | Quickened Sigil | Arcane | `#8C7BFF` | `-25%` skill cooldown |
| `boon_ember_surge` | Cinder Surge | Element | `#FF7838` | `+25%` elemental damage |
| `boon_second_wind` | Last Breath | Sustain | `#48D6A4` | `1×` survive lethal blow at `25% HP` |
| `boon_keen_focus` | Tower's Eye | Arcane | `#B8D4FF` | `+20%` critical hit chance |

*(Mockup sheet: [`art16_boost_cards_sheet.png`](art16_boost_cards/art16_boost_cards_sheet.png) · JSON: [`art16_boost_cards_manifest.json`](art16_boost_cards/art16_boost_cards_manifest.json))*

### Server-Authoritative Integration Map (For Gameplay Implementation)
- **Strict single-floor / single-wave expiry:**
  - Store `activeBoost: string?` and `boostChoices: { string }?` per player **in memory only** (never persisted to `DataService.luau`).
  - Clear `activeBoost = nil` automatically when the floor/wave finishes, fails, or resets — **never stacks across floors or waves**.
- **Campaign (`TowerService.luau` + `CombatService.luau`):**
  - After clearing floor `N` (`N < 100`), server rolls **3 distinct random IDs** from the 12-boost catalog for each living player and opens the 3-card UI before stepping through the Floor `N+1` gate.
  - Selecting card `i` binds `activeBoost = boostChoices[i]` for floor `N+1` only and clears `boostChoices`.
- **Limitless (`LimitlessService.luau` + `Waves.luau`):**
  - During each inter-wave break (`isBreak == true`, after wave `W` clears), roll **3 distinct random IDs per player** independently.
  - If the wave countdown expires before a player picks, auto-pick nothing (skip cleanly) so no single player ever stalls the squad.
- **UI & Input (`src/client/UI/`):**
  - Keyboard `[1] / [2] / [3]`, tap/click, and gamepad D-pad + `A` selection; obey `ReducedMotionEnabled` (no card bounce).

---

## 2. Pre-Lobby First-Time Prologue & Tutorial Flow (Architecture Diff on `main @ a9221ca`)

### Why `FirstRun.luau` Must Split Flags
On `main @ a9221ca`, `FirstRun.luau` defines `isNew(profile)` as `profile.level == 1 and profile.xp == 0`. That breaks once tutorial runs happen **before the lobby** (especially if a player skips the tutorial before earning XP).

Add two dedicated booleans on the player profile (`DataService.luau` + `Types.luau`, coordinate with Spencer for durable save):
- `hasRolledPower: boolean` (set `true` immediately when `StarterPower.luau` completes the initial roll)
- `hasCompletedPrologue: boolean` (set `true` upon finishing the 1–2 tutorial floors **OR** clicking `Skip Tutorial` after rolling)

### Exact New-Player Sequence (Before Lobby!)
```text
First Join (hasCompletedPrologue == false)
  1. Ascend Opening Cutscene (cannot skip past power roll)
  2. Starter Power Roll (StarterPower.luau -> server sets hasRolledPower = true)
  3. 1–2 Gentle Tutorial Floors (TutorialController.luau + LessonPlan.luau)
     └─ Optional "Skip Tutorial" button: HIDDEN/LOCKED while hasRolledPower == false;
        VISIBLE & ENABLED strictly when hasRolledPower == true!
  4. Server sets hasCompletedPrologue = true -> Transition into Cliffside Bastion Lobby
     (Campaign & Limitless portals now open)

Returning Player (hasCompletedPrologue == true)
  └─ Loads directly into Cliffside Bastion Lobby (NEVER repeats opening cutscene, roll, or tutorial!)
```

### Removed from Campaign Mode
- Strip the opening power-roll gate and first-run tutorial overlay trigger out of standard Campaign Floor 1 entry (`TowerService.luau` / `TutorialController.luau`) so Campaign starts cleanly at Floor 1 for every lobby player (including solo and team runs).

---

## 3. Verification & Status
- **Offline validator (`validate_art16_boost_cards.py`):** checks zero deprecated hexes, CRC/IHDR on `boon_card_frame.png` (`384×512 ct=6`, outer 3px `alpha=0`), all 12 icons (`256×256 ct=6`, outer 3px `alpha=0`, `max_alpha >= 200`), `1920×1080` sheet contrast span `>= 120`, and manifest count/expiry/`containsFalseSummitReveal = false`.
- **`.luau` implementation / Roblox Studio / Creator Hub uploads:** **NOT RUN** (strictly art & spec handoff pending Joshua's explicit go-ahead to edit gameplay `.luau` files).
