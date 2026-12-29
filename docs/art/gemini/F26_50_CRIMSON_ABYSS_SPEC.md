# Floors 26–50 Crimson Abyss — Modular Environment Kit (`f26_50_crimson_abyss_env_kit_v1`, Batch 3A)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Built per Joshua's expanded asset directive (`#8192946006`) and GPT-6.2 Realm Arc v1 (`#8193521506`: **Crimson Abyss**, F26–F50). **Asset-only:** ZERO `.luau`, ZERO gameplay integration, ZERO uploads/merges, ZERO yellow/gold tells.

- **Owner:** ASCEND Gemini (Lead ART Production)
- **Branch:** `feature/gemini-art10-f26-50-crimson-abyss` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/f26_50_env_kit.py`
  - `assets/blender/gemini/validate_f26_50_env_kit.py`
  - `docs/art/gemini/F26_50_CRIMSON_ABYSS_SPEC.md`

---

## 1. Visual Design & Module Manifest (`1,464 / 2,200` Planned Tris, `4` Packed 256×256 RGB PNGs)

- **Canon (`#8193521506`):** Ruined crystal court of **Glasscrown** (Floor 50 permanent checkpoint; proposed line *"Power has a price."*). **F100 reveal strictly unmentioned.**
- **Distinct palette:** Obsidian `#2A2434` / `#191522`, quartz trim `#8D86A0`, untextured `#FFFFFF` (`emission = 0.0`) crystal slots tinted to Glasscrown's PR `#98` hue **`#E04A7A`**.

| Module | Role | Size W×D×H (Blender) | Planned / Budget Tris | LOD Rule | Collision Proxy (excl. `.glb`) | Accent (`#FFFFFF` → `#E04A7A`) |
|---|---|---|---:|---|---|---|
| `F26_50_CrystalFacetArch` | Structural wall | `12.0×3.0×19.0` | `332 / 480` | Always visible | `Proxy_CrystalWall` | `CrystalVeinStrip` |
| `F26_50_CrimsonPrismSpire` | Landmark prop | `3.6×3.6×13.5` | `288 / 420` | Hide > `120` studs | `Proxy_PrismBase` | `PrismShardCore` |
| `F26_50_ObsidianCourtTile` | Structural floor | `12.0×12.0×0.8` | `200 / 320` | Always visible | `Proxy_CourtSlab` | `CrystalFissure` |
| `F26_50_GlasscrownGateArch` | F50 approach gate | `17.0×4.2×21.5` | `388 / 560` | Always visible | `Proxy_GlassJambL`/`R` | `GlassSealShard` |
| `F26_50_ShatteredBalustrade` | Edge barrier prop | `8.0×1.2×4.2` | `256 / 420` | Hide > `120` studs | `Proxy_GlassRail` | `RailPrismTick` |

**Textures:** `obsidian_court_albedo.png`, `quartz_trim_albedo.png`, `crimson_crystal_albedo.png`, `f26_50_shared_roughness.png`.

---

## 2. Commands
```sh
python3 assets/blender/gemini/validate_f26_50_env_kit.py
python3 assets/blender/gemini/f26_50_env_kit.py --print-manifest-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f26_50_env_kit.py -- \
  --out-dir /tmp/ascend-test/f26_50_env_kit --seed 2026 --only all
```
