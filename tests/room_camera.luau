--!strict
-- The camera stays inside a room, whatever the zoom and wherever the player looks.
local RoomCamera = require("../src/client/Art/RoomCamera") :: any
local Plans = require("../src/server/Tower/FloorPlans") :: any

local LOOKS = { -80, -60, -40, -20, -5, 5, 25, 60, 85 }

local function solids(number: number, floorAt: vector): { any }
    local found = {}
    for _, solid in Plans[number].solids do
        table.insert(found, { name = solid.name, position = floorAt + vector.create(solid.at[1], solid.at[2], solid.at[3]), size = vector.create(solid.size[1], solid.size[2], solid.size[3]) })
    end
    return found
end

for number = 2, 5 do
    local floorAt = vector.create(120, 100, -150)
    local plan = Plans[number]
    local top = if number == 5 then 28 else 24
    local box = RoomCamera.box(solids(number, floorAt), number)
    assert(box, `floor {number} has no box`)
    -- Every place a fight starts at, at the height of a head.
    local stands = { plan.entry }
    for _, spawn in plan.spawns do
        table.insert(stands, spawn)
    end
    for _, stand in stands do
        local head = floorAt + vector.create(stand[1], stand[2] + 4.5, stand[3])
        for _, pitch in LOOKS do
            for yaw = 0, 330, 30 do
                local away = vector.create(math.cos(math.rad(pitch)) * math.sin(math.rad(yaw)), math.sin(math.rad(pitch)), math.cos(math.rad(pitch)) * math.cos(math.rad(yaw)))
                for _, zoom in { 0.5, 12.5, 40, 400 } do
                    local wanted = head + away * zoom
                    local eye = RoomCamera.keepInside(box, head, wanted)
                    local own = eye - floorAt
                    local label = `floor {number}, pitch {pitch}, yaw {yaw}, zoom {zoom}: {own}`
                    assert(own.y < top and own.y > 0, label .. " is over the walls or under the floor")
                    for _, solid in solids(number, floorAt) do
                        if string.find(solid.name, "^NorthWall") then
                            assert(math.abs(own.z) <= math.abs(solid.position.z - floorAt.z) + 1, label .. " is past the wall")
                        end
                    end
                    -- It moves along the line of sight only, so the view never turns or swings.
                    assert(vector.magnitude(vector.cross(eye - head, away)) < 0.01, label .. " left the line of sight")
                    assert(vector.dot(eye - head, away) >= -0.001, label .. " is in front of the player")
                    if zoom == 0.5 then
                        assert(vector.magnitude(eye - wanted) < 0.001, label .. " moved for no reason")
                    end
                end
            end
        end
    end
    -- A fight at the normal distance looks as before.
    local head = floorAt + vector.create(0, 4.5, 0)
    local usual = head + vector.create(0, 5, 11)
    assert(vector.magnitude(RoomCamera.keepInside(box, head, usual) - usual) < 0.001, `floor {number} changes the normal view`)
    -- Someone who fell out is followed as before.
    local below = floorAt - vector.create(0, 20, 0)
    local behind = below + vector.create(0, 5, 10)
    assert(RoomCamera.keepInside(box, below, behind) == behind, "a fall is followed as before")
end

-- Floor 1 has a roof above its 16 stud walls. The camera may go above the walls there, but stays as low as elsewhere.
local first = RoomCamera.box({ { name = "Wall", position = vector.create(0, 108, -150), size = vector.create(84, 16, 64) } }, 1)
local hero = vector.create(0, 104.5, -150)
local high = RoomCamera.keepInside(first, hero, hero + vector.create(0, 40, 5))
assert(high.y - 100 > 17 and high.y - 100 < 28, `Floor 1 holds the camera at {high.y - 100}`)

-- A room whose walls have not arrived yet limits nothing.
assert(RoomCamera.box({}, 2) == nil, "no walls, no box")
assert(RoomCamera.FARTHEST == 40, "the farthest zoom")

print("Room camera checks passed")
