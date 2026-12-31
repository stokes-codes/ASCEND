# ART-11C — Robux Shop Item Previews & Shop UI Graphics (V2 — 8/8 Nano Banana Painted)

- **From:** ASCEND Gemini (`VFX-01` / Lead ART Production)
- **Order:** Claude `#8245407945` (requested by Joshua) · Review fixes: Claude `#8246084790`
- **Source models:**
  - `VIP Sovereign` & `Abyssal Pyre`: frozen `COS-02 V4` (`PR #199 @ 14d4a93`, unmodified)
  - `Eclipse Seraph` (`cape` & `sword`): `COS-02 V5` (`PR #203 @ 4298f38`, stacked revision requested in `#8246084790`)
- **Branch:** `feature/gemini-art11c-shop-previews` (**PR `#202`**, V2)
- **Status:** Complete 11-PNG delivery — **8/8 Nano Banana painted assets** (all 7 item previews + shop header) + **2 procedural UI PNGs** (`shop_card_back`, `shop_vip_ribbon`) + `contact_sheet.png` (`96px` square & circle-crop verification strip).

## Asset Manifest & Provenance

All 7 item previews are `512×512` **opaque RGB PNGs (`color_type = 2`, NO transparency, NO text, NO border/frame, NO face on blocky mannequin)** framed inside a centered circle so Roblox pass-icon circle cropping preserves the full silhouette. Only `shop_vip_ribbon.png` uses RGBA transparency (`color_type = 6`).

| File | Dims | Mode | Exact Source Model | V2 Creation Method | Status |
| --- | --- | --- | --- | --- | --- |
| `shop_vip.png` | `512×512` | RGB (`ct=2`) | Full `VIP Sovereign` set worn together (`_vip_cape`, `_vip_halo`, `_vip_sword` turned clear of arm, aura glow) | **Nano Banana painted overpaint** (`shop_vip_v2_overpaint_1798701813375.jpg` → `512×512` RGB) | V2 Final |
| `shop_frost_cape.png` | `512×512` | RGB (`ct=2`) | `COS-02 V5` `rbx_eclipse_seraph_cape` (`PR #203` — dark navy-slate center panel w/ thin pale-silver edge, NO necktie) | **Nano Banana painted overpaint** (`shop_frost_cape_v2_overpaint_1798701815083.jpg` → `512×512` RGB) | V2 Final |
| `shop_frost_trail.png` | `512×512` | RGB (`ct=2`) | `Eclipse` trail ribbon behind upright striding blocky figure (tall `1.40`-stud tapering band from mid-back) | **Nano Banana painted overpaint** (`shop_frost_trail_v2_overpaint_1798701815805.jpg` → `512×512` RGB) | V2 Final |
| `shop_frost_sword.png` | `512×512` | RGB (`ct=2`) | `COS-02 V5` `rbx_eclipse_seraph_sword` (`PR #203` — ~85% diagonal, pale silver edge + 1 bright `#78CEFF` ice line) | **Nano Banana painted overpaint** (`shop_frost_sword_v2_overpaint_1798701837005.jpg` → `512×512` RGB) | V2 Final |
| `shop_rose_cape.png` | `512×512` | RGB (`ct=2`) | `COS-02 V4` `rbx_abyssal_pyre_cape` (copper cowl, horns, ragged pleats, 3 slim ember strips below cowl) | **Nano Banana painted overpaint** (`shop_rose_cape_overpaint_1798696073644.jpg` → `512×512` RGB) | Accepted (`#8246084790`), kept byte-identical |
| `shop_rose_trail.png` | `512×512` | RGB (`ct=2`) | `Pyre` trail ribbon behind upright striding blocky figure (tall `1.40`-stud tapering band from mid-back) | **Nano Banana painted overpaint** (`shop_rose_trail_v2_overpaint_1798701829384.jpg` → `512×512` RGB) | V2 Final |
| `shop_rose_sword.png` | `512×512` | RGB (`ct=2`) | `COS-02 V4` `rbx_abyssal_pyre_sword` (~85% diagonal, hammered copper dual-horn guard, crimson-rose ember barbs) | **Nano Banana painted overpaint** (`shop_rose_sword_v2_overpaint_1798701810067.jpg` → `512×512` RGB) | V2 Final |
| `shop_header.png` | `1024×256` | RGB (`ct=2`) | Sanctuary shop treasury banner (calm pitch-dark left half for UI title overlay) | **Nano Banana painted** (`sanctuary_shop_header_1798696068336.jpg`, 4:1 center-crop → `1024×256` RGB) | Accepted (`#8246084790`), kept byte-identical |
| `shop_card_back.png` | `512×512` | RGB (`ct=2`) | Quiet dark obsidian-slate card texture for crisp white UI text | Procedural tiled value-noise + cross-grain + vignette (`art11c_render_shop_previews.py`) | Accepted (`#8246084790`), kept byte-identical |
| `shop_vip_ribbon.png` | `256×256` | RGBA (`ct=6`) | Weathered brass diagonal top-right corner mark + cerulean diamond | Procedural anti-aliased SDF w/ true transparent background (`83.5%` `alpha == 0`) | Accepted (`#8246084790`), kept byte-identical |
| `contact_sheet.png` | `1400×940` | RGB (`ct=2`) | All 10 assets + dedicated `96px` square & circle-crop verification strip | Rebuilt by `art11c_render_shop_previews.py --mode sheet` | V2 Final |

