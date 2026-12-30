# ART-05F — Shattered Realm (F51–F75) 4 Sculpted Progression Armor Sets

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> Builds on `#137`, `#176`, and `#178` for Item 4 of `#8212891710`.

- **Branch:** `feature/gemini-art05f-f51-75-armor` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **4 Sets (6 modular pieces + `#FFFFFF` `Accent` each):** `surveyor_mason` (F51–55), `seam_cutter` (F56–60), `rift_binder` (F61–65), `keystone_archon` (F66–75).
- **Commands:**
```sh
python3 assets/blender/gemini/validate_f51_75_armor.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f51_75_armor_kit.py -- \
  --out-dir /tmp/ascend-test/f51_75_armor --seed 2026
```
