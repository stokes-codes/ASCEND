# ART-17: Cliffside Bastion Lobby V2 — Roblox-Native Brief & Reference Board

> **Status:** Phase 1 Design Brief & Blender EEVEE Blockout (awaiting owner review).  
> **Not live yet:** `src/shared/Bastion.luau`, `WorldBuilder`, and `default.project.json` remain untouched on this branch.  
> **Honest verification note:** All renders in `assets/blender/bastion_v2_blockout/renders/` are **Blender EEVEE blockout renders**, not Roblox Studio screenshots. Final lighting, collisions, and device budgets require a Studio playtest after owner approval.

---

## 1. Purpose

Upgrade ASCEND's Cliffside Bastion lobby from the wide, flat V1 terrace (`144 × 100 studs` with three identical statues blocking the left-center sightline) into a **compact, unmistakable, Roblox-native dark-fantasy fortress lobby** (`116 × 92 studs`) suspended above a twilight cloud abyss facing the **Forsaken Tower**.

Primary references are **proven Roblox game lobbies**, not AAA realism:

| Roblox Reference | Pattern Adopted for ASCEND Bastion V2 | What We Deliberately Leave Out |
| --- | --- | --- |
| **Tower Defense Simulator (TDS)** | Central spawn branching immediately to clearly signed themed wings (`Campaign` vs. `Limitless`), with physical adjacent matchmaking bays and overhead party-size markers. | Flat plaza sprawl, modern bright colors, generic box queues. |
| **Dungeon Quest** | Compact loadout-to-dungeon loop: spawn faces the portals, **Shop & Gear Forge** alcove immediately left, **Practice Yard** alcove immediately right. | Long side-corridors or hidden vendor menus. |
| **World // Zero** | Strong central landmark (**Runic Waystone**) anchoring orientation and framing the distant **Forsaken Tower** horizon; chunky stylized gothic silhouettes and open vendor stalls. | Overly saturated neon trims or giant empty terrain fields. |
| **DOORS** | Tight, readable sightlines where every party entrance and status color reads instantly from spawn — zero maze, zero mandatory stairs. | Cramped dark interiors or unreadable black corners. |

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

## 6. Generated Artifacts in This Branch

- `assets/blender/bastion_v2_blockout/build_bastion_v2_blockout.py` — reproducible Blender Python blockout builder, lighting rig, JSON exporter, and 4-camera EEVEE renderer.
- `assets/blender/bastion_v2_blockout/make_sheets.py` — Pillow generator for the 2×2 labeled render sheet and the scale Roblox reference + circulation board.
- `assets/blender/bastion_v2_blockout/bastion_v2_layout.json` — exact coordinates, walking distances/times, budgets, and non-collidable scenery manifest.
- `assets/blender/bastion_v2_blockout/renders/01_spawn_eye_level.png`
- `assets/blender/bastion_v2_blockout/renders/02_overhead_plan.png`
- `assets/blender/bastion_v2_blockout/renders/03_portals_and_bays.png`
- `assets/blender/bastion_v2_blockout/renders/04_shop_and_practice.png`
- `assets/blender/bastion_v2_blockout/renders/bastion_v2_blockout_sheet.png`
- `assets/blender/bastion_v2_blockout/renders/bastion_v2_reference_board.png`
- `tests/check_bastion_v2.py` — offline automated validator for walking times, bay separation, circulation clearances, mobile budgets, collision flags, and palette rules.
