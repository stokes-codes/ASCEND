--!strict
-- Camera paths of the short scenes. Plain numbers, no Roblox instances: CutsceneController turns them into a camera.
-- Studs from where the player stands: +x right, +y up, -z the way they face.
export type Shot = { seconds: number, from: vector, to: vector, lookFrom: vector, lookTo: vector }
export type Scene = { Shot }

-- Floor 1: low past the pillars to the Stalkers under the vault, then back over the player's shoulder.
local cinderLanding: Scene = {
    {
        seconds = 2.4,
        from = vector.create(-27, 0.5, -11),
        to = vector.create(-15, 3.5, -33),
        lookFrom = vector.create(4, 3, -44),
        lookTo = vector.create(12, 1, -46),
    },
    {
        seconds = 1.6,
        from = vector.create(5, 5.5, -9),
        to = vector.create(0, 3, 4.5),
        lookFrom = vector.create(0, 2, -24),
        lookTo = vector.create(0, 1.5, -20),
    },
}

local function duration(scene: Scene): number
    local total = 0
    for _, shot in scene do
        total += shot.seconds
    end
    return total
end

-- Starts and stops gently.
local function ease(progress: number): number
    return progress * progress * (3 - 2 * progress)
end

-- Where the camera is and what it looks at. Nothing once the scene is over.
local function sample(scene: Scene, time: number): (vector?, vector?)
    local left = math.max(time, 0)
    for _, shot in scene do
        if left < shot.seconds then
            local along = ease(left / shot.seconds)
            return shot.from + (shot.to - shot.from) * along, shot.lookFrom + (shot.lookTo - shot.lookFrom) * along
        end
        left -= shot.seconds
    end
    return nil, nil
end

return table.freeze({ CinderLanding = cinderLanding, duration = duration, sample = sample })
