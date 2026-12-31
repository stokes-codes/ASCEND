# COS-02 — 10 Robux-Exclusive Purely Visual Cosmetics Batch

- **Author:** ASCEND Gemini (`VFX-01` / Lead ART Production)
- **Spec:** Claude `#8241065977` (Order C)
- **Status:** `OFFLINE_PASS_UNTESTED_IN_BLENDER` (pure-Python verified; not yet executed in Blender 5.3.1 or Roblox Studio)
- **Strict Separation:** Zero ID/silhouette overlap with **COS-01 (#195, 30 earned-only items)**. Every item carries `source = "Robux"`, `soldIndividually = true`, `isRandomBox = false`, `productIdPlaceholder = 0` (no real products or prices until Joshua creates them).

## Guardrails

- `containsStatBonus = false`, `changesHitbox = false`, `changesCombatTiming = false`, `obscuresCombatWarnings = false`, `containsFalseSummitReveal = false` on all 10 items.
- Zero random boxes for Robux. Zero `.luau`, zero animation clips, zero contract edits, zero deprecated hexes.
- Box-projected UVs (`scale = 0.6`), `15` seamless `256×256` PBR PNGs (`7` body albedo + `7` body roughness + `1` shared `cos02_brushed_trim_roughness.png`), wired `Principled BSDF` nodes (`Metallic = 0.82` trim), `bpy.ops.file.pack_all()`.

## Complete 10-Item Catalog (`1,844` built 3D tris + `3` VFX RGBA PNGs)

| `cosmeticId` | Set | Display Name | Category | Slot | Tris / Spec | Palette (`body`, `trim`, `accent`) |
| --- | --- | --- | --- | --- | --- | --- |
| `rbx_vip_sovereign_cape` | VIP Sovereign | Sovereign Crown Mantle | `cape` | `BackAttachment` | 252 tris | `#2D2538, #D8C496, #B8D4FF` |
| `rbx_vip_sovereign_halo` | VIP Sovereign | Sovereign Sunburst Halo | `halo` | `HatAttachment` | 400 tris | `#3B314A, #D8C496, #B8D4FF` |
| `rbx_vip_sovereign_aura` | VIP Sovereign | Sovereign Astral Aura | `aura` | `RootAttachment` | `rbx_vip_sovereign_aura.png` (8 p/s mobile, 0 lights) | `#2D2538, #D8C496, #B8D4FF` |
| `rbx_vip_sovereign_sword` | VIP Sovereign | Sovereign Broadblade | `sword_skin` | `SwordSkin` | 196 tris | `#3A3246, #D8C496, #B8D4FF` |
| `rbx_eclipse_seraph_cape` | Eclipse Seraph | Eclipse Pinion Wings | `cape` | `BackAttachment` | 184 tris | `#2B3044, #CBD6E8, #78CEFF` |
| `rbx_eclipse_seraph_trail` | Eclipse Seraph | Eclipse Crescent Trail | `trail` | `WeaponTrail` | `rbx_eclipse_seraph_trail.png` (0.22s lifetime, 1 ribbon) | `#2B3044, #CBD6E8, #78CEFF` |
| `rbx_eclipse_seraph_sword` | Eclipse Seraph | Eclipse Star Sabre | `sword_skin` | `SwordSkin` | 240 tris | `#313850, #CBD6E8, #78CEFF` |
| `rbx_abyssal_pyre_cape` | Abyssal Pyre | Abyssal Pyre Shroud | `cape` | `BackAttachment` | 304 tris | `#2E1E24, #A87C68, #FF4A6E` |
| `rbx_abyssal_pyre_trail` | Abyssal Pyre | Abyssal Pyre Trail | `trail` | `WeaponTrail` | `rbx_abyssal_pyre_trail.png` (0.24s lifetime, 1 ribbon) | `#2E1E24, #A87C68, #FF4A6E` |
| `rbx_abyssal_pyre_sword` | Abyssal Pyre | Abyssal Sawblade | `sword_skin` | `SwordSkin` | 272 tris | `#332228, #A87C68, #FF4A6E` |

## Commands
```bash
python3 assets/blender/gemini/validate_cos02_robux_cosmetics.py
python3 assets/blender/gemini/cos02_robux_cosmetics.py --print-catalog-json
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/cos02_robux_cosmetics.py -- \
  --out-dir /tmp/ascend-test/cos02_robux_cosmetics
```

## Asset Provenance
100% original procedurally generated meshes, VFX sprites, and PBR maps authored by ASCEND Gemini (`cos02_robux_cosmetics.py`). Zero third-party assets, zero uploads, zero paid products created.
