--!strict
-- Server-authoritative single-floor / single-wave passive boost card state.
-- Pure Luau with zero Roblox instances so tests can drive every rule directly.
-- Active boons NEVER stack and ALWAYS clear when their target floor or wave ends or resets.
-- Catalog is injected (matching GearService) so this module has zero require() calls and works
-- identically in Roblox DataModel (ServerScriptService) and standalone Luau CLI tests.

type Player = any
export type Mode = "Campaign" | "Limitless"
export type BoonId = string
export type Offer = {
    offerId: string,
    mode: Mode,
    floor: number,
    wave: number,
    choices: { BoonId },
}
export type Active = {
    id: BoonId,
    mode: Mode,
    floor: number,
    wave: number,
    spent: boolean,
}
export type Catalog = {
    get: (id: any) -> any,
    rollThree: (seed: number) -> { BoonId },
    scaled: (id: any, effectiveFloor: number, mode: Mode?) -> any,
}
export type PickRequest =
    { offerId: string, dismiss: true, boonId: nil }
    | { offerId: string, dismiss: false, boonId: BoonId }
export type Result = { ok: true } | { ok: false, reason: "Invalid" | "WrongPhase" | "Conflict" }
export type CombatModifier = {
    id: BoonId,
    floor: number,
    mode: Mode,
    regenPerTick: number,
    regenInterval: number,
    lifestealPerHit: number,
    meleeMultiplier: number,
    skillMultiplier: number,
    finisherMultiplier: number,
    finisherStagger: number,
    takenMultiplier: number,
    dodgeDistanceMultiplier: number,
    parryStaggerMultiplier: number,
    parryBonusMana: number,
    manaRegenMultiplier: number,
    skillCooldownMultiplier: number,
    critChance: number,
    critMultiplier: number,
    secondWindSafeSeconds: number,
    -- Returns the revive HP share (> 0) once, then nil until a new boon is picked.
    consumeSecondWind: (() -> number?)?,
}
export type Snapshot = {
    offer: Offer?,
    active: Active?,
}
export type Dependencies = {
    catalog: Catalog,
    onChanged: ((player: Player, snapshot: Snapshot) -> ())?,
    newSeed: (() -> number)?,
}

type PendingState = {
    offerId: string,
    mode: Mode,
    floor: number,
    wave: number,
    choices: { BoonId },
    live: boolean,
}
type QueuedState = {
    id: BoonId,
    mode: Mode,
    floor: number,
    wave: number,
}
type ActiveState = {
    id: BoonId,
    mode: Mode,
    floor: number,
    wave: number,
    secondWindUsed: boolean,
}
type PlayerRecord = {
    pending: PendingState?,
    queued: QueuedState?,
    active: ActiveState?,
}

local MAX_OFFER_ID = 64
local MAX_BOON_ID = 48

local function fail(reason: "Invalid" | "WrongPhase" | "Conflict"): Result
    return { ok = false, reason = reason }
end

-- Strict payload validator: rejects any unknown fields, bad types, or oversized strings.
local function parse(payload: any, catalog: Catalog?): PickRequest?
    if type(payload) ~= "table" then
        return nil
    end
    for key in pairs(payload) do
        if key ~= "offerId" and key ~= "boonId" and key ~= "dismiss" then
            return nil
        end
    end
    local offerId = rawget(payload, "offerId")
    local boonId = rawget(payload, "boonId")
    local dismiss = rawget(payload, "dismiss")
    if type(offerId) ~= "string" or offerId == "" or #offerId > MAX_OFFER_ID then
        return nil
    end
    if dismiss == true then
        if boonId ~= nil then
            return nil
        end
        return { offerId = offerId, dismiss = true, boonId = nil }
    elseif dismiss ~= nil then
        return nil
    end
    if type(boonId) ~= "string" or boonId == "" or #boonId > MAX_BOON_ID then
        return nil
    end
    if catalog then
        local def = catalog.get(boonId)
        if not def then
            return nil
        end
        return { offerId = offerId, dismiss = false, boonId = def.id }
    end
    return { offerId = offerId, dismiss = false, boonId = boonId }
end

