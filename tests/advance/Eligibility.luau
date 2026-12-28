--!strict
-- Isolated proposal only. Bind one session per player. Start only from the
-- server's settled-reward branch. Every sample comes from server observations.
type Sample = {
    player: {}, character: {}?, encounter: string, alive: boolean,
    inside: boolean, atGate: boolean, choicePending: boolean, now: number,
}

local function new(owner: {})
    local crossed: {[number]: boolean} = {}
    local generation = 0
    return function(body: {}, encounter: string, floor: number, settledAt: number)
        assert(floor % 1 == 0 and floor >= 1 and floor <= 5)
        generation += 1
        local token = generation
        local replay = crossed[floor] == true
        return function(s: Sample): string
            if token ~= generation or s.player ~= owner or s.encounter ~= encounter then
                return "Ignore"
            end
            if not s.alive or not s.inside or s.character ~= body then
                generation += 1
                return "Release"
            end
            if floor == 5 then
                generation += 1
                return "Terminal"
            end
            if s.choicePending then return "Choose" end
            if replay then
                if not (s.now >= settledAt + 4) then return "Timer" end
            elseif not s.atGate then
                return "Gate"
            end
            -- Consume before handing control to a potentially yielding room loader.
            generation += 1
            crossed[floor] = true
            return "Advance"
        end
    end
end
return new
