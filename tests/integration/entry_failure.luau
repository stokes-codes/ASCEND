--!strict
-- Replay gates expose the private climb record. Preserve earlier crossings
-- and require a fresh gate on the floor whose transfer failed.
local h = require("../tower_service")
for floor = 1, 4 do
    for _, fault in { "loaded", "bindResult", "spawnResult" } do
        local t = h.tower({ lastFloor = 5, gate = "Through" })
        local function reach()
            t.begin()
            for i = 1, floor do
                local fight = h.last(t)
                assert(fight.floor == i and fight.phase == "Combat")
                t.service.OnEncounterCleared(fight.encounterId)
                t.service.Step()
                if i < floor then t.play(t.now + 6) end
            end
        end
        reach()
        local original = t[fault]
        t[fault] = if fault == "loaded" then false else { ok = false, reason = "Unavailable" }
        t.play(t.now + 6)
        assert(#t.returned == 1 and #t.grants == floor and t.count("gate") == floor)
        for _, state in t.sent do assert(state.floor <= floor) end
        t[fault] = original
        t.gate = "Waiting"
        reach()
        t.play(t.now + 6)
        assert(t.count("gate") == floor + 1 and h.last(t).floor == floor and #t.returned == 1)
        t.gate = "Through"
        t.play(t.now + 2)
        assert(h.last(t).floor == floor + 1 and h.last(t).phase == "Combat")
    end
end
print("Rejected floor entries passed (12)")