local function new(deps: Dependencies)
    local catalog = assert(deps and deps.catalog, "BoonService requires catalog")
    local hooks: Dependencies = deps
    local records: { [Player]: PlayerRecord } = {}
    local serial = 0

    local function recordOf(player: Player): PlayerRecord
        local existing = records[player]
        if existing then
            return existing
        end
        local created: PlayerRecord = { pending = nil, queued = nil, active = nil }
        records[player] = created
        return created
    end

    local function snapshotOf(record: PlayerRecord?): Snapshot
        if not record then
            return { offer = nil, active = nil }
        end
        local pending = record.pending
        local active = record.active
        return {
            offer = if pending then {
                offerId = pending.offerId,
                mode = pending.mode,
                floor = pending.floor,
                wave = pending.wave,
                choices = table.clone(pending.choices),
            } else nil,
            active = if active then {
                id = active.id,
                mode = active.mode,
                floor = active.floor,
                wave = active.wave,
                spent = active.secondWindUsed,
            } else nil,
        }
    end

    local function emit(player: Player, record: PlayerRecord?)
        if hooks.onChanged then
            hooks.onChanged(player, snapshotOf(record))
        end
    end

    local service = {}

    -- Roll 3 distinct cards scaled for the upcoming floor (Campaign) or wave's equivalent floor (Limitless).
    function service.Offer(player: Player, mode: Mode, targetFloor: number, targetWave: number, seed: number?)
        local record = recordOf(player)
        local floor = math.max(1, math.floor(targetFloor))
        local wave = math.max(0, math.floor(targetWave))
        serial += 1
        local rollSeed = if type(seed) == "number"
            then seed
            elseif hooks.newSeed then hooks.newSeed()
            else (serial * 7919 + floor * 97 + wave * 31)
        record.queued = nil
        record.pending = {
            offerId = `{mode}:{floor}:{wave}:{serial}`,
            mode = mode,
            floor = floor,
            wave = wave,
            choices = catalog.rollThree(rollSeed),
            live = false,
        }
        emit(player, record)
    end

    function service.Pick(player: Player, payload: any): Result
        local request = parse(payload, catalog)
        if not request then
            return fail("Invalid")
        end
        local record = records[player]
        local pending = if record then record.pending else nil
        if not record or not pending then
            return fail("WrongPhase")
        elseif pending.offerId ~= request.offerId then
            return fail("Conflict")
        end
        if request.dismiss then
            record.pending = nil
            emit(player, record)
            return { ok = true }
        end
        if not table.find(pending.choices, request.boonId) then
            return fail("Invalid")
        end
        local picked: BoonId = request.boonId
        if pending.live then
            -- The target floor/wave already began while reading the cards; activate for THIS floor/wave only.
            record.active = {
                id = picked,
                mode = pending.mode,
                floor = pending.floor,
                wave = pending.wave,
                secondWindUsed = false,
            }
            record.queued = nil
        else
            record.queued = {
                id = picked,
                mode = pending.mode,
                floor = pending.floor,
                wave = pending.wave,
            }
        end
        record.pending = nil
        emit(player, record)
        return { ok = true }
    end

    -- Called when a floor or wave begins. ALWAYS clears the previous active boon first so boosts never stack.
    function service.ActivateNext(player: Player, mode: Mode, floor: number, wave: number)
        local record = recordOf(player)
        local targetFloor = math.max(1, math.floor(floor))
        local targetWave = math.max(0, math.floor(wave))
        record.active = nil
        local queued = record.queued
        local pending = record.pending
        if queued and queued.mode == mode and queued.wave == targetWave then
            -- Use the target floor's exact scaling (in case a skip changed the floor).
            local effectiveFloor = if mode == "Campaign" then targetFloor else queued.floor
            record.active = {
                id = queued.id,
                mode = mode,
                floor = effectiveFloor,
                wave = targetWave,
                secondWindUsed = false,
            }
            record.queued = nil
            record.pending = nil
        elseif pending and pending.mode == mode and pending.wave == targetWave then
            -- Keep the offer live briefly so a player who didn't tap during the 3s transition can still pick once.
            pending.floor = if mode == "Campaign" then targetFloor else pending.floor
            pending.live = true
            record.queued = nil
        else
            record.queued = nil
            record.pending = nil
        end
        emit(player, record)
    end

    -- Called immediately when a floor or wave clears or fails so passive effects end strictly after 1 floor/wave.
    function service.ExpireActive(player: Player)
        local record = records[player]
        if not record or not record.active then
            return
        end
        record.active = nil
        emit(player, record)
    end

    -- Full reset on return to Lobby/Sanctuary or disconnect.
    function service.Clear(player: Player)
        local record = records[player]
        if not record then
            return
        end
        records[player] = nil
        emit(player, nil)
    end

    function service.GetSnapshot(player: Player): Snapshot
        return snapshotOf(records[player])
    end

    function service.GetModifier(player: Player): CombatModifier?
        local record = records[player]
        local active = if record then record.active else nil
        if not record or not active then
            return nil
        end
        local info = catalog.scaled(active.id, active.floor, active.mode)
        if not info then
            return nil
        end
        local consumeSecondWind: (() -> number?)? = nil
        if info.reviveShare > 0 and not active.secondWindUsed then
            consumeSecondWind = function(): number?
                if records[player] ~= record or record.active ~= active or active.secondWindUsed then
                    return nil
                end
                active.secondWindUsed = true
                emit(player, record)
                return info.reviveShare
            end
        end
        return {
            id = info.id,
            floor = info.floor,
            mode = info.mode,
            regenPerTick = info.healPerTick,
            regenInterval = info.tickInterval,
            lifestealPerHit = info.healPerHit,
            meleeMultiplier = 1 + info.meleeBonus,
            skillMultiplier = 1 + info.skillBonus,
            finisherMultiplier = 1 + info.finisherBonus,
            finisherStagger = info.finisherStagger,
            takenMultiplier = 1 - info.damageReduction,
            dodgeDistanceMultiplier = 1 + info.dodgeBonus,
            parryStaggerMultiplier = 1 + info.parryStaggerBonus,
            parryBonusMana = info.parryBonusMana,
            manaRegenMultiplier = 1 + info.manaRegenBonus,
            skillCooldownMultiplier = 1 - info.cooldownReduction,
            critChance = info.critChance,
            critMultiplier = info.critMultiplier,
            secondWindSafeSeconds = info.safeSeconds,
            consumeSecondWind = consumeSecondWind,
        }
    end

    return service
end

return table.freeze({
    new = new,
    parse = parse,
})
