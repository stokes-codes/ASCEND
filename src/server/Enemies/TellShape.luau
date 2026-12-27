--!strict
-- The floor area each tell marks, as flat strips laid out from the Stalker.
local Tuning = require("./Tuning").HollowStalker

local SWIPE_SLICES = 12

-- `degrees` turns the strip away from the way the Stalker faces. `from` and `to` are studs along it.
export type Strip = { degrees: number, from: number, to: number, width: number }

local function strips(tellId: string): { Strip }
    local list: { Strip } = {}
    if tellId == "StalkerSwipe" then
        local swipe = Tuning.Swipe
        local slice = swipe.arcDegrees / SWIPE_SLICES
        -- Wide enough for neighbours to meet at full reach, so the fan has no gaps.
        local width = 2 * swipe.reach * math.tan(math.rad(slice / 2))
        for index = 1, SWIPE_SLICES do
            local degrees = (index - 0.5) * slice - swipe.arcDegrees / 2
            table.insert(list, { degrees = degrees, from = 0, to = swipe.reach, width = width })
        end
    elseif tellId == "StalkerLunge" then
        -- The hit reaches hitRadius past both ends of the path as well as to its sides.
        local lunge = Tuning.Lunge
        local radius = lunge.hitRadius
        table.insert(list, { degrees = 0, from = -radius, to = lunge.distance + radius, width = radius * 2 })
    end
    return list
end

return table.freeze({ strips = strips })
