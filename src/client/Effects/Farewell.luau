--!strict
-- Which win ends with the farewell of a boss, and when that is over. The camera, the final kill and the victory screen all
-- ask here, in whichever order the news reaches them. Once per boss and visit. Limitless is floor 0 and has none.
local CutsceneShots = require("./CutsceneShots")

type Run = { phase: string, encounterId: string, floor: number }

local function new()
    local isReady: { [number]: boolean } = {}
    -- By floor, the encounter that got the scene.
    local given: { [number]: string } = {}
    local open: { [string]: boolean } = {}
    local listeners: { (encounterId: string) -> () } = {}
    return {
        -- The body for the scene is there.
        ready = function(floor: number)
            isReady[floor] = true
        end,
        -- True from the win until the scene is over, however often the same win is told.
        plays = function(run: Run): boolean
            if run.phase ~= "Cleared" or not CutsceneShots.Farewells[run.floor] then
                return false
            elseif isReady[run.floor] and not given[run.floor] then
                given[run.floor] = run.encounterId
                open[run.encounterId] = true
            end
            return open[run.encounterId] == true
        end,
        waits = function(encounterId: string): boolean
            return open[encounterId] == true
        end,
        finish = function(encounterId: string)
            if open[encounterId] then
                open[encounterId] = nil
                for _, listener in listeners do
                    listener(encounterId)
                end
            end
        end,
        onOver = function(listener: (encounterId: string) -> ())
            table.insert(listeners, listener)
        end,
    }
end

return table.freeze({ new = new, shared = new() })
