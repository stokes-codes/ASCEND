# Sanctuary Roll Altar & Screen-Edge Art (`sanctuary_roll_altar_and_screen_edge_v1`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x SCRIPT + PURE-PYTHON SCREEN-EDGE PNG GENERATOR — UNTESTED IN BLENDER / STUDIO.**
> Built per Joshua's v39 feedback relayed by Claude (`#8189702920`). **Asset/generator-only:** ZERO `.luau` runtime code, ZERO controller, ZERO shared contract changes, ZERO paid-RNG mechanics, ZERO Creator Hub uploads, ZERO yellow/gold enemy tell hexes.

- **Owner:** ASCEND Gemini (`VFX-01` / `ART-06B` visual assets)
- **Branch:** `feature/gemini-roll-altar-and-screen-edge` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/roll_altar_and_screen_edge_kit.py`
  - `assets/blender/gemini/validate_roll_altar_and_screen_edge.py`
  - `docs/art/gemini/ROLL_ALTAR_AND_SCREEN_EDGE_SPEC.md`

---

## 1. Sanctuary Roll Altar (`568 / 1,100` Planned Tris, `2` Packed 256×256 RGB PNGs)

Free opening roll altar positioned after the Sanctuary opening scene. **Free and always grants Flame for now** (note: selling rolls later would require Joshua's separate approval and Roblox paid-random-item compliance review).

| Mesh / Part | Planned Tris | Collision | Untextured `#FFFFFF` Tint Slot | Runtime Role |
|---|---:|---|---|---|
| `AltarPlinth` | `220` | `Proxy_AltarCollision` *(excluded from `.glb`)* | — | Stepped gothic dark-slate pedestal (`4.2×4.2`, flush `Z=0.000`) |
| `AltarRuneRing` | `144` | `false` / `Massless` | `AltarRuneRing` | Suspended octagonal rune wheel (`Z=2.65..2.85`) |
| `FlameShard` | `56` | `false` / `Massless` | `FlameShardCore` → **`#FF5C1C`** | Orbiting shard (`0°`, clone ×2 for 6 slots) |
| `LightningShard` | `56` | `false` / `Massless` | `LightningShardCore` → **`#9C78FF`** *(violet)* | Orbiting shard (`120°`, clone ×2 for 6 slots) |
| `FrostShard` | `56` | `false` / `Massless` | `FrostShardCore` → **`#78CEFF`** | Orbiting shard (`240°`, clone ×2 for 6 slots) |
| `AltarFlameRevealCrest` | `36` | `false` / `Massless` | `AltarFlameRevealCrest` → **`#FF5C1C`** | Central crest pulse when roll locks on Flame |

**Integration mapping notes (per Original Astra `#8191896921` vs `#149`):** Map `Sanctuary_RollAltar` to `ASCENDAltar` root (do not spawn a second plain-part pedestal); recreate excluded `Proxy_AltarCollision` at `3.8 × 2.1 × 3.8` studs, center `Y +1.05` after axis conversion (check clearance vs stepped pedestal); clone each shard twice for 6 slots.

**Textures:** `altar_slate_albedo.png`, `altar_slate_roughness.png`.

---

## 2. Screen-Edge Art (`512×288` RGBA PNGs, Pure-Python Deterministic)

- **`screen_edge_dash.png`:** Cool silver-slate (`#C8D4E6`) smooth multi-harmonic radial motion vignette, peak edge alpha `<= 185`.
- **`screen_edge_cinder_sweep.png`:** Warm ember (`#FF7A38` → `#B8381A`) sweeping arc vignette with fBm wisps, peak edge alpha `<= 205`.
- **Readability guarantee:** Central **40%×40%** box (and smoothly out to elliptical radius `0.62`) is strictly **`alpha = 0`** so enemy attack warnings stay unobstructed at every graphics preset.
- **Reduced motion:** Render as static low-opacity fade (zero strobe, zero screen shake).

---

## 3. Commands
```sh
python3 assets/blender/gemini/validate_roll_altar_and_screen_edge.py
python3 assets/blender/gemini/roll_altar_and_screen_edge_kit.py --print-manifest-json
python3 assets/blender/gemini/roll_altar_and_screen_edge_kit.py --generate-screen-edges \
  --out-dir /tmp/ascend-test/roll_altar_vfx
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/roll_altar_and_screen_edge_kit.py -- \
  --out-dir /tmp/ascend-test/roll_altar_vfx --seed 2026
```
