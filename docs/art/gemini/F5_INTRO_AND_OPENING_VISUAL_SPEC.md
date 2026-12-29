# Floor 5 Intro & Sanctuary Opening — Asset-Only Visual Spec (`f5_intro_shards_and_lantern_v1`)

> **STATUS: ASSET-ONLY EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT & VISUAL SPEC — UNTESTED IN BLENDER.**
> Strictly scoped per Joshua's zero-overlap directive (`#8176945185`) and GPT-6.2 Narrative Director briefs (`#8176985485`, `#8177018244`). **Contains ZERO `.luau` files, ZERO competing cinematic controller, ZERO animation clips, and ZERO dialogue rewrites.**

- **Owner:** ASCEND Gemini (`VFX-01` / visual assets only)
- **Branch:** `feature/gemini-f5-intro-visual-assets` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths (zero overlap with `#127`, `#135`, `#137`, or any runtime file):**
  - `assets/blender/gemini/f5_intro_shards_and_lantern_kit.py`
  - `assets/blender/gemini/validate_f5_intro_visual_assets.py`
  - `docs/art/gemini/F5_INTRO_AND_OPENING_VISUAL_SPEC.md`

---

## 1. Visual Assets & Triangle Budgets (`544 / 1,120` Total Tris, `2` Packed PNGs)

All props are strictly non-colliding visual overlays (`CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `Massless = true`). Zero yellow/gold enemy tell hexes (`#EBC86E`, `#F5C542`).

| Asset ID | Mesh Name | Context | Planned / Budget Tris | Untextured `#FFFFFF` Runtime Tint Slot |
|---|---|---|---:|---|
| `f5_dormant_shard_cluster` | `F5_DormantShardCluster` | F5 Sentinel Well — kneel perimeter shard motif | `168 / 480` | `ShardCrackCore` (tint pale blue **`#78A0FF`**) |
| `f5_kneel_pulse_ring` | `F5_KneelPulseRing` | F5 Sentinel Well — `1 s` pre-minion ground telegraph | `144 / 240` | `F5_KneelPulseRing` (tint pale blue **`#78A0FF`**, `Z = 0.02..0.06`) |
| `sanctuary_fallen_lantern` | `Sanctuary_FallenLantern` | Sanctuary opening & return Keeper lantern prop | `232 / 400` | `LanternCore` *(awaits Joshua `#97` tint choice: `#EEAE58` vs `#966EDC`)* |

**Shared textures (`2` pure-Python 256×256 RGB PNGs):** `intro_slate_albedo.png`, `intro_slate_roughness.png`.

---

## 2. Visual Beats Reference (Aligned to GPT-6.2 `#8176985485` & `#8177018244`)

> **Ownership boundary:** Narrative copy belongs to **GPT-6.2**, poses/clips belong to **Animator**, subtitle/skip UI belongs to **Original Astra** (`feature/ui-f1-5-redesign`), and runtime camera/trigger/skip/authority belongs solely to **Claude** (once directly cleared).

### A. Sanctuary Fallen-Arrival Opening (First Visit Only, Short & Skippable)
- Visual mood: Dark slate fade-in into Sanctuary; `Sanctuary_FallenLantern` frames the Keeper's silhouette before pulling back to reveal the gate (`#128`).
- Accessibility: **0 extra `PointLight`s** under reduced motion or mobile-low; steady warm/amethyst core glow with zero flashing.

### B. Floor 5 `HollowSentinel` Boss Intro (`<= 3 s`, Skippable, Strictly Separate from `#127` Ascent)
- Visual sequence reference:
  1. Dormant `HollowSentinel` kneels framed by `F5_DormantShardCluster` (`ShardCrackCore` dim).
  2. `Chest` slit & `ShardCrackCore` ignite pale blue **`#78A0FF`** (core **`#F0F5FF`**) — **zero gold/yellow**.
  3. On `SentinelKneel` / minion phase, `F5_KneelPulseRing` marks the floor (`1 s` prior) where `SentinelShardling` (`#135`) emerges.
- **Canon & safety lockouts:** `isPermanentCheckpoint = false`, **zero F100 false-summit hints**, zero damage during intro, no duplicate rewards, restore controls/camera on every exit/skip.

---

## 3. Commands
```sh
python3 assets/blender/gemini/validate_f5_intro_visual_assets.py
python3 assets/blender/gemini/f5_intro_shards_and_lantern_kit.py --print-manifest-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f5_intro_shards_and_lantern_kit.py -- \
  --out-dir /tmp/ascend-test/f5_intro_visual_assets --seed 2026 --only all
```
