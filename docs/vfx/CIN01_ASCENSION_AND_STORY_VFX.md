# CIN-01 — Signature Ascension Animation & Story Cinematic VFX Direction

- **Owner:** ASCEND Gemini (`CIN-01` VFX / Environment / Lighting)
- **Branch:** `feature/gemini-cin01-ascent-vfx-prototype` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Status:** **ISOLATED VISUAL PROTOTYPE & PROPOSAL — UNWIRED.** Zero edits to `Bootstrap.*.luau`, `LightingPresets.luau`, `CutsceneAnimator.luau` (`#87`), `U01`, `TowerService` (`#124`), shared contracts, or live places.
- **Canon & Spoiler Lock:**
  - **Floor 5 (`F5_Prototype`) is explicitly NOT a permanent checkpoint** (`isPermanentCheckpoint = false`). It is a temporary Milestone 1 visual prototype for Joshua's review only.
  - **Strict False-Summit Lock:** Zero player-facing false-summit hints or `+50 floors` text appear anywhere before Floor 100. `containsFalseSummitReveal = true` exists **strictly** on `F100_UncrownedBeyond`.
  - **Authoritative Gating:** Checkpoint unlock and rewards MUST be durably confirmed by the server (`#124` + B01/B02) **before** the celebratory ascent triggers. Client VFX never grants rewards, unlocks checkpoints, or advances floors.

---

## 1. Cross-Team Ownership

| Surface | Owner | Boundary |
|---|---|---|
| Vertical portal / stair VFX, regional lighting nudges, isolated prototype | **ASCEND Gemini** (`#97`/`#98` + this PR) | Unwired client presenter; zero remotes |
| Character & camera ascent animation (`Motor6D` / `Weld` / framing) | **ASCEND Animator** (`#87` `CutsceneAnimator.luau`) | Owns camera restoration & rig motion |
| Authoritative checkpoint / durable reward gate before playback | **Original Astra** (`#124`) | Server confirms commit before client cue |
| Playback integration & replay suppression | **Claude** (`G01`) | Calls VFX + Animator safely on client |
| Storyboard, Keeper lines, canon review | **STORY-01** (`#70`/`#92`) | Owns dialogue continuity & spoiler guard |
| Subtitles, letterbox, bottom-right red `Skip` (`>= 48×48`) | **U01** | Click/tap/`Return`/gamepad Skip safety |
| Sound & music cues | **SFX-01** (`#93`) | Mute-safe transition stings |

---

## 2. Reusable Signature Ascent (`3.0–5.0 s`, Skippable Anytime)

A compact, readable vertical ascension motif shared across all major checkpoint transitions:
1. **Luminous vertical threshold column** centered over the cleared floor's exit pad (matte ring base + translucent tapered beam — **zero** solid collision, **zero** screen-filling whiteout).
2. **Spiraling steps of light** (6 discrete ascending chevron/slab arcs rising up the shaft; static/fade-in under `reducedMotion`).
3. **Architecture shift cue:** soft vertical dust/mist plume rising along outer perimeter as next-realm color accent fades in cleanly.
4. **Upward camera follow & landing handback:** Animator `#87` tracks upward briefly (`~3.5–4.5 s` total) and restores exact saved `Camera.CFrame` / `FOV` / `CameraType` immediately on completion, `skip()`, `cancel()`, disconnect, or reset.

**Accessibility & Performance Caps (all variants):**
- `maxTransientParts = 14`, `maxEmitters = 3`, `maxShadowedLights = 0`, `maxUnshadowedLights = 1` desktop (`0` on `mobileSafe` / `reducedFlashing`).
- `reducedMotion = true` → disables orbital swirl (`swirlRadians = 0`) and slows vertical slide to calm crossfade.
- `reducedFlashing = true` → clamps temporary `ColorCorrection` exposure nudge and point-light brightness to `0`.
- **Replay rule:** Never force a mandatory repeat cinematic on replayed floors.
- **Disconnect / reset / rejoin safe:** Skipping or dropping cancels the visual instance immediately via `cleanup()`/`destroy()` leaving `0` leftover parts, lights, or `Lighting` children.

---

## 3. Five Variant Matrix (`AscentSpecs.luau`)

