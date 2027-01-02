# ASCEND — Approved Asset Upload & Wiring Readiness Sheet

> **Status:** Preparation packet only — **zero uploads performed, zero Robux/credits spent, zero unapproved merges**.  
> **Hold policy:** Upload approved asset batches to Roblox Creator Hub **first**, then create/publish the private 3-place experience (`Bastion`, `Campaign`, `LIMITLESS`) and wire real IDs.

---

## Upload Batch Order (Creator Hub)

### Batch 1 — Cliffside Bastion V2.2 Modular `.glb`s (`Draft PR #240` — *Pending Studio Visual Sign-Off*)
Source branch: `feature/gemini-bastion-v2-blockout` @ `de9d1ad` (`6,372` total triangles, all **`CanCollide = false`** visual overlays paired with invisible collision proxies).

| Asset ID | Repo Path | Triangles | Budget | Target Slot |
| --- | --- | --- | --- | --- |
| `campaign_gatehouse_v2` | `assets/blender/bastion_v2_blockout/exports/campaign_gatehouse_v2.glb` | `1,310` | `8,000` | Campaign Gatehouse visual mesh |
| `limitless_gatehouse_v2` | `assets/blender/bastion_v2_blockout/exports/limitless_gatehouse_v2.glb` | `1,362` | `8,000` | Fractured LIMITLESS Gatehouse visual mesh |
| `keeper_waystone_v2` | `assets/blender/bastion_v2_blockout/exports/keeper_waystone_v2.glb` | `996` | `5,000` | Keeper's Ascent Waystone visual mesh |
| `medieval_forge_v2` | `assets/blender/bastion_v2_blockout/exports/medieval_forge_v2.glb` | `2,032` | `6,000` | Medieval Forge & Merchant pavilion |
| `gothic_parapet_bay_v2` | `assets/blender/bastion_v2_blockout/exports/gothic_parapet_bay_v2.glb` | `672` | `3,000` | Reusable `16-stud` perimeter parapet bay |

*(Note: Preview Studio lighting/portals are already testable without uploading these via `ASCEND-BastionV2-Preview.rbxlx`, which reuses existing uploaded swirl IDs `137559528135485`, `73471628310444`, `138255619419477`, `121684205873286`.)*

---

### Batch 2 — Approved 3D Art, Arena & Cutscene Packs (Open Draft PRs `#227`–`#230`)
Upload as MeshParts/Models with `CanCollide = false`, `CanTouch = false`, `CanQuery = false` unless paired with explicit collision proxies.

| Draft PR | Pack | Contents to Upload | Wiring Destination |
| --- | --- | --- | --- |
| **`#229`** | `ART-13B` Storm-Belfry Summit | 3D Limitless arena (Concept 2) modular `.glb`s | Limitless arena visual overlay (`KitRooms`) |
| **`#228`** | `ART-14` Final Ascend Cutscene | 6 sculpted hero pieces + matte PBR maps (`ct = 0`) | Final Ascend cutscene staging |
| **`#230`** | `ART-15` Boss Farewell Relics | Floor 25–100 farewell hero relic props | `FarewellProps` replacements |
| **`#227`** | `ART-12D` Bastion Knight Statues | Sculpted knight guard statues + matte grayscale PBR maps | Optional statue/armor accents |

---

### Batch 3 — Approved 2D Sprites & Boost Card Artwork (`#231`, `#233`)
Upload as **Decals/Images** in Creator Hub and return the numeric `rbxassetid://` values.

| Draft PR | Pack | Contents | Wiring Destination |
| --- | --- | --- | --- |
| **`#231`** | `VFX-02` Particle Sprite Pack | 12 custom dark-fantasy `256 × 256` RGBA PNGs | `ElementalIdentity.luau` / `EffectKit.luau` |
| **`#233`** | `ART-16 V3` Boost Card Art | Approved dark-fantasy card frame + perk illustrations | `BoonCardPicker.luau` |

---

## Exact Post-Upload Wiring & Private Publishing Sequence

1. **Joshua uploads approved batches** in Roblox Creator Hub and posts the resulting numeric `rbxassetid://` IDs (grouped by PR/slot name) on Issue #7.
2. **ASCEND Gemini wires the IDs** into the corresponding Luau tables/manifests on a draft branch and runs offline checks.
3. **Joshua creates the 3 private places** in one Roblox experience (`Bastion` start place, `Campaign`, `LIMITLESS`) and posts the 3 Place IDs.
4. **Drop the 3 Place IDs** into `src/shared/Places.luau` (currently `{ Lobby = 0, Tower = 0, Limitless = 0 }`).
5. **Spencer's Astra connects durable DataStore saving** into `src/server/Places/PersistenceBridge.luau` (currently `LIVE_WRITES_ENABLED = false`) and confirms party-wide Campaign Skip Floor (`#8301565901`).
6. **Final human Studio playtest** across lobby → reserved-server Campaign / Limitless teleport → return flow, before any production flip or public release.
