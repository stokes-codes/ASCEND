--!strict
-- Offline C24 proposal. Coordinates are feet positions in studs, north is -Z.
local catalog = require("../solo/Catalog")
local room = catalog.floors[2]
assert(room.name == "Muted Nave" and #room.waves == 2)
local v = vector.create
local layout = {
    size = v(52, 24, 96),
    entry = v(0, 0, 36),
    exit = v(0, 2, -43),
    -- Collision proxies. The ramp climbs towards -Z.
    solids = {
        {name = "floor", center = v(0,-1,0), size = v(52,2,96)},
        {name = "west pew", center = v(-16,1,0), size = v(12,2,4)},
        {name = "east pew", center = v(16,1,0), size = v(12,2,4)},
        {name = "column", center = v(16,2,-13), size = v(8,4,10)},
        {name = "ramp", center = v(0,1,-24), size = v(24,2,8)},
        {name = "dais", center = v(0,1,-38), size = v(52,2,20)},
    },
    slots = {{v(-6,0,14), v(6,0,14)}, {v(-8,2,-35), v(6,2,-35)}},
}

export type Actor = {kind: string, feet: vector, visual: string}
export type Run = {
    owner: number, id: string, wave: number, phase: string,
    actors: {[string]: Actor}, models: {[string]: string},
}
type Receipt = {owner: number, nextFloor: number}
type Store = {[string]: Receipt}

local function spawn(run: Run)
    run.wave += 1
    for i, kind in room.waves[run.wave] do
        local key = `{run.id}/{run.wave}/{i}`
        run.actors[key] = {
            kind = kind, feet = layout.slots[run.wave][i],
            visual = run.models[kind] or "Box",
        }
    end
end

-- A fake instance of the server. Caller supplies a fresh run number per attempt.
local function new(receipts: Store)
    local active: {[number]: Run} = {}
    local seen: {[string]: boolean} = {}

    local function enter(owner: number, attempt: number, clearedFloor: number, models: {[string]: string}): Run?
        local id = `{owner}/{attempt}/2`
        if clearedFloor ~= 1 or active[owner] or seen[id] or receipts[id] then return nil end
        seen[id] = true
        local run: Run = {
            owner = owner, id = id, wave = 0, phase = "Combat",
            actors = {}, models = table.clone(models),
        }
        active[owner] = run
        spawn(run)
        return run
    end

    local function finish(run: Run, phase: string)
        table.clear(run.actors)
        active[run.owner] = nil
        run.phase = phase
    end

    local function leave(run: Run)
        if active[run.owner] == run then finish(run, "Sanctuary") end
    end

    -- One simulated server step. Resolve kills before simultaneous player defeat.
    local function step(run: Run, elapsed: number, killed: {string}, defeated: boolean)
        if active[run.owner] ~= run then return end
        for _, key in killed do run.actors[key] = nil end
        if run.wave < #room.waves and (not next(run.actors) or elapsed >= catalog.secondWaveAt) then
            spawn(run)
        end
        if not next(run.actors) and run.wave == #room.waves then
            finish(run, "Cleared")
        elseif defeated then
            finish(run, "Defeat")
        end
    end

    -- Simulate a commit whose acknowledgement can be lost. No currency or storage API.
    local function settle(run: Run, loseReply: boolean): Receipt?
        if run.phase ~= "Cleared" then return nil end
        local receipt = receipts[run.id]
        if not receipt then
            receipt = {owner = run.owner, nextFloor = 3}
            receipts[run.id] = receipt
        end
        if loseReply then return nil end
        return receipt
    end

    return {enter = enter, step = step, leave = leave, settle = settle}
end

return {layout = layout, new = new}
