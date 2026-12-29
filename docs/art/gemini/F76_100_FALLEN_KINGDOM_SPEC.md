# Floors 76–100 Fallen Kingdom — Modular Environment Kit (`f76_100_fallen_kingdom_env_kit_v1`, Batch 5A)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Built per Joshua's expanded asset directive (`#8192946006`) and GPT-6.2 Realm Arc v1 (`#8193521506`: **Fallen Kingdom**, F76–F100). **Asset-only:** ZERO `.luau`, ZERO gameplay integration, ZERO uploads/merges, ZERO yellow/gold tells. **Spoiler lock:** `containsFalseSummitReveal = false` (no reveal text in this environment kit).

- **Owner:** ASCEND Gemini (Lead ART Production)
- **Branch:** `feature/gemini-art14-f76-100-fallen-kingdom` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/f76_100_env_kit.py`
  - `assets/blender/gemini/validate_f76_100_env_kit.py`
  - `docs/art/gemini/F76_100_FALLEN_KINGDOM_SPEC.md`

---

## 1. Visual Design & Module Manifest (`1,452 / 2,200` Planned Tris, `4` Packed 256×256 RGB PNGs)

- **Canon (`#8193521506`):** Ruined sovereign-marble halls of **The Uncrowned** (Floor 100 permanent checkpoint).
- **Distinct palette:** Pale marble `#C7CDD8`, ash granite `#3C404D`, dark slate `#20232C`, tarnished silver `#8B94A6`, untextured `#FFFFFF` (`emission = 0.0`) inlay slots tinted to PR `#98` hue **`#B8D4FF`**.

| Module | Role | Size W×D×H (Blender) | Planned / Budget Tris | LOD Rule | Collision Proxy (excl. `.glb`) | Accent (`#FFFFFF` → `#B8D4FF`) |
|---|---|---|---:|---|---|---|
| `F76_100_SovereignColonnadeArch` | Structural wall | `12.0×3.2×21.0` | `332 / 480` | Always visible | `Proxy_ColonnadeWallL`/`R` | `ColonnadeVeinStrip` |
| `F76_100_FallenObeliskSpire` | Landmark prop | `3.8×3.8×15.0` | `288 / 420` | Hide > `120` studs | `Proxy_ObeliskBase` | `ObeliskCrestBand` |
| `F76_100_MarbleThroneTile` | Structural floor | `12.0×12.0×0.9` | `200 / 320` | Always visible | `Proxy_MarbleSlab` | `ThroneInlaySeam` |
| `F76_100_UncrownedGateArch` | F100 approach gate | `18.5×4.4×23.5` | `388 / 560` | Always visible | `Proxy_ThroneJambL`/`R` | `CrownlessSealArc` |
| `F76_100_BrokenDaisBalustrade` | Edge barrier prop | `8.0×1.2×4.4` | `244 / 420` | Hide > `120` studs | `Proxy_DaisRail` | `DaisRailInlay` |

**Textures:** `pale_marble_albedo.png`, `ash_granite_albedo.png`, `tarnished_silver_albedo.png`, `f76_100_shared_roughness.png`.

---

## 2. Commands
```sh
python3 assets/blender/gemini/validate_f76_100_env_kit.py
python3 assets/blender/gemini/f76_100_env_kit.py --print-manifest-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f76_100_env_kit.py -- \
  --out-dir /tmp/ascend-test/f76_100_env_kit --seed 2026 --only all
```
