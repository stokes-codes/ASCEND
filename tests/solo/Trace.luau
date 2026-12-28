--!strict
-- Validate complete recorded or synthetic traces. No gameplay, timers or grant logic.
local catalog = require("./Catalog")
export type Event = {run: string, floor: number, phase: string, settled: boolean?}

local function validate(events: {Event})
    local used: {[string]: boolean} = {}
    local active: string? = nil
    local floor = 1
    local expected = "Combat"
    for _, event in ipairs(events) do
        if not active then
            assert(event.run ~= "" and not used[event.run], "stale run")
            active = event.run
            used[event.run] = true
        end
        assert(event.run == active and event.floor == floor, "wrong run or floor")
        local room = catalog.floors[floor]
        if expected == "Outcome" then
            if event.phase == "Defeat" then
                assert(not event.settled, "defeat cannot settle this floor")
                expected = "Sanctuary"
            else
                assert(event.phase == (if room.temporaryBoss then "Conquest" else "Cleared"), "invalid outcome")
                assert(event.settled == true, "missing settlement confirmation")
                if room.temporaryBoss then
                    expected = "Sanctuary"
                else
                    floor += 1
                    expected = if catalog.floors[floor].temporaryBoss then "Boss" else "Combat"
                end
            end
        else
            assert(event.phase == expected and event.settled == nil, "unexpected transition")
            if expected == "Sanctuary" then
                active, floor, expected = nil, 1, "Combat"
            else
                expected = "Outcome"
            end
        end
    end
    assert(#events > 0 and active == nil, "missing Sanctuary return")
end

return validate
