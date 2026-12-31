# COS-02 — 10 Robux-Exclusive Purely Visual Cosmetics Batch (V2)

- **Author:** ASCEND Gemini (`VFX-01` / Lead ART Production)
- **Specs:** Claude `#8241065977` (Order C) · Claude Blender 5.3.1 review `#8241780154` (sculpted layered capes ~500–600 tris)
- **Status:** `OFFLINE_PASS_UNTESTED_IN_BLENDER` (V2 cape sculpts offline-verified; halo & swords approved in Blender 5.3.1 and kept untouched)
- **Complete 10-Item Catalog (`2,708` built 3D tris + `3` VFX RGBA PNGs + `15` `256×256` PBR PNGs):**

| `cosmeticId` | Set | Display Name | Category | Slot | Tris / Spec | Palette (`body`, `trim`, `accent`) |
| --- | --- | --- | --- | --- | --- | --- |
| `rbx_vip_sovereign_cape` | VIP Sovereign | Sovereign Crown Mantle | `cape` | `BackAttachment` | 588 tris | `#2D2538, #D8C496, #B8D4FF` |
| `rbx_vip_sovereign_halo` | VIP Sovereign | Sovereign Sunburst Halo | `halo` | `HatAttachment` | 400 tris | `#3B314A, #D8C496, #B8D4FF` |
| `rbx_vip_sovereign_aura` | VIP Sovereign | Sovereign Astral Aura | `aura` | `RootAttachment` | `rbx_vip_sovereign_aura.png` (8 p/s mobile, 0 lights) | `#2D2538, #D8C496, #B8D4FF` |
| `rbx_vip_sovereign_sword` | VIP Sovereign | Sovereign Broadblade | `sword_skin` | `SwordSkin` | 196 tris | `#3A3246, #D8C496, #B8D4FF` |
| `rbx_eclipse_seraph_cape` | Eclipse Seraph | Eclipse Pinion Wings | `cape` | `BackAttachment` | 552 tris | `#2B3044, #CBD6E8, #78CEFF` |
| `rbx_eclipse_seraph_trail` | Eclipse Seraph | Eclipse Crescent Trail | `trail` | `WeaponTrail` | `rbx_eclipse_seraph_trail.png` (0.22s lifetime, 1 ribbon) | `#2B3044, #CBD6E8, #78CEFF` |
| `rbx_eclipse_seraph_sword` | Eclipse Seraph | Eclipse Star Sabre | `sword_skin` | `SwordSkin` | 280 tris | `#313850, #CBD6E8, #78CEFF` |
| `rbx_abyssal_pyre_cape` | Abyssal Pyre | Abyssal Pyre Shroud | `cape` | `BackAttachment` | 556 tris | `#2E1E24, #A87C68, #FF4A6E` |
| `rbx_abyssal_pyre_trail` | Abyssal Pyre | Abyssal Pyre Trail | `trail` | `WeaponTrail` | `rbx_abyssal_pyre_trail.png` (0.24s lifetime, 1 ribbon) | `#2E1E24, #A87C68, #FF4A6E` |
| `rbx_abyssal_pyre_sword` | Abyssal Pyre | Abyssal Sawblade | `sword_skin` | `SwordSkin` | 272 tris | `#332228, #A87C68, #FF4A6E` |

### V2 Cape Upgrade (`#8241780154`)
- `rbx_vip_sovereign_cape` (`588` tris): 2 layered deeply pleated royal drapes, heraldic center stole, uneven swallowtail hem.
- `rbx_eclipse_seraph_cape` (`456` tris): 2-tier curved feather-drape wing mantle flanking pleated twilight stole.
- `rbx_abyssal_pyre_cape` (`556` tris): deeply pleated tattered dark cloak + burned cowl layer + 3 glowing ember under-strips.

## Guardrails
- `source="Robux"`, `soldIndividually=true`, `isRandomBox=false`, `productIdPlaceholder=0`, zero overlap w/ `#195`, zero stats/hitbox/timing/warning obstruction, `reveal=false`, zero deprecated hexes.

### V3 Layer-Separation Fix (`#8242832596`)
- Unified all layered cloth sheets onto identical parallel `y_slope = 0.22` along world `-Z`, mathematically proving global clearance across ALL pairs:
  - `rbx_vip_sovereign_cape`: main→mantle `+0.0818 st`, mantle→stole `+0.1050 st`, main→stole `+0.2907 st`.
  - `rbx_eclipse_seraph_cape`: wings→capelets `+0.1087 st`, capelets→stole `+0.1600 st`, wings→stole `+0.3087 st`.
  - `rbx_abyssal_pyre_cape`: cloak→cowl `+0.0828 st`, cowl→ember ribbons `+0.1050 st`, cloak→ember ribbons `+0.2918 st` (all 3 ember ribbons moved **proudly OUTSIDE facing camera behind wearer**).

### V4 Pyre Ribbon Polish (`#8243400071`)
- Slimmed Pyre's 3 exterior ember ribbons to half width (`0.14 -> 0.08`) starting below the copper cowl (`z_top = -0.34`, `y_top = 1.04`, `y_slope = 0.22`) so the copper mantle stays fully uncovered while remaining cleanly outside the main dark cloak (`>= +0.045 st` plane-normalized Y clearance).

### V5 Eclipse Seraph Polish (Stacked Revision on Frozen `#199 @ 14d4a93` — Claude `#8246084790`)
- **`rbx_eclipse_seraph_cape` (`456 -> 552/700` tris):** Replaced the bright white center strip (which read like a necktie) with a dark cape-blue center panel (`mat_idx=0`, `y_top=1.085`, `width=0.40->0.60`) backed by a slightly wider thin pale-silver edge layer (`mat_idx=1`, `y_top=1.00`, `width=0.50->0.72`). All overlapping parallel `y_slope=0.22` cloth tiers stay strictly disjoint (`min norm_Y gap = +0.0530 st`).
- **`rbx_eclipse_seraph_sword` (`240 -> 280/420` tris):** Same pommel, grip, star-ring guard, curve, and size. Replaced round blade tubes with: (1) flattened dark-blue diamond blade (`mat_idx=0`), (2) crisp pale-silver outer cutting edge (`mat_idx=1`), and (3) one bright glowing `#78CEFF` ice line (`mat_idx=2`) proud on both `±Y` faces so it never buries inside the blade.
- Frozen PR `#199 @ 14d4a93` and all other COS-02 assets (VIP Sovereign, Abyssal Pyre, trails, aura, PBR PNGs) remain untouched. **Offline validator PASS; NOT YET RUN in Blender 5.3.1 / Studio.**
