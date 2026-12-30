--!strict
-- What the enemies of Floors 51 to 100 mark on the floor is what hits, and every attack has a look of its own.
local BodyPlans = require("../src/server/Enemies/BodyPlans") :: any
local Fallen = require("../src/server/Enemies/FallenTuning") :: any
local RealmTells = require("../src/client/Effects/RealmTells") :: any
local Reach = require("../src/server/Enemies/Reach") :: any
local Shattered = require("../src/server/Enemies/ShatteredTuning") :: any
local TellShape = require("../src/server/Enemies/TellShape") :: any

local count = 0
local function check(passed: boolean, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end
local ALONE = { Ring = true, Blink = true, Decree = true, Bond = true, Rally = true }
local AHEAD = vector.create(0, 0, -1)

-- Whether the strips the server lays down cover this spot.
local function marked(tellId: string, at: vector): boolean
    for _, strip in TellShape.strips(tellId) do
        local angle = math.rad(strip.degrees)
        local along, aside = -at.z * math.cos(angle) - at.x * math.sin(angle), at.x * math.cos(angle) - at.z * math.sin(angle)
        if along >= strip.from - 1e-6 and along <= strip.to + 1e-6 and math.abs(aside) <= strip.width / 2 + 1e-6 then
            return true
        end
    end
    return false
end

local attacks, rings, scars = RealmTells.make({})
for _, realm in { Shattered, Fallen } do
    for kind, info in realm do
        check(BodyPlans[kind] ~= nil, `{kind} has no body`)
        for _, move in info.moves do
            local area, circle = TellShape.area(move.id), TellShape.circle(move.id)
            check(type(attacks[move.id]) == "function", `{move.id} has no look`)
            if ALONE[move.shape] then
                check(area == nil and circle == nil, `{move.id} marks the floor around the enemy`)
                if move.shape == "Ring" or move.shape == "Blink" then
                    check(type(rings[kind]) == "function", `{kind} has no ring`)
                end
            elseif move.shape == "Circle" then
                check(circle == move.radius and type(rings[move.id]) == "function", `{move.id}: the circle`)
            elseif move.shape == "Halo" then
                check(area.from == move.inner and area.reach == move.radius and area.degrees == 360, `{move.id}: the halo`)
            elseif move.shape == "Cross" then
                check(area.reach == move.reach and area.width == move.width and area.turn == move.turn, `{move.id}: the cross`)
                for east = -move.reach, move.reach, 1.7 do
                    for north = -move.reach, move.reach, 1.7 do
                        local at = vector.create(east, 0, north)
                        local hits = Reach.inCross(vector.zero, AHEAD, at, move.reach, move.width, move.turn)
                        check(hits == marked(move.id, at), `{move.id} marks {at} {if hits then "too little" else "too much"}`)
                    end
                end
            elseif move.shape == "Fan" then
                check(area.reach == move.reach and area.degrees == move.arcDegrees and area.from == 0, `{move.id}: the fan`)
            else
                check(area.reach == move.distance + move.hitRadius and area.width == move.hitRadius * 2, `{move.id}: the line`)
            end
            check(not move.lingers or type(scars[kind]) == "function", `{move.id} leaves something nobody can see`)
        end
    end
end
-- An order has words, and they say what to do.
for _, realm in { Shattered, Fallen } do
    for _, info in realm do
        for _, move in info.moves do
            local order = RealmTells.ORDERS[move.id]
            check((order ~= nil) == (move.shape == "Decree"), `{move.id}: an order on the screen`)
            check(order == nil or order == move.rule, `{move.id} says {order} and means {move.rule}`)
        end
    end
end
print(`Realm tells checks passed ({count})`)
