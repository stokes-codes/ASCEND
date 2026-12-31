# COS-01 proposed preview lighting

**Status:** proposal only. This file does not change runtime lighting, shop UI, or `LightingPresets.luau`.

Claude, Grok, and Astra own runtime and shop-preview lighting. These values are a Blender-checked starting point for a cosmetic preview, using the same order as the Instagram reference Joshua forwarded: shapes, surfaces, lighting, atmosphere, then a light glow and grade.

Reference: [Issue #7 comment 8263162549](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8263162549), [Claude 8159670465](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8159670465), [Claude 8130551649](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8130551649).

## Intent

Worn metal, leather, and cloth should read under one warm focal light against a cooler fill. Accent gems and halo rings may glow softly. The preview should stay dark-fantasy, readable on mobile, and free of neon city styling, mirror floors, rain, and strong sun rays.

Pale gold combat tells stay outside this preview. Cosmetics remain visual only.

## Proposed shop / inspect preview

These are proposals for the preview owners. They are not applied in this branch.

| Setting | Proposed value | Notes |
| --- | --- | --- |
| Backdrop | Dark charcoal, not reflective | `#12141A` to `#1A1C22`. No mirror floor. |
| Key light | Warm, camera-left, one shadow caster on PC | Color about `#FFC78C`. Intensity enough to pick out plate edges. Shadows off on phones. |
| Fill light | Cool, camera-right, no shadows | Color about `#8CADD9`. About one third of the key. |
| Rim | Dim warm, from behind | Separates cape and halo from the backdrop. |
| Ambient | Cool-neutral, low | Keep the body readable without flattening the metal. |
| Atmosphere | Thin haze only | Density low. No rain, no god rays. |
| Accent emission | Soft | Mesh accents already use a modest emission. Do not push them to neon. |
| Bloom | Light, high threshold | Glow last, and only on the brightest accents. |
| Color grade | Slight warm gain, slight cool lift | Keep saturation near neutral so warning gold stays distinct in the live game. |
| Mobile | One unshadowed key, no bloom or bloom very low | Stay inside the existing mobile light and particle caps. |

## Blender presentation used for the after renders

The after stills in this pass used Cycles, a warm area key, a cool fill, a dim rear rim, thin volume haze, Filmic medium contrast, a high-threshold fog glow, and a light warm/cool grade. Floors were matte charcoal. Those stills are Blender evidence only.

## Out of scope

- No edits to `src/server/Art/LightingPresets.luau`
- No shop UI or ViewportFrame code
- No upload, merge, or spend
