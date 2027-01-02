# ART-17: Cliffside Bastion Lobby V2 — Roblox-Native Brief & Reference Board

> **Status:** V2.1 Gothic Visual Revision & Modular `.glb` Exports (per GPT-6.2 review & Joshua authorization `#8301697977`).  
> **Not live yet:** `src/shared/Bastion.luau`, `WorldBuilder`, `default.project.json`, and `assets/blender/IMPORT_MANIFEST.json` remain untouched on this branch.  
> **Honest verification note:** All renders in `assets/blender/bastion_v2_blockout/renders/` are **Blender EEVEE renders**, not Roblox Studio screenshots. Live Studio lighting, collision proxies, 20-player playtest feel, and mobile FPS remain on the human playtest checklist after owner approval.

---

## 1. Purpose

Upgrade ASCEND's Cliffside Bastion lobby from the flat V1 terrace (`144 × 100 studs`) and initial V2 blockout (`4.5/10` visuals, `8/10` layout) into a **finished, Roblox-native gothic dark-fantasy fortress lobby** (`116 × 92 studs`) suspended above billowing twilight clouds facing the **monumental Forsaken Tower**.

Primary references are **proven Roblox game lobbies**, not AAA realism:

| Roblox Reference | Pattern Adopted for ASCEND Bastion V2.1 | What We Deliberately Leave Out |
| --- | --- | --- |
| **Dungeon Quest** | Compact loadout-to-dungeon loop: portals ahead, recognizable medieval **Forge & Merchant** pavilion (gabled roof, weapon racks, armor stands) left, **Practice Yard** right. | Long side-corridors or hidden vendor menus. |
| **World // Zero** | Warm-vs-cool stylized fantasy craft, strong central **Keeper's Ascent Waystone** anchoring orientation toward the monumental **Forsaken Tower** horizon. | Overly saturated neon trims or empty terrain fields. |
| **Tower Defense Simulator (TDS)** | Central spawn branching immediately to clearly signed themed wings (`Campaign` vs. `Limitless`), with physical adjacent 1–4 pip party bays & off-route overlooks. | Flat plaza sprawl, modern bright colors, box queues. |
| **Swordburst 3** | Layered gothic fortress masonry, true carved pointed arches, varied rooflines/turrets, matte woven heraldic banners, sculpted cliffs & dramatic cloud vista. | Cramped dark interiors or unreadable black corners. |

All geometry, props, layout coordinates, and signage are **original ASCEND designs** — no copied maps, assets, or UI.

---

## 2. Core Spatial Layout (`116 × 92 studs`, Step-Free)

Coordinate convention matches `src/shared/Bastion.luau`: Roblox `(X, Z)` with `-Z` = North (toward the portals and Forsaken Tower), `+X` = East, `+Y` = Up.  
All walking times assume standard Roblox `WalkSpeed = 16 studs/s`.

| Landmark / Zone | Coordinates `(X, Z)` | Distance from Spawn `(0, 32)` | Walk Time (`16 studs/s`) | Target | Purpose |
| --- | --- | --- | --- | --- | --- |
| **Spawn Plaza** | `(0, 32)` | `0.0 studs` | `0.00 s` | — | Faces North (`-Z`) with unobstructed view of Waystone, **both** gates, and Forsaken Tower. |
| **Runic Waystone Landmark** | `(0, 4)` | `28.0 studs` | `1.75 s` | — | Compact open-framed octagonal plinth (`r = 3.4`) + warm lantern arch anchoring orientation. |
| **Campaign Gatehouse** (`Tower`) | `(-28, -28)` | `66.2 studs` | `4.14 s` | `<= 8.0 s` | Chunky pointed gothic arch, purple banners, restrained violet portal, overhead label. |
| **LIMITLESS Observatory Gate** (`Limitless`) | `(28, -28)` | `66.2 studs` | `4.14 s` | `<= 8.0 s` | Angular storm-iron twin spires, crimson banners, restrained crimson portal, overhead label. |
| **Shop & Gear Forge** | `(-36, 15)` | `39.8 studs` | `2.49 s` | `<= 12.0 s` | Open-front timber-and-slate gothic smithy pavilion, warm hearth, weapon/armor racks. |
| **Armored Practice Yard** | `(36, 15)` | `39.8 studs` | `2.49 s` | `<= 12.0 s` | Circular recessed combat ring (`r = 10.5`), iron braziers, armored knight dummies at `(32, 15)` and `(40, 15)`. |
| **Campaign Info Board** | `(-14, 2)` | `33.1 studs` | `2.07 s` | — | Diegetic world board introducing the Tower Climb (off the main avenue). |
| **Limitless Info Board** | `(14, 2)` | `33.1 studs` | `2.07 s` | — | Diegetic world board introducing Endless Waves (off the main avenue). |
| **Keeper Lantern Overlook** | `(0, -28)` | `60.0 studs` | `3.75 s` | — | North parapet balcony framing the Forsaken Tower across the abyss; lantern anchor. |
| **Social Overlook SW** | `(-26, 38)` | `26.7 studs` | `1.67 s` | — | Off-route cliffside stone benches, banners, and warm lantern overlook. |
| **Social Overlook SE** | `(26, 38)` | `26.7 studs` | `1.67 s` | — | Mirrored off-route gathering nook above the cloud sea. |

