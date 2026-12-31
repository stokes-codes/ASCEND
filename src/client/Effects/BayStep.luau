--!strict
-- Standing on a spot of the lobby picks its way to play, and stepping off stops waiting for the others. No Roblox.
export type Now = {
    -- False once the player is somewhere else than in the lobby: then nothing here counts any more.
    isHere: boolean,
    -- A menu is open over the lobby.
    isBusy: boolean?,
    -- The way to play whose spot they stand on (shared/Bastion).
    bay: string?,
    -- What the server says they wait for.
    waiting: string?,
}
export type Handle = {
    -- What to ask the server for: a way to play, "Cancel", or nothing.
    step: (now: number, at: Now) -> string?,
    -- How much of the time on the spot is over, 0 to 1. 0 when there is nothing to wait for.
    share: (now: number) -> number,
}

-- Longer than walking across takes. Provisional.
local HOLD = 1.2
-- Without an answer for this long the server did not take it.
local ANSWER = 3

local function new(): Handle
    local bay: string?, since = nil :: string?, nil :: number?
    -- What was asked for from a spot, and whether the server has answered it.
    local asked: string?, isWaiting = nil :: string?, false
    local askedAt = 0
    -- What was cancelled here and is still on its way out.
    local leaving: string? = nil
    return {
        step = function(now, at)
            if at.waiting == nil then
                leaving = nil
            end
            if not at.isHere then
                bay, since = nil, nil
                -- Without a body for a moment, or off to a run. Whoever still waits for this counts as off the spot later.
                if asked and at.waiting ~= asked and (isWaiting or now > askedAt + ANSWER) then
                    asked, isWaiting = nil, false
                end
                return nil
            end
            if at.bay ~= bay then
                bay = at.bay
                since = if at.bay then now else nil
            end
            if asked then
                if at.waiting == asked then
                    if at.bay ~= asked then
                        leaving, asked, isWaiting = asked, nil, false
                        return "Cancel"
                    end
                    isWaiting = true
                elseif isWaiting and (at.waiting == nil or at.bay ~= asked) then
                    -- Stopped with the button, or picked another one there.
                    asked, isWaiting = nil, false
                elseif at.bay ~= asked and now > askedAt + ANSWER then
                    asked = nil
                end
                return nil
            end
            if at.waiting and at.waiting ~= leaving then
                since = nil
            elseif (at.waiting or at.isBusy) and since then
                since = now
            end
            local began = since
            if bay and began and now >= began + HOLD then
                asked, askedAt, since = bay, now, nil
                return bay
            end
            return nil
        end,
        share = function(now)
            local began = since
            return if began then math.clamp((now - began) / HOLD, 0, 1) else 0
        end,
    }
end

return table.freeze({ HOLD = HOLD, new = new })
