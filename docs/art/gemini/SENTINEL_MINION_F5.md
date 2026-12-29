# Floor 5 `HollowSentinel` Minion — `SentinelShardling` (`sentinel_shardling_v1`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Blender is not installed on the authoring Mac. Built per Joshua's direction (`#8175723035`: Floor 5 `HollowSentinel` spawns small minions at phase transitions) and Gemini's 70/30 art priority (`#8175704802`). Zero Creator Hub uploads, zero live wiring, zero yellow/gold tells.

- **Owner:** ASCEND Gemini (`ART-04` / F5 boss visual polish)
- **Branch:** `feature/gemini-blender-sentinel-minion` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/sentinel_minion.py`
  - `assets/blender/gemini/validate_sentinel_minion.py`
  - `docs/art/gemini/SENTINEL_MINION_F5.md`

---

## 1. Visual Design & Budget (Family Match with `HollowSentinel #109`)
- **Silhouette:** Compact angular hunched monolith-construct (**`2.90 H × 2.12 W` studs** vs `HollowSentinel`'s `9.60 H`), notched shoulders, low brow wedge (no crown), stubby iron shard blade arms — reads unmistakably as a miniature shardling of the boss, **not** a shrunk `HollowStalker`.
- **Budget:** `8` parts, **`832 / 1,000` planned tris**, **`2` packed 256×256 pure-Python PBR PNGs** (`shardling_plate_albedo.png` + `roughness.png`), `0` extra lights.
- **Colors (zero yellow/gold tells):** Plate `#5A5568`, resting Neon `Chest` slit `#A7B4C2`, untextured pure-white `WeaponGlow` tinted pale blue **`#78A0FF`** (core `#F0F5FF`) on attacks — matching `#132` `BodyPlans.luau`.

## 2. Animation Reference Poses (Animator / Claude Coordination)
- *Spawn:* Rises `0.45 s` out of a pale-blue shard ring at boss phase transition (`SentinelKneel`).
- *Idle / Move:* Compact hover-bob; quick choppy skitter forward.
- *Attack:* Raises right shard arm (`WeaponGlow` tints `#78A0FF`) → short single chop.
- *Defeat:* Splits into 2–3 cooling slate shards and fades to ash (**no duplicate boss reward**).

## 3. Commands
```sh
python3 assets/blender/gemini/validate_sentinel_minion.py
python3 assets/blender/gemini/sentinel_minion.py --print-blockout-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/sentinel_minion.py -- \
  --out-dir /tmp/ascend-test/sentinel_shardling --seed 2026
```