### Party Bays (`bayReach = 3.5`, pairwise spacing `>= 8.0 studs`, zero overlap)

| Mode | World | Coordinates `(X, Z)` | Distance to Matching Gate | Visual Marker |
| --- | --- | --- | --- | --- |
| `Solo` | `Tower` | `(-40, -11)` | `20.8 studs` | 1 violet pip |
| `Duo` | `Tower` | `(-32, -14)` | `14.6 studs` | 2 violet pips |
| `Trio` | `Tower` | `(-24, -14)` | `14.6 studs` | 3 violet pips |
| `Squad` | `Tower` | `(-16, -11)` | `20.8 studs` | 4 violet pips |
| `Limitless` | `Limitless` | `(16, -11)` | `20.8 studs` | 1 crimson pip |
| `LimitlessDuo` | `Limitless` | `(24, -14)` | `14.6 studs` | 2 crimson pips |
| `LimitlessTrio` | `Limitless` | `(32, -14)` | `14.6 studs` | 3 crimson pips |
| `LimitlessSquad` | `Limitless` | `(40, -11)` | `20.8 studs` | 4 crimson pips |

- Clear gap between `Squad` and `Limitless` bay centers: **`32.0 studs`** (`25.0 studs` rim-to-rim), keeping the central vista completely open.
- Clear aisle between Shop/Practice alcoves and the outer party bay rims: **`>= 12.0 studs`**.

---

## 3. What V2 Fixes vs. V1

1. **No more empty flat square:** Terrace trimmed from `144 × 100` (`14,400 sq studs`) to sculpted `116 × 92` (`10,672 sq studs`, `-26%` area) with stepped paving borders, battered cliff buttresses, corner turrets, and crenellated parapets.
2. **No identical blocky statues:** Removed the 3 identical statues at `z = 8` blocking the left sightline; replaced with an open-framed **Runic Waystone** landmark at `(0, 4)` that anchors the plaza without obstructing either gate.
3. **Faster loop:** Gates drop from `75.5 studs` (`4.72 s`) to `66.2 studs` (`4.14 s`); Shop & Practice drop from `53.4 studs` (`3.34 s`) to `39.8 studs` (`2.49 s`) and move right beside spawn's peripheral vision.
4. **Readable lighting & restrained portals:** Cool slate-indigo ambient twilight prevents crushed black corners; warm lantern amber (`#E09F52`) guides circulation; Campaign purple (`#7C5CE6`) and Limitless crimson (`#C83246`) are anchored strictly to portals, banners, and bay pips.
5. **Unmistakable ASCEND identity:** The distant **Forsaken Tower** rises above soft layered clouds right on the center north axis (`(0, -110)`), framed between both gatehouses and through the Waystone arch.

---

## 4. Circulation, Camera, Accessibility & Mobile Budgets

- **20-Player Circulation:** Central stone avenue `22 studs` wide (`>= 18`); branch aisles to gates, Forge, and Practice Yard `>= 14 studs` wide (`>= 12`); `100%` step-free (zero mandatory stairs).
- **Perimeter Safety:** Continuous crenellated stone parapet (`4.5 studs` tall) around the full playable cliff terrace, supplemented by corner turrets and an invisible safety rail height check in production.
- **Camera Clearance:** Open twilight sky with high archway clearances (`>= 18 studs` under Campaign & Limitless gate arches) so third-person follow cameras never clip into low ceilings or props.
- **Distant Scenery Collision:** Forsaken Tower spire, floating rock outcrops, and layered cloud sheets are **strictly non-collidable** (`canCollide: false`).
- **Material & Light Budget:** `8` shared palette materials (`<= 10` cap); `12` total lights (`2` directional sky/rim + `10` bounded point lights, `<= 14` cap).
- **Color Discipline:** Zero banned saturated yellow-gold hexes; warm light uses antique amber `#E09F52`.

