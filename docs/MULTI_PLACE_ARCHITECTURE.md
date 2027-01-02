# ASCEND Multi-Place Architecture (Draft)

One Roblox experience (universe) with **three places**:

| Place | Rojo target | Server bootstrap | Role | Purpose |
|---|---|---|---|---|
| **Cliffside Bastion** *(Start Place)* | `places/lobby.project.json` | `places/bootstraps/Lobby.server.luau` | `"Lobby"` | Free-roam hub, shops, cosmetics, mode gates, party queue, practice yard (NO combat arenas instantiated) |
| **Campaign** | `places/campaign.project.json` | `places/bootstraps/Campaign.server.luau` | `"Tower"` | 100-floor tower climb, endings (`ChooseEnding` / `onEnding`), return-to-lobby flow |
| **LIMITLESS** | `places/limitless.project.json` | `places/bootstraps/Limitless.server.luau` | `"Limitless"` | Endless wave arena, returns validated `WaveResult` to Lobby |

`default.project.json` and `src/server/Bootstrap.server.luau` remain unchanged so single-place development works identically until Joshua configures all three Place IDs.

## Contract Reuse (Zero Duplication)

- `src/shared/Places.luau`: Place ID config (`{ Lobby = 0, Tower = 0, Limitless = 0 }` by default), `isSplit()`, `roleOf()`, and `validateDestination()`.
- `src/shared/Modes.luau`: All 8 modes (`Solo`–`Squad`, `Limitless`–`LimitlessSquad`).
- `src/server/Places/Departure.luau` & `src/server/Places/Arrival.luau`: Queueing, party preservation, ready checks, timeouts, and return-to-lobby semantics.
- `src/server/Places/Roblox/Travel.luau`: Server-only `TeleportService:TeleportAsync(placeId, players, options)` using **`ShouldReserveServer = true`** for private runs and reusing `TeleportAsyncResult.ReservedServerAccessCode` on partial-failure retries. Validates `placeId > 0` before calling Roblox, handles `TeleportInitFailed` (`Flooded` 15s backoff, `Failure` 1s backoff, max 3 tries), and uses per-journey tokens to prevent duplicate launches or stale failure interference.
- `src/server/Places/PersistenceBridge.luau`: Same-universe DataStore handoff contract (`UNIVERSE_STORE_NAME = "ASCEND_Profile_v1"`, **`LIVE_WRITES_ENABLED = false`**). `sanitizeTicket()` strictly extracts `{ version = 1, mode, size, result }` from `TeleportData` and discards any injected currency, XP, inventory, or authorization fields.
- `src/server/Places/PlaceBoot.luau`: Mode-specific server composition. `bootLobby()` physically omits `TowerWiring`, `TowerService`, `TowerRuntime`, `Limitless`, `Enemies`, `EncounterWiring`, and `SessionWiring` — Lobby only builds `LobbyBuilder.buildBastion` and the Bastion practice yard.
- `src/server/PlacesWiring.luau`: Adds optional `forcedRole` mismatch protection, pre-flight destination validation, and ticket sanitization.
- `src/client/Effects/ModeGates.luau` & `src/client/UI/TravelScreen.luau`: Reused untouched.

## Coordination With Spencer (Persistence)

- Same-universe DataStores share `ASCEND_Profile_v1` across all three places automatically once created inside the same Roblox experience.
- `PersistenceBridge.LIVE_WRITES_ENABLED` stays **`false`** and `createCarry(nil)` fails closed (`leave`/`arrive` return `false`) until Spencer supplies the approved `CarryAdapter` (`saveProfile(userId)`, `loadProfile(userId)`) and Joshua authorizes live writes.
- `TeleportData` is strictly non-sensitive routing context only — never trusted for gold, XP, level, inventory, or permissions.

## Owner Setup Steps (Do NOT Run Without Owner Approval)

1. In **Creator Hub → Creations → ASCEND** (the **existing** experience — do NOT create a new experience):
   - Open **Associated Items / Places → Add a place** twice:
     - **ASCEND - Campaign**
     - **ASCEND - LIMITLESS**
   - Keep **Cliffside Bastion** as the **Start Place**.
2. Copy the three numeric Place IDs into `src/shared/Places.luau`:
   ```luau
   local ids: Ids = { Lobby = <LOBBY_ID>, Tower = <CAMPAIGN_ID>, Limitless = <LIMITLESS_ID> }
   ```
3. Build each Rojo target:
   ```bash
   rojo build places/lobby.project.json -o build/ASCEND-Lobby.rbxlx
   rojo build places/campaign.project.json -o build/ASCEND-Campaign.rbxlx
   rojo build places/limitless.project.json -o build/ASCEND-Limitless.rbxlx
   ```
4. Once Spencer's DataStore adapter is approved and wired, flip `enabled = true` in `places/bootstraps/{Lobby,Campaign,Limitless}.server.luau` and `LIVE_WRITES_ENABLED = true` in `src/server/Places/PersistenceBridge.luau`.
5. Publish each built `.rbxlx` to its matching private place inside the **same** experience.

## Verification & Testing Notes

- Run offline validation: `python3 tests/check_multi_place.py` (builds all 4 targets, verifies zero server leakage and zero combat arenas in Lobby).
- Run Luau tests (where `luau` CLI is available): `luau tests/places.luau` and `python3 tests/check_places.py`.
- **Important:** Real cross-place `TeleportAsync` cannot be verified in Roblox Studio Play Solo — it requires **published private test places** inside the same experience and the **Roblox client**.

## Blockers Before Live Enablement

- Place IDs for Campaign and LIMITLESS are still `0` (owner must create the 2 places inside the existing experience).
- Spencer's same-universe DataStore `CarryAdapter` is not yet merged/approved (`LIVE_WRITES_ENABLED = false`).
- All three mode bootstraps stay `enabled = false` until owner approves live activation.
- Independent review requested from Original Astra.
