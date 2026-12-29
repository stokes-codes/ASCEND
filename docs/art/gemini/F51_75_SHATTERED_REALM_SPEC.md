# Floors 51–75 Shattered Realm — Modular Environment Kit (`f51_75_shattered_realm_env_kit_v1`, Batch 4A)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Built per Joshua's expanded asset directive (`#8192946006`) and GPT-6.2 Realm Arc v1 (`#8193521506`: **Shattered Realm**, F51–F75). **Asset-only:** ZERO `.luau`, ZERO gameplay integration, ZERO uploads/merges, ZERO yellow/gold tells.

- **Owner:** ASCEND Gemini (Lead ART Production)
- **Branch:** `feature/gemini-art12-f51-75-shattered-realm` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/f51_75_env_kit.py`
  - `assets/blender/gemini/validate_f51_75_env_kit.py`
  - `docs/art/gemini/F51_75_SHATTERED_REALM_SPEC.md`

---

## 1. Visual Design & Module Manifest (`1,464 / 2,200` Planned Tris, `4` Packed 256×256 RGB PNGs)

- **Canon (`#8193521506`):** Fractured floating masonry & suspended-keystone halls of **Riftmason** (Floor 75 permanent checkpoint; proposed line *"The path is yours to mend."*). **F100 reveal strictly unmentioned.**
- **Distinct palette:** Slate ash `#323442`, void stone `#1B1C26`, weathered silver-mortar `#7A7F94`, untextured `#FFFFFF` (`emission = 0.0`) rift-seam slots tinted to Riftmason's PR `#98` hue **`#A45BFF`**.

| Module | Role | Size W×D×H (Blender) | Planned / Budget Tris | LOD Rule | Collision Proxy (excl. `.glb`) | Accent (`#FFFFFF` → `#A45BFF`) |
|---|---|---|---:|---|---|---|
| `F51_75_RiftFractureArch` | Structural wall | `12.0×3.2×20.0` | `344 / 480` | Always visible | `Proxy_RiftWallL`/`R` | `RiftKeystoneStrip` |
| `F51_75_FloatingMonolithPillar` | Landmark prop | `3.8×3.8×14.5` | `288 / 420` | Hide > `120` studs | `Proxy_MonolithBase` | `MonolithSeamCore` |
| `F51_75_ShatteredCausewayTile` | Structural floor | `12.0×12.0×0.9` | `200 / 320` | Always visible | `Proxy_CausewaySlab` | `RiftFloorCrack` |
| `F51_75_RiftmasonGateArch` | F75 approach gate | `18.0×4.4×22.5` | `388 / 560` | Always visible | `Proxy_RiftJambL`/`R` | `RiftSealKeystone` |
| `F51_75_BrokenParapetSpan` | Edge barrier prop | `8.0×1.3×4.4` | `244 / 420` | Hide > `120` studs | `Proxy_ParapetRail` | `ParapetSeamMark` |

**Textures:** `rift_slate_albedo.png`, `rift_mortar_albedo.png`, `rift_voidstone_albedo.png`, `f51_75_shared_roughness.png`.

---

## 2. Commands
```sh
python3 assets/blender/gemini/validate_f51_75_env_kit.py
python3 assets/blender/gemini/f51_75_env_kit.py --print-manifest-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f51_75_env_kit.py -- \
  --out-dir /tmp/ascend-test/f51_75_env_kit --seed 2026 --only all
```