### Palette Anchors

| Role | Hex | Notes |
| --- | --- | --- |
| Primary Slate Stone | `#4A5060` | Courtyard flagstones, battlements, turrets |
| Deep Shadow Stone | `#3A3F4D` | Cliff crags, foundation buttresses, recessed trim |
| Highlight Flagstone | `#62697A` | Central avenue pavers, compass ring, crenellation caps |
| Wrought Iron / Timber | `#2C303A` | Gate spires, lantern brackets, Forge framing |
| Warm Lantern Amber | `#E09F52` | Lanterns, braziers, Forge hearth (restrained warm fill) |
| Campaign Portal Purple | `#7C5CE6` | Campaign gatehouse membrane, banners, party bay pips |
| Limitless Portal Crimson | `#C83246` | Limitless observatory membrane, banners, party bay pips |
| Weathered Moss Accent | `#4B6352` | Sparse cliffside & parapet weathering clusters |

---

## 5. Compatibility & Rollout Plan (Post-Review)

If Joshua approves the V2 blockout renders:

1. **Contract-safe update to `src/shared/Bastion.luau`** (separate PR, after approval): preserve all exported keys (`isOpen`, `width`, `depth`, `spawn`, `gates`, `bays`, `bayReach`, `shop`, `dummies`, `statues`, `extras`, `bayAt`, `gateAt`, `isAtShop`, `isInYard`). Note: `gateAt` and `bayAt` consumers (`Tower`, `Travel`, `ModeScreen`) automatically pick up the new coordinates with zero API changes.
2. **Modular Blender-to-Roblox pieces (`ART-17B`)**: export Campaign Gatehouse, Limitless Observatory Gate, Runic Waystone, Forge Pavilion, and parapet kit as low-poly `.glb` visual overlays (`CanCollide = false` with explicit invisible collision proxies) following `assets/blender/IMPORT_MANIFEST.json`.
3. **Studio Playtest**: verify real Roblox `Lighting` twilight mood, 20-player simulated flow, mobile FPS, camera sweep, and touch/gamepad sign readability before replacing live V1 geometry.

---

## 6. Modular Visual-Overlay `.glb` Exports (V2.1)

All exported `.glb` assemblies are origin-centered visual overlays (`canCollide: false`) paired with explicit invisible collision proxies upon Studio integration:

| Export File | Triangles | Mobile Budget | Notes |
| --- | --- | --- | --- |
| `assets/blender/bastion_v2_blockout/exports/campaign_gatehouse_v2.glb` | `1,310` | `8,000` | Triple-archivolt pointed arch, twin octagonal spire towers, matte purple banners, swirling vortex membrane. |
| `assets/blender/bastion_v2_blockout/exports/limitless_gatehouse_v2.glb` | `1,326` | `8,000` | Storm-iron horned twin spires, pointed arch, matte crimson banners, swirling crimson vortex membrane. |
| `assets/blender/bastion_v2_blockout/exports/keeper_waystone_v2.glb` | `996` | `5,000` | Compact `r = 3.4` octagonal plinth, 4 curved gothic ribs, Keeper's Lantern, angled rune halo. |
| `assets/blender/bastion_v2_blockout/exports/medieval_forge_v2.glb` | `2,032` | `6,000` | A-frame gabled slate roof, oak trusses, hearth/chimney, anvil, 2 racks (6 swords), 2 armor displays. |
| `assets/blender/bastion_v2_blockout/exports/gothic_parapet_bay_v2.glb` | `672` | `3,000` | Reusable `16-stud` perimeter bay with recessed arches, piers, merlons & machicolation corbels. |

**Total across all 5 modular hero assemblies:** **`6,336` triangles** (`10/10` shared PBR materials, `12/14` active lights).

## 7. V2.2 Roblox Dark-Gothic Integration Draft & Human Playtest Checklist

