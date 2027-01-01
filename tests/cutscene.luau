-- Run: luau tests/cutscene.luau
-- The camera paths of the short scenes. Floor 1 is in studs from the player's entrance: +x right, +y up, -z into the room.
local CutsceneShots = require("../src/client/Effects/CutsceneShots") :: any
local Farewell = require("../src/client/Effects/Farewell") :: any
local EnemyClips = require("../src/client/Effects/EnemyClips") :: any
local FloorPlans = require("../src/server/Tower/FloorPlans") :: any
local Future = require("../src/server/Enemies/FutureTuning") :: any
local Layout = require("../src/server/Art/Layout") :: any
local WholeRooms = require("../src/server/Tower/WholeRooms") :: any
local Bosses = require("../src/server/Enemies/BossTuning") :: any
local PlayerClips = require("../src/client/Effects/PlayerClips") :: any
local RollMotion = require("../src/client/Effects/RollMotion") :: any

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

-- Visits every frame of a scene.
local function every(shots: any, visit: (at: vector, look: vector, time: number) -> ())
    for frame = 0, math.floor(CutsceneShots.duration(shots) / FRAME) - 1 do
        local at, look = CutsceneShots.sample(shots, frame * FRAME)
        visit(at, look, frame * FRAME)
    end
end
-- The nearest the line of sight comes to a standing body, seen from above.
local function clearance(at: vector, look: vector, x: number, z: number): number
    local wayX, wayZ = look.x - at.x, look.z - at.z
    local part = math.clamp(((x - at.x) * wayX + (z - at.z) * wayZ) / (wayX * wayX + wayZ * wayZ), 0, 1)
    return math.sqrt((at.x + wayX * part - x) ^ 2 + (at.z + wayZ * part - z) ^ 2)
end

-- From its feet: +x its right, -z the way it faces, which is towards the entrance.
local SPAWN = { [5] = FloorPlans[5].spawns[1] }
local SOLIDS = { [5] = FloorPlans[5].solids }
for _, floor in { 25, 50, 75, 100 } do
    SPAWN[floor], SOLIDS[floor] = WholeRooms[floor].places[1], WholeRooms[floor].solids
