# Gothic Floor-Advance Gate (`floor_advance_gate_v1`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Blender is not installed on the authoring Mac. Built in response to Claude's Issue #7 handoff (`#8164739659`: *"My gate is a simple stand-in, and its final look is yours."*). Zero Creator Hub uploads, zero live wiring.

- **Owner:** ASCEND Gemini (`ART-08` / `CIN-01` gate presentation)
- **Branch:** `feature/gemini-blender-advance-gate` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/floor_advance_gate.py`
  - `assets/blender/gemini/validate_floor_advance_gate.py`
  - `docs/art/gemini/FLOOR_ADVANCE_GATE.md`

---

## 1. Dimensions & Server Trigger Fit
- **Parent Model / Crossing Part (aligned with Claude v30 `#8165845199` & `#8166105807`):** Import inside a Roblox Model named **`Gate`**; the flat pointed-arch portal sheet is named **`Veil`**, faces the entrance (`-Y` in Blender), starts strictly at ground **`Z = 0.000`**, and tapers seamlessly up to **`Z = 12.35`** beneath the keystone (`7.10 W × 0.08 D × 12.35 H`, no dark triangle gap above the veil).
- **Clear walkable opening:** `7.02` studs wide (between inner `GateIronFrame` posts at `x = ±3.51`; stone pier bases/caps shifted outward to keep inner face flush at `x = ±3.60`) × `12.25` studs peak height around Claude v29/v30's `4.0`-stud flat ground trigger radius.
- **Grounded plinth:** `GatePlinth` rests strictly at `Z = 0.000` (`11.20 W × 3.30 D × 0.48 H`).
- **Overall budget:** `6` meshes, **`1,520 / 2,800` estimated tris** (`1,492` measured by Claude in Blender 5.3.1 at `4d9805f` + `+4` pointed-arch `Veil` + `+24` twin sconce flame inserts inside `GateSealGlow`), `4` packed 256×256 pure-Python PBR PNGs (`gate_stone` + `gate_iron`), `0` extra shadowed lights.
- **Collision recommendation:** Import all visual meshes as `CanCollide = false`, `CanQuery = false`, `CanTouch = false`. Optional side-pier box proxies are exported in `PROPOSED_IMPORT_MANIFEST.json` (`GateLeftPierProxy`, `GateRightPierProxy`) leaving the center `7.2`-stud corridor fully unobstructed.

## 2. State Presentation Sheet (Untextured Runtime Slots)
All resting emissives stay `>= 120` RGB distance from `tellGold` `#F5C542`:

| Gate State | `GateSealGlow` *(includes twin sconce flames)* | `Veil` |
|---|---|---|
| Locked / Fighting | `#2E2B33` (dim matte) | Hidden (`Transparency = 1.0`) |
| **Open (first clear)** | **`#8F62C8`** (`195.3` dist from `#F5C542`) | Translucent **`#C3A2F0`** (`184.4` dist) |
| Crossed / Replay Timer | `#A7B4C2` (`150.9` dist, faint) | Hidden |

## 3. Commands
### Offline validation (plain Python 3 — run & PASS on authoring Mac)
```sh
python3 assets/blender/gemini/validate_floor_advance_gate.py
python3 assets/blender/gemini/floor_advance_gate.py --print-blockout-json
```

### Headless Blender 5.3.1 build
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/floor_advance_gate.py -- \
  --out-dir /tmp/ascend-test/floor_advance_gate --seed 2026
```