Per GPT-6.2 & Joshua's art direction (`Issue #7 #8301831301`), priority shifted from repeated Blender concept passes to **actual Roblox lighting, `Atmosphere` mist, dimensional dark-core portal VFX, and an isolated Studio preview fixture** (zero new asset uploads, zero changes to live `Bastion.luau`, `default.project.json`, or paused `#224`):

- **`src/server/Art/BastionV2Layout.luau`** — exact `116 × 92` layout, dark-gothic palette, budgets & predicates matching `Bastion.luau`.
- **`src/server/Art/BastionV2Builder.luau`** — final targeted dark-gothic lighting pass (`ClockTime = 21.6`, `Ambient = (40,44,58)`, `OutdoorAmbient = (50,56,74)`, `Brightness = 1.35`, `EnvDiffuse = 0.38`, `EnvSpec = 0.32`, restrained `Bloom = 0.16 / Threshold 1.38`, subtle foreground→cliff→tower `Atmosphere` `Density = 0.24 / Offset = 0.22 / Haze = 1.6`), **exact `12/14` bounded lights** widened (`Range 30–56`, `Brightness 1.25–2.65`, shadows only on Waystone & Forge Hearth), intact **Campaign** arch vs. fractured iron/stone **LIMITLESS** arch with hovering shard, strengthened **Keeper's Ascent Waystone** (collar, cross-finial, lantern bars, buttresses, ward stones), and edge/alcove props (parapet merlons, matte banners, Forge barrels/crates/sign, Practice Yard blade rack, off-avenue Info Boards).
- **`src/client/Effects/BastionV2Portals.luau`** — reuses existing uploaded swirl textures (`137559528135485`, `73471628310444`, `138255619419477`, `121684205873286`) over a dark abyssal core with 3 counter-rotating depth layers, restrained rim glow, inward sparks, low mist, and high-contrast obsidian-backed diegetic gate signs.
- **`tests/bastion_v2_preview/`** — standalone Rojo preview place (`default.project.json`, `PreviewServer.server.luau`, `PreviewClient.client.luau`) with one-click matched cameras (`Spawn Vista`, `Gates & Bays`, `Forge & Yard`, `Overhead Plan`) plus `Mobile Safe` & `Reduced Motion` toggles.

### Human Playtest Checklist (Studio — Pending Owner Launch)
1. Open the built `ASCEND-BastionV2-Preview.rbxlx` in Roblox Studio (disconnected from live sync).
2. Press **Play** and confirm Output logs `[BastionV2 QA] PASS lights=12/14 collidableTower=0`.
3. Inspect all 4 matched camera buttons — verify avatar faces and walking routes stay readable against charcoal shadows while warm amber lantern/forge pools lead the eye.
4. Confirm **Campaign** shows an intact carved pointed arch and **LIMITLESS** shows the fractured iron/stone silhouette with floating keystone shard and deep crimson dark-core vortex.
5. Toggle **Mobile Safe** and **Reduced Motion** — confirm shadows/particles/bloom scale down cleanly and enemy/sign readability remains crisp.
6. Walk Spawn → Campaign Gate (`~4.1s`), Spawn → LIMITLESS Gate (`~4.1s`), Spawn → Forge (`~2.5s`), Spawn → Practice Yard (`~2.5s`), checking camera clearance and perimeter safety.

## 8. Generated Artifacts in This Branch

- `assets/blender/bastion_v2_blockout/build_bastion_v2_blockout.py` — reproducible Blender 5.3.1 gothic builder, procedural shaders, 4-view EEVEE renderer, JSON exporter & GLB exporter.
- `assets/blender/bastion_v2_blockout/make_sheets.py` + `make_sheets.swift` — upright native CoreGraphics compositor for the 2×2 labeled sheet & reference board.
- `assets/blender/bastion_v2_blockout/bastion_v2_layout.json` — exact coordinates, walk times, budgets, non-collidable scenery & modular GLB manifest.
- `assets/blender/bastion_v2_blockout/exports/*.glb` — 5 modular visual-overlay assemblies (`6,336` total tris).
- `assets/blender/bastion_v2_blockout/renders/01_spawn_eye_level.png` … `04_shop_and_practice.png`, `bastion_v2_blockout_sheet.png`, `bastion_v2_reference_board.png`.
- `tests/check_bastion_v2.py` — offline automated validator for walking times, bay separation, circulation, mobile budgets, palette rules, and `.glb` binary v2 headers/triangle counts.
