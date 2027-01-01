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
    -- Joshua approved the camera of these floors, so turned walls must not move its limits here.
    local turned = solids(number, floorAt)
    for index, solid in plan.solids do
        turned[index].turn = solid.turn
    end
    local same = RoomCamera.box(turned, number)
    assert(same.low == box.low and same.high == box.high, `floor {number}: the approved camera changed`)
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

-- From Floor 6 on, uploaded pieces stand in front of the walls and their pillars reach into the room. The camera never
-- gets into them, also not when a player has their back to the wall, and it never jumps on the way there.
local FloorLayout = require("../src/client/Art/FloorLayout") :: any
local RoomDress = require("../src/client/Art/RoomDress") :: any
local RoomPlans = require("../src/server/Tower/RoomPlans") :: any
local KitIndex = require("../src/client/Art/KitIndex") :: any
-- Half a player's body. The near side of the camera's own picture.
local BODY, LENS = 1, 0.2
for number = 6, 100 do
    local blocks, walls = {}, {}
    local plan = RoomPlans.of(number)
    -- In a room that came in one piece the camera asks its blocks (FloorController), not this box.
    if plan.whole then continue end
    for _, solid in plan.solids do
        table.insert(blocks, { name = solid.name, at = solid.at, size = solid.size, turn = solid.turn or 0 })
        table.insert(walls, { name = solid.name, position = vector.create(solid.at[1], solid.at[2], solid.at[3]), size = vector.create(solid.size[1], solid.size[2], solid.size[3]), turn = solid.turn })
    end
    local box = RoomCamera.box(walls, number)
    local outer = 0
    for _, wall in walls do
        -- The side walls are 2 thick and turned. Mirrored rooms have their WestWall in the east.
        if string.find(wall.name, "^EastWall") or string.find(wall.name, "^WestWall") then
            outer = math.max(outer, wall.position.x + 1)
        end
    end
    -- How far the pieces on the east wall reach in.
    local inside, face = outer, outer - 2
    for _, item in RoomDress.plan(blocks, number, plan.lamps, true) do
        if (item.kind == "Wall" or (item.kind == "Detail" and not string.find(item.on, "^Lamp"))) and item.at[1] > face - 0.5 and math.abs(math.sin(math.rad(item.turn))) > 0.9 then
            for _, name in item.pieces do
                local piece = FloorLayout.floors[item.floor].pieces[name]
                -- The way out of the wall is the piece's own x or z.
                local depth = if RoomDress.isSideways(item.floor)
                    then piece.center[1] + piece.size[1] / 2 else piece.center[3] + piece.size[3] / 2
                inside = math.min(inside, item.at[1] - depth)
            end
            for _, piece in if item.asset then KitIndex.find(item.asset).pieces else {} do
                -- The details are made facing the other way.
                local front = if item.kind == "Wall" then piece.at[3] + piece.size[3] / 2 else piece.size[3] / 2 - piece.at[3]
                inside = math.min(inside, item.at[1] - front * item.scale[3])
            end
        end
    end
    assert(inside < face, `floor {number}: nothing on the east wall`)
    local before: vector? = nil
    for step = 0, math.floor((face - BODY) * 10) do
        local head = vector.create(step / 10, 4.5, 0)
        local eye = RoomCamera.keepInside(box, head, head + vector.create(12, 4, 0))
        local limit = math.max(inside - LENS, head.x)
        assert(eye.x <= limit + 0.001, `floor {number}: the camera is {eye.x - inside} inside a wall piece`)
        assert(not before or vector.magnitude(eye - (before :: vector)) < 0.35, `floor {number}: the camera jumps at {head.x}`)
        before = eye
    end
end

-- The lobby is Gemini's model over hidden blocks, which Roblox's camera does not see. It stays inside the model.
do
    local Layout = require("../src/server/Art/Layout") :: any
    local floorAt = vector.create(-160, 100, 0)
    local lobby = RoomCamera.inside(floorAt, vector.create(80, 0, 40), RoomCamera.HEIGHTS.Lobby)
    local head = floorAt + vector.create(-2, 4.5, 9)
    for _, away in { vector.create(0, 6, 40), vector.create(0, 40, 5), vector.create(60, 3, 0), vector.create(-60, 3, -30) } do
        local eye = RoomCamera.keepInside(lobby, head, head + away) - floorAt
        -- The trim on the walls is half a stud deep, the beams under the ceiling hang down to 19.1.
        assert(math.abs(eye.x) <= 39 and math.abs(eye.z) <= 19 and eye.y <= 18.6 and eye.y > 0, `the camera left the lobby: {eye}`)
    end
    assert(RoomCamera.HEIGHTS.Lobby == Layout.lobby.wallHeight, "as high as its walls")
end

-- With a wall right behind them the camera ends up in the player's own body, which must not cover the screen then.
assert(RoomCamera.fade(0.23) == 1, "inside the head nothing of the body is left")
assert(RoomCamera.fade(3) == 0 and RoomCamera.fade(12) == 0, "from a step away it is whole")
local last = 1
for step = 0, 40 do
    local now = RoomCamera.fade(step / 10)
    assert(now >= 0 and now <= 1 and now <= last, `it only gets clearer: {now} at {step / 10}`)
    last = now
end

print("Room camera checks passed")