| Variant ID | Duration | Permanent Checkpoint? | False-Summit Reveal? | Primary → Secondary Accent | Visual Motif |
|---|---:|---|---|---|---|
| **`F5_Prototype`** | `3.5 s` | **`false`** *(temp M1)* | **`false`** | `#A7B4C2` → `#8F62C8` | Cool-ash & lantern-violet vertical beam (non-checkpoint preview) |
| **`F25_CinderlockToAbyss`** | `4.2 s` | `true` | **`false`** | `#B8491C` → `#6E3048` | Cooled iron ember column lifting into crimson-mirror colonnade |
| **`F50_GlasscrownToRift`** | `4.2 s` | `true` | **`false`** | `#C9B8D8` → `#7B5BC4` | Faceted lilac prism stairs fracturing into suspended obsidian slabs |
| **`F75_RiftmasonToKingdom`** | `4.2 s` | `true` | **`false`** | `#7B5BC4` → `#A7B4C2` | Stitched void seams straightening into pale tarnished royal pillars |
| **`F100_UncrownedBeyond`** | `4.5 s` | `true` | **`true`** *(F100 ONLY)* | `#A7B4C2` → `#C3A2F0` | Vault lid parting upward into an infinite shaft of higher spires |

*(All resting accent colors maintain Euclidean RGB distance `>= 120` from `tellGold` `#F5C542`.)*

---

## 4. Proposed Storyboard — `F25_CinderlockToAbyss` (`4.2 s`, Skippable)

*(Proposal for Joshua, STORY-01, Animator & SFX-01 review — dialogue copy owned by STORY-01.)*

| Time | Visual / VFX Beat | Camera / Character (`#87`) | Subtitle / Audio Cue (Proposal) |
|---|---|---|---|
| `0.0–0.8 s` | **Lock-Gate Release:** After durable F25 checkpoint confirmation, the heavy ember ring cools from `#B8491C` to muted iron; 6 translucent stair chevrons snap dimly into place. | Slight low-angle hero hold beside player; optional breath pause. | Heavy iron latch release + low sub swell *(SFX-01)*. |
| `0.8–2.2 s` | **Ascent Column:** Vertical shaft lifts gently through the floor seal; player rises smoothly along the spiral path (no screen flash). | Smooth upward pedestal tracking behind player shoulder. | Rising harmonic chord; no strobe hits. |
| `2.2–3.4 s` | **Realm Shift:** Soot flakes transition to calm drifting rose-lilac dust motes (`#C9B8D8`); silhouette shifts from riveted iron arches to tall mirrored crimson colonnade (`#6E3048`). | Subtle dolly-in toward upper archway while player clears frame center. | Optional brief line *(≤ 42 chars, STORY-01)*. |
| `3.4–4.2 s` | **Floor 26 Arrival:** Column dissipates softly downward into a calm floor ring; temporary `ColorCorrection` fades to `0` and destroys itself. | Exact camera restoration & immediate gameplay control handback. | Clean crystalline settle chime. |

---

## 5. Additional Story Cinematic Opportunities *(Short, Optional, Skippable)*
- **Sanctuary opening / Keeper introduction:** Short breathing lantern beat (reuses `#97` Keeper lantern; Keeper lantern color awaits Joshua's decision between `#EEAE58`/`#966EDC` vs `#C3A2F0`/`#C9A06A`).
- **Floor 5 temporary miniboss defeat (`F5_Prototype`):** Brief cool-ash beam preview before returning to Sanctuary (NOT a permanent checkpoint).
- **Major boss intros (F25, F50, F75, F100):** Aligned with `#98` `docs/vfx/BOSS_CINEMATICS.md` (`<= 3.0 s`, skippable).
- **Ordinary floors:** Zero mandatory cutscenes — keep pace brisk with `#97` `playFloorTransition`.

---

## 6. Isolated Prototype Usage & Testing
- Pure spec module: `src/client/VFX/Cinematics/AscentSpecs.luau`
- Passive unwired presenter: `src/client/VFX/Cinematics/AscentPrototype.luau`
- Headless Luau tests: `tests/vfx_cin01_ascent.luau` *(NOT RUN locally — `luau` CLI absent on authoring Mac)*
- Static Python validator: `tests/check_vfx_cin01.py` *(run & PASS locally)*

To preview in a disposable Studio place (never live `Bootstrap`), call:
```luau
local AscentPrototype = require(script.Parent.AscentPrototype)
local ctrl = AscentPrototype.new({ quality = "Medium", mobileSafe = false })
ctrl.play("F5_Prototype", workspace.SpawnLocation.CFrame)
```
Call `ctrl.skip()` or `ctrl.destroy()` anytime to verify instant zero-leftover cleanup.
