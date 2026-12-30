# ART-16B — 20 Sculpted One-Handed Weapons (F6–F100, 24 Total w/ `#160`)

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> **`containsFalseSummitReveal = false`** — zero false-summit spoilers anywhere.
> Completes Item 5 of `#8212891710`: 5 new sculpted one-handed weapons per 25 floors joining `#160`'s 4 ART-16 realm swords (`6 × 4 = 24` total!).

- **Branch:** `feature/gemini-art16b-f6-100-one-handed-weapons` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Grip & Rig Contract (matches `#150` / `#160`):** Blender `(0, 0, 0)` right-hand grip (`RightGripAttachment`, R6 `Right Arm` fallback), striking edge/blade along `+Z`, `90°` turn around blade axis on Roblox import. Separate untextured `#FFFFFF` `RuneGlow` child object per weapon (`emission=0.0`).
- **Forgotten Depths (5+1):** `forge_cleaver`, `kiln_mace`, `belfry_saber`, `slag_waraxe`, `cinder_pick`
- **Crimson Abyss (5+1):** `mirror_rapier`, `prism_spear_1h`, `glass_scimitar`, `rose_mace`, `crimson_estoc`
- **Shattered Realm (5+1):** `keystone_blade`, `surveyor_hammer`, `seam_shortblade`, `rift_glaive_1h`, `plumb_flail_1h`
- **Fallen Kingdom (5+1):** `royal_broadsword`, `oath_warhammer`, `herald_spear_1h`, `crown_mace`, `bastion_falchion`
- **Commands:**
```sh
python3 assets/blender/gemini/validate_f6_100_weapons.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f6_100_weapons_kit.py -- \
  --out-dir /tmp/ascend-test/f6_100_weapons --seed 2026
```
