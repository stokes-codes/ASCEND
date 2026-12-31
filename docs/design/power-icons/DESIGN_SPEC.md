# Power activation icon redesign — concept spec

Status: **concept only**. Not wired into Luau. No Roblox upload. No Studio playtest.

The owner chose painted art for the inner icon artwork. Revision 3 is the current hero set, in `painted/`. Revision 2 engraved vectors stay in this folder as an alternate. The first SVGs stay in `svg-v1/`.

## Painted art — revision 3

Pipeline:

1. `painted/source.jpg` is the painted source sheet: eight hero scenes in a 4×2 grid.
2. `painted/build.py` crops each scene, fits it into an octagonal chipped iron bezel, and writes the three states.
3. Masters land in `painted/png/<power>_<state>_512.png` and `_256.png`.
4. `painted/preview-sheet-rev3.png` shows Ready, Cooldown, and Locked at 128 px and 48 px, plus a grayscale 48 px check.

Hero powers in this pass: Flame, Frost, Lightning, Basic, Dodge, Parry, Block, Sweep.

Polish applied on top of the delivered pack:

- Flame is cropped from the top of its cell so the fire tip stays in frame.
- Dodge is brightened and given a little more contrast so the cloak reads at 48 px.
- Cooldown is darker, with a stronger radial sweep and a brighter leading edge.

States:

- **Ready.** Full painting, ember rim on the inner lip.
- **Cooldown.** Desaturated and darkened, with a radial sweep shadow from 12 o'clock and a light leading edge.
- **Locked.** Painting darkened, with an iron strap and seal plate built into the bezel.

Sizes: 512 px master, 256 px upload candidate, 48 px mobile check. Transparent outside the bezel.

The 11 non-hero powers still need painted art in this same style: Hearthstep, Pyre Ring, Ashen Verdict, Volt Dash, Static Needle, Chain Flash, Stormstride, Frost Bolt, Rime Field, Iceguard, and Stillheart. Until those paintings exist, revision 2 remains the alternate for the full set.

## Revision 2 — engraved alternate

Owner feedback on the first pack: the icons still read as AI / vibe-coded. Revision 2 replaced that pass with engraved iron relief. It is kept as an alternate, not the chosen direction.

This pack is review art for the HUD ability buttons. It follows `src/client/UI/Slice0UITheme.luau`. It does not copy Diablo IV or any other game. Astra remains the owner-assigned implementer for live HUD wiring.

## What the first pack got wrong

Verified against `preview-sheet-v1.png`:

- Each power was a centered clip-art glyph on the same rounded tile.
- Shapes were symmetric and geometric.
- Fills were flat, with one bright accent.
- Some marks were thin line art and others were filled plates.
- Flame, sword, ring, and hex lattice read as stock motifs.
- Locked used a small bar badge laid on top of the tile.

## Illustration language

One treatment for the set: **engraved iron relief**.

- Light comes from the upper left.
- Forms are cut with hatch that stays inside the shape.
- Grain sits on the iron and in the well.
- Compositions are slightly asymmetric and often crop the well.
- No neon, no bloom, no emoji flame, no single jewel dot as the identity.

The frame is an ASCEND bezel, not a rounded square:

- Chamfered iron plate with unequal corner cuts.
- A chip bitten from the upper-right iron.
- Four rivets of slightly different size.
- Inner lip carries a muted element tint: warm iron for Flame, cold iron for Frost, pale iron for Lightning, steel with a trace of gold for the shared actions.
- Ready adds a faint ember rim on the well.

## Palette

Values stay on `Slice0UITheme.paletteRgb`. Element color is earthy and secondary to the silhouette.