end
test("every boss has a scene of its own, over exactly when it may fight", function()
    local paths: { [string]: boolean } = {}
    for floor in SPAWN do
        local boss = CutsceneShots.Bosses[floor]
        check(boss ~= nil and #boss.title > 0 and #boss.line > 0, `floor {floor} has no scene`)
        local info = Bosses[boss.kind]
        local rise = if info then info.rise else Future.HollowSentinel.rise
        local seconds = CutsceneShots.duration(boss.shots)
        check(seconds <= 3.5, `{boss.kind}: {seconds} s`)
        check(#boss.line <= 17 * seconds, `{boss.kind} speaks too fast to read`)
        check(math.abs(boss.from + seconds - rise) < 1e-6, `{boss.kind} ends with the rise`)
        check(boss.from < EnemyClips.ENTRANCES[boss.rises].lights, `{boss.kind} is seen waking up`)
        local first = tostring(boss.shots[1].from)
        check(not paths[first], `{boss.kind} has the path of another`)
        paths[first] = true
    end
end)
local function checkRoom(floor: number, shots: any, aims: number)
    local spawn = SPAWN[floor]
    every(shots, function(at, look, time)
        local x, z = spawn[1] - at.x, spawn[3] - at.z
        local label = string.format("floor %d, %.2f s at %.1f, %.1f, %.1f", floor, time, x, at.y, z)
        check(at.y > 0.8 and at.y < 14, "height " .. label)
        check(vector.magnitude(vector.create(at.x, 0, at.z)) > 6.5, "too close " .. label)
        for _, solid in SOLIDS[floor] do
            if solid.name ~= "Floor" and solid.kind ~= "ground" then
                local turn = math.rad(solid.turn or 0)
                local east, south = x - solid.at[1], z - solid.at[3]
                local along = east * math.cos(turn) - south * math.sin(turn)
                local across = east * math.sin(turn) + south * math.cos(turn)
                local inside = math.abs(along) < solid.size[1] / 2 + 1 and math.abs(across) < solid.size[3] / 2 + 1
                check(not inside, solid.name .. " " .. label)
            end
        end
        local offset = look - at
        check(math.abs(offset.y) / vector.magnitude(offset) < 0.8, "too steep " .. label)
        check(clearance(at, look, 0, 0) < aims, "looks past it " .. label)
    end)
end
test("the camera of a boss stays in the room, off the walls and out of the body", function()
    for floor in SPAWN do
        checkRoom(floor, CutsceneShots.Bosses[floor].shots, 2)
    end
end)

-- Joshua, 2027-01-01: Cinderlock's defeat first, then the other four.
test("every beaten boss has a farewell of its own, in the same room, and nobody stands in the picture", function()
    local clips: { [string]: boolean }, paths: { [string]: boolean } = {}, {}
    for floor in SPAWN do
        local farewell = CutsceneShots.Farewells[floor]
        check(farewell ~= nil, `floor {floor} has no farewell`)
        check(farewell.kind == CutsceneShots.Bosses[floor].kind, `floor {floor} says goodbye to somebody else`)
        local seconds, clip = farewell.seconds, EnemyClips.ENTRANCES[farewell.clip]
        check(clip ~= nil and not clips[farewell.clip], `{farewell.clip} is no clip of its own`)
        clips[farewell.clip] = true
        check(math.abs(clip.seconds - seconds) < 1e-6 and clip.keys[#clip.keys].at <= seconds, `{farewell.clip} has another length`)
        -- The story director, 2027-01-01 (issue 7, comment 8292676057): 6 to 12 s, and three voices.
        check(seconds >= 6 and seconds <= 12, `{farewell.kind}: {seconds} s`)
        check(#farewell.lines == 3 and farewell.lines[1].speaker ~= "Keeper" and farewell.lines[1].speaker ~= "You", `{farewell.kind} says nothing`)
        check(farewell.lines[2].speaker == "Keeper" and farewell.lines[3].speaker == "You", `{farewell.kind}: who answers`)
        check(farewell.fire.to >= farewell.lines[1].ends or floor == 50 or floor == 100, `{farewell.kind} speaks after its light is out`)
        check(not farewell.ash or farewell.ash.from >= farewell.lines[1].ends, `{farewell.kind} is ash and still speaks`)
        local ends = 0
        for _, line in farewell.lines do
            check(line.at >= ends and line.ends <= seconds, `"{line.text}" has no time of its own`)
            check((line.ends - line.at) * 17 >= #line.text, `"{line.text}" is too fast to read`)
            ends = line.ends
            -- The lore bible: short lines, and nobody calls a boss he or she.
            check(#line.text <= 48, `"{line.text}" is too long`)
            for word in string.gmatch(string.lower(line.text), "%a+") do
                check(not table.find({ "he", "she", "him", "her", "his", "hers" }, word), `"{line.text}" says {word}`)
            end
        end
        check(farewell.fire.from < farewell.fire.to and farewell.fire.to <= seconds, `{farewell.kind}: the light in the chest`)
        local ash, lays = farewell.ash, farewell.lays
        check((ash ~= nil) == (lays ~= nil), `{farewell.kind} leaves without its weapon`)
        if ash then
            check(lays < ash.from and ash.from < ash.to and ash.to <= seconds, `{farewell.kind}: order of events`)
        end
        local pad = farewell.pad
        check((pad ~= nil) == (#farewell.shots > 0), `{farewell.kind}: the player is moved only for a camera`)
        if pad then
            check(math.abs(CutsceneShots.duration(farewell.shots) - seconds) < 1e-6, `{farewell.kind}: the camera stops early`)
            -- The Uncrowned walks away, and the camera looks after him.
            checkRoom(floor, farewell.shots, if floor == 100 then 4 else 2.6)
            check(vector.magnitude(pad) > 7, "the player stands inside the boss")
            every(farewell.shots, function(at)
                check(vector.magnitude(vector.create(at.x - pad.x, 0, at.z - pad.z)) > 3, "the camera is inside the player")
            end)
            local first = tostring(farewell.shots[1].from)
            check(not paths[first], `{farewell.kind} has the path of another`)
            paths[first] = true
        end
    end
    -- The plan: the first one is short and leaves the camera to the player.
    check(#CutsceneShots.Farewells[5].shots == 0, "the Sentinel")
    for floor in SPAWN do
        check(CutsceneShots.Farewells[floor].seconds >= CutsceneShots.Farewells[5].seconds, `{floor} is shorter than the first one`)
    end
end)

test("the last reflection of Glasscrown bows a moment late, and all are dark before her crown breaks", function()
    local times = CutsceneShots.Farewells[50].props
    local bows = times.bows
    check(#bows >= 3, "reflections")
    local usual = bows[2] - bows[1]
    for index = 2, #bows do
        check(bows[index] > bows[index - 1], "one by one")
    end
    check(bows[#bows] - bows[#bows - 1] >= usual * 1.6, "the last one is not late")
    check(bows[#bows] + times.bowSeconds <= times.breaks, "somebody still bows while the crown breaks")
    check(times.lifts < times.breaks and times.breaks < CutsceneShots.Farewells[50].ash.from, "the crown")
end)

test("the plates are back in the floor before Riftmason sets the last stone, and the steps come as he goes", function()
    local farewell = CutsceneShots.Farewells[75]
    local times = farewell.props
    check(times.closes.from < times.closes.to and times.closes.to <= times.sets.from, "the floor")
    check(times.sets.from < times.sets.to and times.sets.to < farewell.ash.from, "the last stone")
    check(times.steps.from >= farewell.ash.from and times.steps.to <= farewell.seconds, "the steps")
end)

test("The Uncrowned walks away from the player, stops before the seat, and the crown comes to rest near the player", function()
    local farewell = CutsceneShots.Farewells[100]
    local times = farewell.props
    local x0, z0, turn0 = CutsceneShots.walkAt(times.walk, 0)
    check(x0 == 0 and z0 == 0 and turn0 == 0, "starts where he entered")
    local x1, z1, turn1 = CutsceneShots.walkAt(times.walk, farewell.seconds)
    check(math.abs(turn1 - 180) < 1e-6, "faces the seat")
    local gap = times.seat.z - 3.1 - z1
    check(gap > 1.5 and gap < 6 and math.abs(x1 - times.seat.x) < 0.1, `{gap} studs before the seat: he neither sits nor stands in it`)
    local last = 0
    for frame = 0, 70 do
        local _, z = CutsceneShots.walkAt(times.walk, frame / 10)
        check(z >= last and z - last < 1, "walks, and does not slide")
        last = z
    end
    check(times.slips >= times.walk.to, "the crown slips after he has stopped")
    local rest, pad = times.crownRests, farewell.pad
    local near = vector.magnitude(vector.create(rest.x - pad.x, 0, rest.z - pad.z))
    check(near > 1.5 and near < 4.5, `the crown rests {near} studs from the player`)
    check(times.daylight.from > times.slips and times.daylight.to <= farewell.seconds, "the daylight")
    -- The seat has to fit in the room, in front of the wall.
    local spawn = SPAWN[100]
    for _, solid in SOLIDS[100] do
        if solid.name == "Edge41" then
            check(spawn[3] - times.seat.z - 3.1 > solid.at[3] + 1, "the seat is in the wall")
        end
    end
end)

test("the question after Floor 100 waits for the farewell", function()
    local farewell = Farewell.new()
    local asked = 0
    local function ask()
        asked += 1
    end
    farewell.after("x", ask)
    check(asked == 1, "nothing plays: at once")
    farewell.ready(100)
    check(farewell.plays({ phase = "Cleared", encounterId = "x", floor = 100 }), "first win")
    farewell.after("x", ask)
    check(asked == 1, "asked over the scene")
    farewell.finish("x")
    farewell.finish("x")
    check(asked == 2, "asked once when it is over")
end)

test("the farewell plays once per visit, and the victory waits exactly for it", function()
    local farewell = Farewell.new()
    local function view(phase: string, id: string, floor: number): any
        return { phase = phase, encounterId = id, floor = floor }
    end
    check(not farewell.plays(view("Boss", "a", 25)), "still fighting")
    check(not farewell.plays(view("Cleared", "a", 24)), "no scene on 24")
    check(not farewell.plays(view("Cleared", "a", 0)), "Limitless")
    check(not farewell.plays(view("Cleared", "z", 25)), "nobody to say goodbye to: the body never arrived")
    farewell.ready(25)
    check(farewell.plays(view("Cleared", "a", 25)), "first win")
    check(farewell.plays(view("Cleared", "a", 25)), "the same news again")
    check(farewell.waits("a"), "victory waits")
    local told = 0
    farewell.onOver(function(id)
        told += if id == "a" then 1 else 0
    end)
    farewell.finish("a")
    farewell.finish("a")
    check(told == 1 and not farewell.waits("a"), "over once")
    check(not farewell.plays(view("Cleared", "a", 25)), "not again after it was seen")
    check(not farewell.plays(view("Cleared", "b", 25)), "nor at the next win")
    farewell.finish("unknown")
    check(told == 1, "nothing to end")
end)

-- The opening is in studs from the middle of the Sanctuary's floor, -z towards the gate.
local opening = CutsceneShots.Opening
local home = Layout.sanctuary
local fallen = home.spawnPadOffset
test("the opening puts the player where the server's pad is", function()
    check(opening.pad.x == fallen.x and opening.pad.z == fallen.z, "pad")
end)
test("the opening is short, in the room and never inside somebody", function()
    local seconds = CutsceneShots.duration(opening.shots)
    check(seconds >= 10 and seconds <= 17, `{seconds} s`)
    every(opening.shots, function(at, look, time)
        local label = string.format("%.2f s at %.1f, %.1f, %.1f", time, at.x, at.y, at.z)
        check(math.abs(at.x) < home.width / 2 - 2 and math.abs(at.z) < home.depth / 2 - 2, "wall " .. label)
        check(at.y > 1 and at.y < 12, "height " .. label)
        local offset = look - at
        check(math.abs(offset.y) / vector.magnitude(offset) < 0.8, "too steep " .. label)
        local x, z = CutsceneShots.keeperAt(time)
        check((at.x - x) ^ 2 + (at.z - z) ^ 2 > 1.8 ^ 2, "in the Keeper " .. label)
        check(at.y > 7 or (at.x - fallen.x) ^ 2 + (at.z - fallen.z) ^ 2 > 2.5 ^ 2, "in the player " .. label)
    end)
end)
test("nobody hides the Keeper while they speak, nor the gate at the end", function()
    local cut2 = opening.shots[1].seconds
    local cut3 = cut2 + opening.shots[2].seconds
    local cut4 = cut3 + opening.shots[3].seconds
    every(opening.shots, function(at, look, time)
        local label = string.format("%.2f s", time)
        local x, z = CutsceneShots.keeperAt(time)
        if time >= cut2 and time < cut3 then
            check(clearance(at, vector.create(x, 0, z), fallen.x, fallen.z) > 2.4, "the player hides the Keeper " .. label)
            local toKeeper, ahead = math.atan2(x - at.x, at.z - z), math.atan2(look.x - at.x, at.z - look.z)
            check(math.abs(math.deg(toKeeper - ahead)) < 30, "the Keeper is out of the picture " .. label)
        elseif time >= cut4 + FRAME then
            -- Over the player's head, or past them.
            local rise = (look.y - at.y) / (at.z - look.z)
            local over = at.y + rise * (at.z - fallen.z) > 6.2
            check(over or clearance(at, look, fallen.x, fallen.z) > 2.4, "the player hides the gate " .. label)
        end
    end)
end)
test("the Keeper walks in from their own place, and stops in front of the player", function()
    local x, z = CutsceneShots.keeperAt(0)
    check(x == home.keeperOffset.x and z == home.keeperOffset.z, "starts at home")
    local lastX, lastZ = x, z
    for frame = 1, math.floor(CutsceneShots.duration(opening.shots) / FRAME) do
        x, z = CutsceneShots.keeperAt(frame * FRAME)
        local speed = math.sqrt((x - lastX) ^ 2 + (z - lastZ) ^ 2) / FRAME
        check(speed < 8, `walks {speed} studs a second`)
        lastX, lastZ = x, z
    end
    local distance = math.sqrt((x - fallen.x) ^ 2 + (z - fallen.z) ^ 2)
    check(distance > 4 and distance < 9, `stops {distance} studs away`)
    check(z < fallen.z, "in front")
    -- The second picture shows them standing there.
    local arrived = opening.shots[1].seconds
    local nearX, nearZ = CutsceneShots.keeperAt(arrived)
    check((nearX - x) ^ 2 + (nearZ - z) ^ 2 < 2.5 ^ 2, "is nearly there by then")
end)
test("every line can be read, and is said by somebody", function()
    local seconds = CutsceneShots.duration(opening.shots)
    local before = 0
    for index, line in opening.lines do
        local nextAt = if opening.lines[index + 1] then opening.lines[index + 1].at else seconds
        check(line.at >= before, "order")
        check(line.ends <= nextAt, `line {index} runs into the next one`)
        local words = select(2, string.gsub(line.text, "%S+", ""))
        check(line.ends - line.at >= 0.8 + words * 0.2, `line {index} is gone too soon`)
        check(line.speaker == "Keeper" or line.speaker == "You", "speaker")
        check(CutsceneShots.lineAt(opening.lines, line.at + 0.01) == line, `line {index} shows`)
        before = line.ends
    end
    check(CutsceneShots.lineAt(opening.lines, 0) == nil, "starts in silence")
    check(CutsceneShots.lineAt(opening.lines, opening.lines[1].ends + 0.01) == nil, "a pause is empty")
end)
test("the opening begins in the dark and is bright before the first cut", function()
    check(CutsceneShots.darkness(0) == 1, "dark")
    check(CutsceneShots.darkness(opening.shots[1].seconds - 1) == 0, "bright")
    local last = 1
    for frame = 0, 300 do
        local dark = CutsceneShots.darkness(frame * FRAME)
        check(dark <= last, "never gets darker again")
        last = dark
    end
end)
test("the player is on their feet before the camera shows their face", function()
    check(PlayerClips.seconds("Arise") <= opening.shots[1].seconds + opening.shots[2].seconds, "stands up in time")
end)
test("reduced motion shows the same pictures without a moving camera", function()
    local last: vector? = nil
    local places = 0
    for frame = 0, math.floor(CutsceneShots.duration(opening.shots) / FRAME) - 1 do
        local at = CutsceneShots.sample(opening.shots, frame * FRAME, true)
        if at ~= last then
            places += 1
            last = at
        end
    end
    check(places == #opening.shots, `{places} pictures`)
    check(CutsceneShots.sample(opening.shots, CutsceneShots.duration(opening.shots), true) == nil, "ends")
end)
test("only somebody who never played sees the opening", function()
    local fresh = { level = 1, xp = 0, gold = 0 }
    check(CutsceneShots.isNewcomer(fresh), "new")
    for key, value in { level = 2, xp = 5, gold = 10, powerId = "Flame" } :: { [string]: any } do
        local known: any = table.clone(fresh)
        known[key] = value
        check(not CutsceneShots.isNewcomer(known), `{key} {value}`)
    end
    for _, broken in { 5, {}, { level = "1", xp = 0, gold = 0 } } :: { any } do
        check(not CutsceneShots.isNewcomer(broken), "broken data")
    end
end)

-- Joshua, 2026-12-29: "you get brought to the altar to roll for your ability… make rolls always give you flame (for now)"
local roll = CutsceneShots.Roll
test("the roll spins fast, slows down and stops on the power that was given", function()
    for index, power in RollMotion.POWERS do
        local last, seen, passed = nil :: number?, {}, 0
        local fastest, slowest = 0, math.huge
        for frame = 0, math.floor(RollMotion.SECONDS / FRAME) do
            local age = frame * FRAME
            local look = RollMotion.sample(age, index, false)
            local moved = if last then look.angle - last else 0
            check(moved >= -1e-9, "never turns back")
            if age > RollMotion.READY + 0.1 and age < RollMotion.READY + 0.6 then
                fastest = math.max(fastest, moved / FRAME)
            elseif age > RollMotion.LAND - 0.5 and age < RollMotion.LAND then
                slowest = math.min(slowest, moved / FRAME)
            end
            if not seen[look.front] then
                seen[look.front] = true
                passed += 1
            end
            last = look.angle
        end
        check(passed == #RollMotion.POWERS, "every power comes past, so it is worth watching")
        check(fastest > slowest * 20, `{power}: {fastest} to {slowest}`)
        local final = RollMotion.sample(RollMotion.LAND, index, false)
        check(final.front == power, `stops on {final.front} instead of {power}`)
        check(math.abs((final.angle + RollMotion.slotAngle(index)) % (2 * math.pi)) < 1e-6
            or math.abs((final.angle + RollMotion.slotAngle(index)) % (2 * math.pi) - 2 * math.pi) < 1e-6, "right in front")
    end
end)
test("the reveal comes after the stop, and reduced motion does not spin", function()
    check(RollMotion.sample(RollMotion.LAND - 0.01, 1, false).reveal == 0, "gives it away")
    check(RollMotion.sample(RollMotion.LAND + 0.6, 1, false).reveal == 1, "shown")
    check(RollMotion.SECONDS - RollMotion.LAND >= 2.5, "time to read it")
    local first = RollMotion.sample(0, 1, true).angle
    for frame = 0, math.floor(RollMotion.SECONDS / FRAME) do
        check(RollMotion.sample(frame * FRAME, 1, true).angle == first, "turns with reduced motion")
    end
end)
test("the camera of the roll waits for the press and stays inside the Sanctuary", function()
    check(math.abs(CutsceneShots.duration(roll.shots) - RollMotion.SECONDS) < 1e-6, `{CutsceneShots.duration(roll.shots)}`)
    check(math.abs(roll.shots[1].seconds - RollMotion.READY) < 1e-6, "waits at the end of the first shot")
    local before = CutsceneShots.sample(roll.shots, RollMotion.READY - 1e-4)
    local after = CutsceneShots.sample(roll.shots, RollMotion.READY)
    check(vector.magnitude(before - after) < 0.05, "no cut at the press")
    for frame = 0, math.floor(RollMotion.SECONDS / FRAME) - 1 do
        local at = CutsceneShots.sample(roll.shots, frame * FRAME)
        check(math.abs(at.x) < 12 and at.z > -16 and at.z < 24 and at.y > 1 and at.y < 11, tostring(at))
        for _, solid in { roll.pad, roll.altar } do
            check(vector.magnitude((at - solid) * vector.create(1, 0, 1)) > 2, `inside something at {at}`)
        end
    end
    for index, line in roll.lines do
        check(line.ends - line.at >= 1.8 and line.ends <= RollMotion.SECONDS, `line {index} is too short`)
        check(line.ends <= RollMotion.READY or line.at >= RollMotion.LAND, "nobody talks over the spin")
    end
end)

if #failures > 0 then
    error(`{#failures} of {count} cutscene checks failed:\n  ` .. table.concat(failures, "\n  "), 0)
end
print(`Cutscene checks passed ({count})`)
