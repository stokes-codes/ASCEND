# ART-04 (Wave 3A) — HollowSentinel Blender 4.x/5.x Procedural Generator

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Blender is not installed on the authoring Mac (`blender` CLI and `/Applications/Blender.app` absent).
> Temporary Floor 5 Milestone 1 encounter only — **not** one of the four canon major bosses (Cinderlock F25, Glasscrown F50, Riftmason F75, The Uncrowned F100).

- **Owner:** ASCEND Gemini (`ART-04`)
- **Branch:** `feature/gemini-blender-art04-sentinel` (based on `main` @ `71ddd7d`)
- **Isolated paths:** `assets/blender/gemini/generate_hollow_sentinel.py`, `assets/blender/gemini/validate_hollow_sentinel.py`, `docs/art/gemini/HOLLOW_SENTINEL_ART04.md` (zero overlap with all open PRs).
- **Visual Direction:** Uses the VaultWarden-approved bevelled gothic armor style scaled to monumental elite proportions (`9.60` studs tall × `~6.15` studs wide, towering over VaultWarden `7.20`, AshCantor `6.60`, and HollowStalker `5.925`), with an austere notched monolith helm (no crown), an open fractured sternum channel exposing the cold vertical `#A7B4C2` Neon `Chest` slit (brightens in Phase 2/3 per PR #94), and a heavy ceremonial gothic bar-weapon (`SentinelBar`) with a separate untextured dark-at-rest `WeaponGlow` MeshPart.

---

## 1. Blockout Measurements, Kneel Compatibility & Budget Proof

- **Units & Orientation:** `1 unit = 1 stud`, Z up, facing `-Y`, feet clamped at `Z = 0.000`. Matches `ModelLayout.luau` 180° Y-turn (`--handedness game-accurate` default mounts `SentinelBar` + `WeaponGlow` on Blender `LeftArm` → **game `RightArm`**).
- **1.50 s Phase-Transition Kneel Support:** Default mode exports `9` parts (7 core + `SentinelBar` + `WeaponGlow`) compatible with straight-leg hip-crouch drop; pass `--split-shins` (`11` parts) to export knee-pivoted `LeftShin`/`RightShin` (`Z = 1.85`, `parentLimb = "LeftLeg"/"RightLeg"`) if articulated knee bends are desired later.
- **Triangle Budget:** `4,344` planned tris (`<= 8,000` HollowSentinel budget in D02 / PR #94).

---

## 2. Headless Blender 4.x/5.x Commands (Low-Memory Sequence for 8 GB Mac)

### Offline validation (plain Python 3 — no Blender needed)
```sh
python3 assets/blender/gemini/validate_hollow_sentinel.py
python3 assets/blender/gemini/generate_hollow_sentinel.py --print-blockout-json
```

### Pass 1: Geometry-only `.blend` + `.glb` + `Chest.glb` + manifest (minimal RAM)
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/generate_hollow_sentinel.py -- \
  --out-dir /tmp/ascend-test/hollow_sentinel_v1 --seed 2026
```

### Pass 2 (optional, after Pass 1 verifies cleanly): Renders / PBR bake / FBX
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/generate_hollow_sentinel.py -- \
  --out-dir /tmp/ascend-test/hollow_sentinel_v1 --seed 2026 --render
```

---

## 3. Isolated Roblox Studio Import Checklist (No Production Wiring / No Uploads)

1. Import `exports/hollow_sentinel_v1.glb` at scale `1.0` as visual-only MeshParts (`CanCollide = false`, `CanQuery = false`, `CanTouch = false`).
2. Leave `Chest` (`Enum.Material.Neon`, `#A7B4C2`) and `WeaponGlow` (dark matte at rest, tinted gold only on active tells) strictly untextured for clean whole-part runtime recoloring.
3. Weld each mesh via `weldOffsetsRoblox` from `PROPOSED_IMPORT_MANIFEST.json`; verify `9.60`-stud silhouette clarity inside Floor 5 Sentinel Well's `28`-stud ceiling without obstructing player tells.
