--!strict
-- Real enemy casts and TowerService, with hand-driven worlds and clocks.
local arena = require("../mixed_enemies")
local h = require("../tower_service")

local function probe(floor: number, cast: string, victory: boolean)
    local t = h.tower({ lastFloor = 5, gate = "Through" })
    t.begin()
    for _ = 1, floor - 1 do
        t.service.OnEncounterCleared(h.last(t).encounterId)
        t.play(t.now + 6)
    end
    local fight = h.last(t)
    assert(fight.floor == floor and fight.phase == "Combat")
    local key = fight.encounterId
    local a = arena(floor, { encounterId = key, onCleared = t.service.OnEncounterCleared })
    t.onClear = a.service.ClearEncounter
    local id = a.only(if floor == 5 then "HollowSentinel" else "AshCantor")
    a.target = a.bodies[id].position + vector.create(0, 0, if cast == "SentinelRush" then 16 else 20)
    if floor == 5 then
        a.service.Enemies.damage(id, if cast == "SentinelRush" then 700 else 450)
    end
    a.untilTell(cast, 40)
    if victory then
        a.run(if cast == "CantorBolt" then 0.75 else 1.1)
        assert(a.bolts[id] or a.rings[id])
        assert(a.service.Enemies.damage(id, 1000) == "Killed")
        assert(#a.clears == 1 and a.clears[1] == key)
    else
        a.run(0.25)
        t.service.OnPlayerDefeated(t.player, key)
    end
    local hits, tells = #a.hits, #a.tells
    assert(not next(a.bodies) and not next(a.bolts) and not next(a.rings))
    t.service.OnEncounterCleared(key)
    t.service.Step()
    assert(h.last(t).phase == (if victory then "Cleared" else "Defeat"))
    if not victory then
        t.play(t.now + 3)
        local fresh = t.begin()
        assert(fresh ~= key)
        t.service.OnEncounterCleared(key)
        t.service.OnPlayerDefeated(t.player, key)
        assert(h.last(t).encounterId == fresh and h.last(t).phase == "Combat")
    end
    a.run(5)
    t.service.Step()
    assert(#a.hits == hits and #a.tells == tells and #a.clears == (if victory then 1 else 0))
    assert(#t.grants == (if victory then floor else floor - 1))
    if victory then assert(t.grants[floor].id == key) end
end

for floor = 2, 4 do
    probe(floor, "CantorBolt", true)
    probe(floor, "CantorHymn", true)
    probe(floor, "CantorHymn", false)
end
probe(5, "SentinelGlyph", false)
probe(5, "SentinelRush", false)
print("Cast teardown passed (11)")
