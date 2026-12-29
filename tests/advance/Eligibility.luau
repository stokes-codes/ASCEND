--!strict
-- Isolated proposal only. Bind one session per player. Start only from the
-- server's settled-reward branch. Every sample comes from server observations.
type Sample = {
    player: {}, character: {}?, encounter: string, alive: boolean,
    inside: boolean, atGate: boolean, choicePending: boolean, now: number,
}

local CROSSING_SECONDS = 1.2 -- v30 play copy, provisional

local function new(owner: {})
    local crossed: {[number]: boolean} = {}
    local generation = 0
    return function(body: {}, encounter: string, floor: number, settledAt: number)
        assert(floor % 1 == 0 and floor >= 1 and floor <= 5)
        generation += 1
        local token = generation
        local crossingEnds: number? = nil
        local replay = crossed[floor] == true
        local loading = false
        local function poll(s: Sample): string
            if token ~= generation or s.player ~= owner or s.encounter ~= encounter then
                return "Ignore"
            end
            if not s.alive or not s.inside or s.character ~= body then
                generation += 1
                return "Release"
            end
            if loading then return "Ignore" end
            if floor == 5 then
                generation += 1
                return "Terminal"
            end
            -- Only entry checks proximity. A step back cannot cancel a crossing.
            -- Character loss and stale ownership still take priority at the deadline.
            local deadline = crossingEnds
            if deadline then
                if not (s.now >= deadline) then return "Crossing" end
            elseif s.choicePending then
                return "Choose"
            elseif replay then
                if not (s.now >= settledAt + 4) then return "Timer" end
            else
                if not s.atGate then return "Gate" end
                crossingEnds = s.now + CROSSING_SECONDS
                return "StartCrossing"
            end
            -- Consume before handing control to a potentially yielding room loader.
            loading = true
            return "Advance"
        end
        -- Server loader reports actual next-floor entry, never a client animation.
        -- A reset or failed handoff must finish with false or discard this session.
        local function complete(entered: boolean): boolean
            if not loading or token ~= generation then return false end
            generation += 1
            if entered then crossed[floor] = true end
            return entered
        end
        return poll, complete
    end
end
return new
