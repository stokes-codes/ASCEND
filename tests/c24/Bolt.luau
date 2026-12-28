--!strict
-- Offline Body.bolt adapter. Use the direction supplied at release, including Y.
type Shot = {position: vector, direction: vector, speed: number, range: number}
local function new()
    local shots: {[string]: Shot?} = {}
    local function bolt(id: string, shot: Shot?)
        shots[id] = shot
    end
    local function sample(id: string, elapsed: number): vector?
        local shot = shots[id]
        if not shot then return nil end
        return shot.position + shot.direction * math.clamp(shot.speed * elapsed, 0, shot.range)
    end
    return {bolt = bolt, sample = sample}
end
return new
