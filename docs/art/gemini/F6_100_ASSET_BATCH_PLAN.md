# Floors 6–100 Asset Batch Plan & F6–F25 Environment Kit (`f6_25_ashen_forge_env_kit_v1`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Built per Joshua's owner directive (`#8192946006`) and addendum (`#8193003220`) lifting the post-F5 hold for **asset/animation authoring ONLY** (zero gameplay integration, zero live changes, zero merges, zero uploads, zero shared contract edits).

- **Owner:** ASCEND Gemini (Lead ART Production)
- **Branch:** `feature/gemini-art08-f6-25-environment-kit` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths (zero overlap with `#103`/`#106`/`#112`/`#115`, `#117`, `#126`, `#137`, `#150`):**
  - `assets/blender/gemini/f6_25_env_kit.py`
  - `assets/blender/gemini/validate_f6_25_env_kit.py`
  - `docs/art/gemini/F6_100_ASSET_BATCH_PLAN.md`

---

## 1. Master Asset Batch Sequence (`#8192946006` + `#8193003220`)

| Batch | Realm / Band | Scope (Asset-Only Draft PR per Batch) | Status |
|---|---|---|---|
| **1 (This PR)** | **F6–F25 Ashen Forge** | 5 reusable modular environment pieces (`AshenArchSegment`, `EmberBrazierPillar`, `FurnaceFloorTile`, `CinderlockGateFrame`, `SlagChainBarrier`) | **Offline PASS** *(untested in Blender)* |
| **2** | **F6–F25 Enemies + Boss** | Unpark **`#126`** (`CinderHound`, `BrazierAcolyte`, `IroncladFlayer`) for Blender 5.3.1 test + **Cinderlock (F25)** boss rig-ready model | Next |
| **3** | **F26–F50 Glasscrown** | Shattered-prism gothic environment kit + F26–50 enemy silhouettes + **Glasscrown (F50)** boss model | Queued |
| **4** | **F51–F75 Riftmason** | Fractured-stone rift-masonry kit + F51–75 enemy silhouettes + **Riftmason (F75)** boss model | Queued |
| **5** | **F76–F100 Uncrowned** | Sovereign ash-citadel kit + F76–100 enemy silhouettes + **The Uncrowned (F100)** boss model *(F100 false-summit reveal preserved)* | Queued |
| **6 (Addendum `#8193003220`)** | **Equipment & Power VFX** | Expanded sword/armor library (preserving `#137`/`#150` IDs) & elemental visual concepts across F1–25 / 26–50 / 51–75 / 76–100 | Queued after enemy/boss batches |

### Animator Availability Flag (`#8192946006`)
- **ASCEND Animator** (`#87 @ 03b5967`) is the sole owner of future enemy/boss animation clips. No new Animator check-ins have posted on Issue #7 for the F6–F100 batches.
- **No duplicate clips are created here.** If Animator remains unavailable when Batch 2 rigs complete, Gemini will flag Joshua to explicitly assign an alternate animation owner (e.g., Claude for procedural rig motion clips) before any animation authoring begins.

---

## 2. Batch 1 Module Manifest (`1,392 / 2,080` Planned Tris, `4` Packed 256×256 RGB PNGs)

| Module | Role | Size W×D×H (Blender) | Planned / Budget Tris | LOD Rule | Collision Proxy (excl. `.glb`) | Untextured `#FFFFFF` Slot |
|---|---|---|---:|---|---|---|
| `F6_25_AshenArchSegment` | Structural wall | `12.0×2.8×18.0` | `320 / 480` | Always visible | `Proxy_ArchWall` | `FlueEmberStrip` → `#B8381A` |
| `F6_25_EmberBrazierPillar` | Landmark prop | `3.2×3.2×11.5` | `276 / 400` | Hide > `120` studs | `Proxy_BrazierBase` | `BrazierEmberCore` → `#FF5C1C` |
| `F6_25_FurnaceFloorTile` | Structural floor | `12.0×12.0×0.8` | `200 / 320` | Always visible | `Proxy_FloorSlab` | `SlagChannelGlow` → `#B8381A` |
| `F6_25_CinderlockGateFrame` | F25 approach gate | `16.0×4.0×20.0` | `376 / 560` | Always visible | `Proxy_GateJambL`/`R` | `GateRuneSeal` → `#E85A3A` |
| `F6_25_SlagChainBarrier` | Edge barrier prop | `8.0×1.0×3.8` | `220 / 320` | Hide > `120` studs | `Proxy_Barrier` | — |

**Textures:** `basalt_ash_albedo.png`, `forged_iron_albedo.png`, `slag_grate_albedo.png`, `f6_25_shared_roughness.png`. Zero yellow/gold enemy tell hexes.

---

## 3. Commands
```sh
python3 assets/blender/gemini/validate_f6_25_env_kit.py
python3 assets/blender/gemini/f6_25_env_kit.py --print-manifest-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f6_25_env_kit.py -- \
  --out-dir /tmp/ascend-test/f6_25_env_kit --seed 2026 --only all
```