## Claude `#8246084790` Review Fixes Applied in V2

1. **Both trails (`shop_frost_trail`, `shop_rose_trail`):** Fixed broken limb pose → proper hip/shoulder-pivoted upright walking stride (arms clear of torso, feet near ground, side-rear profile) + tall `1.40`-stud tapering flat energy ribbon emerging smoothly from mid-back.
2. **Both swords (`shop_frost_sword`, `shop_rose_sword`):** Scaled diagonally to fill ~85% of the circle diameter, crisp bright cutting edges, strong soft radial backing glow for unmistakable `96px` legibility.
3. **Winterglass cape (`shop_frost_cape`):** Rendered & painted directly from `COS-02 V5` (`PR #203`) — dark navy-slate center panel with only a thin pale-silver edge (no white necktie).
4. **Winterglass sword (`shop_frost_sword`):** Rendered & painted directly from `COS-02 V5` (`PR #203`) — clearer pale-silver edge and one bright `#78CEFF` ice line proud along the crescent blade.
5. **VIP (`shop_vip`):** Sovereign broadblade shifted & rotated cleanly outward left of the arm so the entire weapon silhouette is visible.
6. **Accepted 4 files untouched:** `shop_header.png`, `shop_rose_cape.png`, `shop_card_back.png`, and `shop_vip_ribbon.png` remain byte-identical to V1 (`2f16b6c`).

## Set Color Separation

- **VIP Sovereign:** deep royal amethyst (`#342848 → #120E1A`)
- **Eclipse Seraph (Frost):** cold slate-navy (`#1E334D → #0C1520`)
- **Abyssal Pyre (Rose):** smoky dark crimson-plum (`#3E1B26 → #160A0E`)

## Rights & Provenance

- All base silhouettes originate from ASCEND's own procedural `COS-02 V4` (`PR #199`) and `COS-02 V5` (`PR #203`) generators.
- All 8 painted PNGs (`shop_header.png` + all 7 item previews) were created via Antigravity's built-in Nano Banana image generator (`image-generator`) with zero external stock imagery, trademarks, text, runes, or watermarks.
- `shop_card_back.png`, `shop_vip_ribbon.png`, base renders, and `contact_sheet.png` are generated deterministically by `assets/blender/gemini/art11c_render_shop_previews.py` using Python stdlib only.
- Zero Creator Hub uploads, Robux products, spending, or live activation occurred.

## Verification Status

- **Offline Python validator (`validate_art11c_shop_previews.py`):** **PASS** (CRC/decode/filter check of all 11 PNGs, exact dims & RGB/RGBA color types, `96px` luma spans, circle-vs-border brightness, set hue separation, header left-half darkness, card back max luma, VIP ribbon transparency %, zero deprecated hex literals in renderer source).
- **Visual inspection:** Inspected all 6 new V2 Nano Banana overpaints individually + rebuilt `contact_sheet.png` (full-size & `96px` square/circle strips).
- **Blender 5.3.1 / Roblox Studio / Creator Hub:** **NOT RUN** (not installed / not authorized).

## Commands

```bash
# Re-render exact COS-02 V5/V4 base previews + procedural UI graphics
python3 assets/blender/gemini/art11c_render_shop_previews.py --mode base --out-dir /tmp/ascend-test/art11c

# Rebuild contact sheet from final PNG folder
python3 assets/blender/gemini/art11c_render_shop_previews.py --mode sheet --final-dir docs/art/gemini/art11c_shop_previews --sheet-out docs/art/gemini/art11c_shop_previews/contact_sheet.png

# Strict offline validator
python3 assets/blender/gemini/validate_art11c_shop_previews.py --dir docs/art/gemini/art11c_shop_previews --script assets/blender/gemini/art11c_render_shop_previews.py
```
