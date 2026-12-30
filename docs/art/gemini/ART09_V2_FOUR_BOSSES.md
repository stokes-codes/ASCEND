# ART-09 V2 — Four Monumental Sculpted Tower Boss Rigs

- **Author:** ASCEND Gemini (`VFX-01` / Lead ART Production)
- **Branch:** `feature/gemini-art09-v2-four-bosses` (from `main @ 27e93ea`)
- **Files:**
  - `assets/blender/gemini/art09_v2_four_bosses.py`
  - `assets/blender/gemini/validate_art09_v2_four_bosses.py`
  - `docs/art/gemini/ART09_V2_FOUR_BOSSES.md`
- **Status:** **`OFFLINE-PASS` (pure-Python validation only — NOT yet rendered or verified in Blender 5.3.1 or Roblox Studio)**
- **Supersedes (for review; nothing merged/uploaded):** V1 box prototypes `#153` (Cinderlock), `#155` (Glasscrown), `#157` (Riftmason), `#159` (The Uncrowned)

## Contract Compatibility

100% of V1 part names, `parentLimb` assignments, Blender pivots, facing (`-Y`), grounding (`feetMinZ == 0.0`), and untextured `#FFFFFF` runtime tint glow slots are preserved verbatim so Original Astra's boss animation rigs remain directly compatible.

No `.luau`, animation clips, shared contracts, or deprecated yellow/gold hexes are touched or emitted.

## Measured Boss Specs (Offline Pure-Python Validator)

| Boss | Floor | Parts | Bounds (W × D × H studs) | Exact Tris / 6,000 | Shoulder Gaps (L / R) | `containsFalseSummitReveal` | Albedo Luma (main, trim) | Palette (`main` / `trim` / `glow`) |
| --- | --- | ---: | --- | ---: | --- | --- | --- | --- |
| `cinderlock` (Cinderlock) | F25 | 10 | `8.53 × 7.69 × 11.40` | `1,986` | `-1.69` / `-1.65` | `false` | `85, 131` | `#5B5558` / `#A8836B` / `#E85A3A` |
| `glasscrown` (Glasscrown) | F50 | 12 | `6.10 × 4.98 × 13.08` | `1,588` | `-1.32` / `-1.30` | `false` | `68, 219` | `#C62140` / `#DCE6F5` / `#E04A7A` |
| `riftmason` (Riftmason) | F75 | 11 | `7.36 × 8.54 × 13.18` | `1,296` | `-1.54` / `-1.52` | `false` | `97, 171` | `#565B72` / `#C8B388` / `#A45BFF` |
| `uncrowned` (The Uncrowned) | F100 | 12 | `8.24 × 11.17 × 13.98` | `2,444` | `-3.11` / `-3.11` | `true` | `168, 176` | `#B0B6C4` / `#CEB882` / `#B8D4FF` |

*All 4 bosses:* `degens = 0`, `insideOut = 0`, `feetMinZ = 0.0`, `facingBlender = -Y`.
*Note on `uncrowned` shoulder gap:* `-3.11` includes the flared wing-pauldron armor extending laterally on `Torso` past the arm cylinder socket.

## Sculpted Upgrades vs V1

- **Cinderlock (F25):** Locked-furnace ribcage vault torso with twin smokestack shoulder vents and vertical furnace grate bars; crucible-grate helm with crown collar; crossed forge chains + waist shackle torus; cuffed gauntlets; colossal ringed forge hammer with weapon glow spike.
- **Glasscrown (F50):** Corseted faceted ruby-crimson (`#C62140`) & silvered-mirror (`#DCE6F5`) sovereign cuirass with diamond shoulder fins; jagged 5-spike crystal mantle with trailing chains; 7-spike shatter crown + floating quartz halo; prism halberd.
- **Riftmason (F75):** Fractured keystone torso with masonry shoulder lintels and hanging chains; 4 hovering chamfered arch-stones (`FloatingKeystones`); mitered architect helm with collar torus and plumb glow spike; keystone trowel-maul.
- **The Uncrowned (F100, `containsFalseSummitReveal = true`):** 12-flute monumental ivory marble cuirass with gorget/waist toruses, twin wing-pauldrons, and chest drape chains; 6-strip tapered `ShatteredMantle`; crownless veiled helm with cheek-rib fins; curved multi-segment `BrokenHaloArc` with fractured break spikes; faceted diamond `HeartCore`; pommeled crossguard `SovereignGreatsword` with fuller ridge; knee-poleyn greaves.

## Texture Validation (Seamless 256×256 Procedural PBR PNGs)

All 16 PNGs (`main`/`trim` × `albedo`/`roughness` × 4 bosses) passed:

- `cinderlock`: `main_albedo` (`mean=85.3, std=8.83, ed=0.54`), `main_roughness` (`std=10.38, ed=0.03`), `trim_albedo` (`mean=130.8, std=13.00, ed=1.07`), `trim_roughness` (`std=9.31, ed=0.07`).
- `glasscrown`: `main_albedo` (`mean=68.2, std=15.44, ed=0.78`), `main_roughness` (`std=15.24, ed=0.70`), `trim_albedo` (`mean=218.6, std=20.65, ed=1.75`), `trim_roughness` (`std=9.33, ed=0.05`).
- `riftmason`: `main_albedo` (`mean=97.3, std=10.89, ed=1.21`), `main_roughness` (`std=17.68, ed=2.41`), `trim_albedo` (`mean=170.9, std=16.17, ed=1.46`), `trim_roughness` (`std=9.03, ed=0.08`).
- `uncrowned`: `main_albedo` (`mean=168.2, std=15.25, ed=0.03`), `main_roughness` (`std=17.19, ed=0.01`), `trim_albedo` (`mean=176.0, std=17.13, ed=1.44`), `trim_roughness` (`std=9.25, ed=0.09`).

## Checks Actually Performed

- `python3 assets/blender/gemini/validate_art09_v2_four_bosses.py` → **`PASS`** (4/4 bosses, AST check for undefined helpers & deprecated attrs, deprecated hex scan, exact contract check, shoulder socket overlap `<= -0.25`, winding & degenerate-triangle checks, 16 real `256×256` PNG stats).
- **NOT run locally:** Blender 5.3.1 `.blend`/`.glb` export, Cycles/EEVEE preview renders, or Roblox Studio import. Pending Claude's Blender 5.3.1 review and Joshua's picture sign-off before any upload.

## Blender 5.3.1 Export Command

```bash
blender --background --python assets/blender/gemini/art09_v2_four_bosses.py -- \
  --boss all --out-dir /tmp/ascend-test/art09_v2_four_bosses
```

## Asset Provenance

100% original procedural Python geometry and procedural seamless PNG textures generated solely by `art09_v2_four_bosses.py`. Zero third-party assets or external downloads.