| Token | RGB | Use |
|---|---|---|
| `obsidian` | 10, 9, 12 | sheet and well |
| `charcoal` | 22, 20, 24 | sheet bands |
| `recess` / `shadow` | 6, 5, 8 / 8, 6, 10 | cooldown shade, locked darkening |
| `silver` / `silverDeep` | 186, 190, 198 / 92, 96, 108 | iron and blades |
| `pearl` / `ivory` | 236, 234, 228 / 246, 240, 228 | lit edges |
| `ember` / `gold` | 232, 122, 48 / 206, 168, 78 | Flame and Sweep, kept muted |
| `crimsonDeep` | 92, 18, 26 | Flame shadow |
| `sapphireDeep` | 20, 44, 92 | Frost and Lightning shadow |
| `locked` | 86, 80, 96 | chains and seal strap |
| `slate` / `muted` | 36, 33, 40 / 156, 152, 160 | stone and worn cloth |

## Hero scenes

These eight were redrawn as small moments. Silhouette still has to read at 48 px and in grayscale.

| Power | Scene | 48 px read |
|---|---|---|
| Flame | Uneven fire rising from a hatched brazier, tallest tongue off-center | Vertical fire mass |
| Frost | Three unequal shards breaking from a cracked slab, one shard in shadow | Tall crystal cluster |
| Lightning | A strike splitting an iron spike, bolt entering from the cropped top | Jagged vertical strike |
| Basic | Sword mid-cut, fuller lit, grip and pommel low left, tip toward the rim | Single diagonal blade |
| Dodge | Cloak cropped on the left, three unequal cuts, shoulder leading right | Rightward motion |
| Parry | Worn ring set low, blade catching the rim from the upper right | Ring plus crossing blade |
| Block | Shield with thickness, ridge, worn boss, impact scar on the lit side | Broad shield mass |
| Sweep | Two tapered blades crossing over a burning arc that leaves the right rim | X over a crescent |

## Remaining powers

Hearthstep, Pyre Ring, Ashen Verdict, Volt Dash, Static Needle, Chain Flash, Stormstride, Frost Bolt, Rime Field, Iceguard, and Stillheart still need painted art in the revision 3 style. Revision 2 engraved scenes remain the alternate for those eleven.

## State rules

**Ready.** Full engraved detail. Faint ember rim on the well. Key label stays outside the icon.

**Cooldown.** The icon is desaturated and darkened. A radial shadow sweeps from 12 o'clock across the well. The silhouette stays readable. The HUD can still draw its own seconds label.

**Locked.** The whole icon is darkened. Chain links and a riveted iron strap are drawn into the lower bezel. There is no separate badge floating over the art. The power remains recognizable.

Stun stays a HUD fade. It is not a fourth master.

## Export sizes

| Use | Size | File |
|---|---|---|
| Master | 512×512 PNG | `png/512/<power>-<state>.png` |
| Upload / HUD source | 256×256 PNG | `png/256/<power>-<state>.png` |
| Mobile check | 48×48 | shown on the preview sheet |
| Preview | sheet | `preview-sheet.png` |

Transparent outside the bezel. The painter `paint_icons.py` is the source of truth. SVG is kept only as the archived first pass in `svg-v1/`, because flat SVG fills could not carry the engraving.

## Roblox wiring (proposal only)

After Joshua approves a set, and only on the branch that owns the HUD files:

1. Upload the 256 px PNGs. Record asset ids. Do not upload from this concept branch.
2. Keep action ids and keybinds.
3. Show the matching state image in the existing ability slot. Fall back to the current Frame icon if an id is missing.
4. Leave keybind pills and the seconds label in place. The cooldown master already carries a sweep, so the HUD sweep can stay subtle or be reduced after a Studio check.

No remote, contract, or timing change.

## Files

- `painted/` — revision 3 painted hero set, source sheet, builder, and preview
- `png/512/` and `png/256/` — revision 2 engraved masters, kept as alternate
- `preview-sheet.png` — revision 2 sheet
- `preview-sheet-v1.png` — first pack
- `svg-v1/` — first-pack SVGs
- `paint_icons.py` — revision 2 painter
- `render_preview.py` — revision 2 sheet

```bash
python3 docs/design/power-icons/painted/build.py
python3 docs/design/power-icons/paint_icons.py
python3 docs/design/power-icons/render_preview.py
```

## Out of scope

- Luau HUD edits
- Asset upload
- Merge
- Changing Astra’s file ownership
