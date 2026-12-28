-- Run: luau tests/cutscene.luau
-- The camera path of the Floor 1 reveal, in studs from the player's entrance: +x right, +y up, -z into the room.
local CutsceneShots = require("../src/client/Effects/CutsceneShots") :: any
local Layout = require("../src/server/Art/Layout") :: any

local count, failures = 0, {}
local function test(name: string, run: () -> ())
    count += 1
    local ok, message = pcall(run)
    if not ok then
        table.insert(failures, `{name}\n    {message}`)
    end
end
local function check(condition: boolean, message: string)
    if not condition then
        error(message, 3)
    end
end

local FRAME = 1 / 60
local scene = CutsceneShots.CinderLanding
local arena = Layout.arena
local entrance = arena.entranceOffset

local function each(visit: (at: vector, look: vector, time: number) -> ())
    local time = 0
    while true do
        local at, look = CutsceneShots.sample(scene, time)
        if not at then
            return
        end
        visit(at, look, time)
        time += FRAME
    end
end

test("it is short, and shorter than the wait for the second pair", function()
    local seconds = CutsceneShots.duration(scene)
    check(seconds >= 2.5 and seconds <= 5, `{seconds} s`)
end)
test("sampling covers exactly the length of the scene", function()
    check(CutsceneShots.sample(scene, 0) ~= nil, "start")
    check(CutsceneShots.sample(scene, CutsceneShots.duration(scene) - 0.001) ~= nil, "end")
    check(CutsceneShots.sample(scene, CutsceneShots.duration(scene)) == nil, "after")
    check(CutsceneShots.sample(scene, -1) ~= nil, "a clock that starts late shows the first frame")
end)
test("the camera stays inside the room, under the roof and off the floor", function()
    each(function(at, _, time)
        local x, z = at.x + entrance.x, at.z + entrance.z
        local label = string.format("%.2f s at %.1f, %.1f, %.1f", time, x, at.y, z)
        check(math.abs(x) <= arena.width / 2 - 2, "wall " .. label)
        check(math.abs(z) <= arena.depth / 2 - 1, "gate wall " .. label)
        check(at.y + entrance.y >= 2 and at.y + entrance.y <= 10, "height " .. label)
    end)
end)
test("the camera never passes through a pillar", function()
    local size = arena.pillarSize
    each(function(at, _, time)
        local x, y, z = at.x + entrance.x, at.y + entrance.y, at.z + entrance.z
        for _, pillarX in { -arena.pillarX, arena.pillarX } do
            local inside = math.abs(x - pillarX) < size.x / 2 + 1 and math.abs(z) < size.z / 2 + 1 and y < size.y + 1
            check(not inside, string.format("%.2f s", time))
        end
    end)
end)
test("it never looks straight up or down, or at its own place", function()
    each(function(at, look, time)
        local offset = look - at
        check(vector.magnitude(offset) > 2, string.format("too close at %.2f s", time))
        check(math.abs(offset.y) / vector.magnitude(offset) < 0.8, string.format("too steep at %.2f s", time))
    end)
end)
test("the camera glides: no jump and no jerk inside a shot", function()
    for _, shot in scene do
        local last: vector? = nil
        for frame = 0, math.floor(shot.seconds / FRAME) - 1 do
            local at = CutsceneShots.sample({ shot }, frame * FRAME)
            if last then
                check(vector.magnitude(at - last) < 0.6, `moved {vector.magnitude(at - last)} studs in one frame`)
            end
            last = at
        end
    end
end)
test("it ends behind the player, looking the way they face", function()
    local at, look = CutsceneShots.sample(scene, CutsceneShots.duration(scene) - 0.001)
    check(math.abs(at.x) < 0.5 and at.z > 3, "behind")
    check(look.z < -5 and math.abs(look.x) < 0.5, "facing in")
end)

if #failures > 0 then
    error(`{#failures} of {count} cutscene checks failed:\n  ` .. table.concat(failures, "\n  "), 0)
end
print(`Cutscene checks passed ({count})`)
