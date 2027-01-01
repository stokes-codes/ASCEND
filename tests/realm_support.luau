--!strict
-- A Mortar Binder and a Banner Squire in a real fight of EnemyService: what they do for the others, and when it ends.
local EnemyService = require("../src/server/Enemies/EnemyService") :: any

local count = 0
local function check(passed: boolean, label: string)
    count += 1
    assert(passed, label)
end
local places = { vector.create(0, 0, -20), vector.create(6, 0, -20), vector.create(-6, 0, -20), vector.create(0, 0, -90) }

type Fight = { [string]: any }
local function fight(kinds: { string }): Fight
    local f: Fight = { now = 100, auras = {}, speeds = {}, hits = {}, tells = {}, at = {}, removed = {} }
    local slots = {}
    for index, kind in kinds do
        table.insert(slots, { kind = kind, places = { index } })
    end
    local function nothing() end
    local world = {
        now = function() return f.now end, getSpawnPoints = function() return places end,
        spawnBody = function(id: string, _: string, at: vector) f.at[id] = at end,
        removeBody = function(id: string) f.removed[id] = true end,
        getPose = function(id: string) return { position = f.at[id], facing = vector.create(0, 0, 1) } end,
        isPathClear = function() return true end, isSightClear = function() return true end, hasFloor = function() return true end, hasRoom = function() return true end,
        chase = function(id: string, _: vector, speed: number) f.speeds[id] = speed end,
        halt = nothing, face = nothing, lunge = nothing, bolt = nothing, pose = nothing, ring = nothing, moveRing = nothing, scar = nothing,
        warp = nothing, burst = nothing, mark = nothing,
        aura = function(id: string, name: string, endsAt: number?, from: string?)
            f.auras[id .. name] = if endsAt then { endsAt = endsAt, from = from } else nil
        end,
    }
    local hooks = {
        getTargetPosition = function() return vector.zero end, onCleared = function() f.cleared = true end,
        hitTarget = function(_: string, amount: number, id: string) table.insert(f.hits, { id = id, amount = amount, at = f.now }) end,
        onTell = function(_: string, tell: any) table.insert(f.tells, tell) end,
    }
    f.service = EnemyService.new(world, hooks, nil, { { count = #kinds, spawnAfter = 0, slots = slots } })
    assert(f.service.SpawnEncounter("e", 51, 5).ok, "the fight starts")
    f.all = f.service.GetSnapshots("e")
    f.run = function(seconds: number)
        for _ = 1, seconds * 60 do
            f.now += 1 / 60
            f.service.Step()
        end
    end
    f.untilAura = function(name: string): string?
        for _ = 1, 60 * 40 do
            f.run(1 / 60)
            for _, enemy in f.all do
                if f.auras[enemy.enemyId .. name] then
                    return enemy.enemyId
                end
            end
        end
        return nil
    end
    f.lose = function(id: string, amount: number): number
        local function health(): number
            for _, enemy in f.service.GetSnapshots("e") do
                if enemy.enemyId == id then
                    return enemy.health
                end
            end
            return 0
        end
        local before = health()
        f.service.Enemies.damage(id, amount, nil)
        return before - health()
    end
    return f
end

-- The bond holds back three quarters of a hit, for one of the others, and a hit on the Binder ends it.
do
    local f = fight({ "MortarBinder", "SeamCutter", "RiftTiller" })
    local binder = f.all[1].enemyId
    local friend = f.untilAura("Bond")
    check(friend ~= nil and friend ~= binder, "the Binder ties nobody to itself")
    check(f.auras[friend :: string .. "Bond"].from == binder, "nobody can see where the bond comes from")
    check(f.lose(friend, 40) == 10, "a bond stops nothing")
    local other = if friend == f.all[2].enemyId then f.all[3].enemyId else f.all[2].enemyId
    check(f.lose(other, 40) == 40, "it covers everybody")
    check(f.lose(binder, 10) == 10, "the Binder covers itself")
    f.run(0.1)
    check(f.auras[friend :: string .. "Bond"] == nil and f.lose(friend, 40) == 40, "a hit on the Binder does not free the other")
    -- It ends with the Binder too.
    local again = f.untilAura("Bond")
    check(again ~= nil, "it never tries again")
    f.service.Enemies.damage(binder, 9999, nil)
    check(f.auras[again :: string .. "Bond"] == nil and f.lose(again, 20) == 20, "the bond outlives the Binder")
end
-- And by itself.
do
    local f = fight({ "MortarBinder", "SeamCutter" })
    local friend = f.untilAura("Bond")
    local endsAt = f.auras[friend :: string .. "Bond"].endsAt
    f.run(endsAt - f.now + 0.1)
    check(f.auras[friend :: string .. "Bond"] == nil and f.lose(friend, 40) == 40, "the bond never ends")
end
-- Two Binders do not tie each other, so there is always one that can be hurt.
do
    local f = fight({ "MortarBinder", "MortarBinder" })
    check(f.untilAura("Bond") == nil, "two Binders tie each other")
end

-- The others run faster and hit harder, the Squire itself does not. It ends by itself, or with the Squire.
do
    local f = fight({ "BannerSquire", "KeystoneGuard", "HollowStalker", "SeamCutter" })
    local squire, far = f.all[1].enemyId, f.all[4].enemyId
    f.untilAura("Rally")
    check(f.auras[f.all[2].enemyId .. "Rally"] ~= nil and f.auras[f.all[3].enemyId .. "Rally"] ~= nil, "it cheers for one only")
    check(f.auras[squire .. "Rally"] == nil and f.auras[far .. "Rally"] == nil, "it cheers for itself, or across the room")
    f.service.Enemies.damage(squire, 9999, nil)
    check(f.auras[f.all[2].enemyId .. "Rally"] == nil, "the cheer outlives the Squire")

    local function strongest(cheered: boolean): number
        local g = fight({ "BannerSquire", "KeystoneGuard" })
        local guard = g.all[2].enemyId
        g.at[guard] = vector.create(0, 0, -5)
        local most = 0
        for _ = 1, 40 * 60 do
            g.run(1 / 60)
            local aura = g.auras[guard .. "Rally"] ~= nil
            for _, hit in g.hits do
                if hit.id == guard and aura == cheered then
                    most = math.max(most, hit.amount)
                end
            end
            table.clear(g.hits)
        end
        return most
    end
    local calm, wild = strongest(false), strongest(true)
    check(calm > 0 and math.abs(wild / calm - 1.25) < 0.05, `a cheered blow deals {wild}, a calm one {calm}`)
end

print(`Realm support checks passed ({count})`)
