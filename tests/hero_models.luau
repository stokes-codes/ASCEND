--!strict
-- The uploaded models have to sit where the greybox parts are, or an attack would look different from what hits.
local Layout = require("../src/client/Art/ModelLayout") :: any

local function near(actual: { number }, expected: { number }, label: string)
    for axis = 1, 3 do
        assert(math.abs(actual[axis] - expected[axis]) < 0.002, `{label}: axis {axis} is {actual[axis]}, expected {expected[axis]}`)
    end
end

-- Mesh centers above the floor, from the artist's import notes, turned to face -Z.
local CENTERS: { [string]: { number } } = {
    Torso = { 0, 3.207, 0.076 }, Head = { 0, 5.201, 0.074 }, Chest = { 0, 3.48, -0.334 },
    LeftLeg = { -0.4, 1.185, -0.051 }, RightLeg = { 0.4, 1.185, -0.051 },
}
for name, center in CENTERS do
    local piece = Layout.stalker[name]
    local rest = Layout.limbRest[piece.limb]
    near({ rest[1] + piece.offset[1], rest[2] + piece.offset[2] + Layout.rootHeight, rest[3] + piece.offset[3] }, center, name)
end

-- Every limb the server moves has a model, and the eyes and claws point forward, which is -Z.
for limb in Layout.limbRest do
    local found = false
    for _, piece in Layout.stalker do
        found = found or piece.limb == limb
    end
    assert(found, limb .. " has no model")
end
assert(Layout.stalker.Eyes.offset[3] < Layout.stalker.Head.offset[3], "the eyes are at the back")
for _, side in { "Left", "Right" } do
    local sign = if side == "Left" then -1 else 1
    local arm, forearm = Layout.stalker[side .. "Arm"], Layout.stalker[side .. "Forearm"]
    assert(arm.limb == side .. "Arm" and forearm.limb == side .. "Arm", side .. " pieces hang on the wrong arm")
    assert(forearm.glows and not arm.glows, "only the forearm shows the swipe")
    assert(forearm.offset[1] * sign > 0 and forearm.offset[3] < 0, side .. " claws point backwards or inwards")
end

-- The same for the Vault Warden, against the parts the server moves.
local BodyPlans = require("../src/server/Enemies/BodyPlans") :: any
local WARDEN: { [string]: { number } } = {
    Torso = { 0.005, 3.985, 0.041 },
    Head = { 0.002, 6.440, -0.107 },
    Chest = { 0.000, 4.350, -0.780 },
    LeftArm = { 1.710, 3.620, 0.003 },
    RightArm = { -1.708, 3.620, 0.001 },
    LeftLeg = { 0.783, 1.386, -0.088 },
    RightLeg = { -0.781, 1.386, -0.089 },
    VaultMaul = { 2.180, 2.325, -0.074 },
    VaultShield = { -2.405, 2.830, -0.281 },
    WeaponGlow = { 2.180, 1.340, -0.060 },
    ShieldGlow = { -2.760, 2.950, -0.280 },
}
for kind, enemy in Layout.enemies do
    local plan = BodyPlans[kind]
    local places: { [string]: { number } } = {}
    for name, limb in plan.limbs do
        places[name] = limb.at
    end
    for _, piece in plan.decor do
        places[piece.name] = piece.at
    end
    assert(math.abs(plan.limbs.Chest.size[2] - enemy.chestHeight) < 0.006, kind .. " chest light has another size")
    for name, piece in enemy.pieces do
        assert(places[piece.limb], `{kind} {name} hangs on nothing`)
        assert(Layout.meshes[enemy.prefix .. name], `no mesh for {kind} {name}`)
    end
    if kind == "VaultWarden" then
        for name, center in WARDEN do
            local piece = enemy.pieces[name]
            local rest = places[piece.limb]
            near({ rest[1] + piece.offset[1], rest[2] + piece.offset[2] + plan.height, rest[3] + piece.offset[3] }, center, name)
        end
        assert(enemy.pieces.WeaponGlow.glows and enemy.pieces.ShieldGlow.glows, "the maul and shield light up for their warnings")
    end
end

-- Gemini's enemies of Floors 6 to 100: all the pieces of a limb together fill the part that the server moves. Joshua,
-- 2026-12-30: "why are they just blobs and bricks instead of what gemini sent". So nobody who has attacks goes without.
local fighters: { string } = {}
for _, realm in {
    require("../src/server/Enemies/DepthsTuning") :: any, require("../src/server/Enemies/ShatteredTuning") :: any,
    require("../src/server/Enemies/FallenTuning") :: any, require("../src/server/Enemies/BossTuning") :: any,
} do
    for kind in realm do
        table.insert(fighters, kind)
    end
end
assert(#fighters == 38, `{#fighters} kinds with attacks`)
for _, kind in fighters do
    local enemy, plan = Layout.enemies[kind], BodyPlans[kind]
    assert(enemy, kind .. " has no model")
    local boxes: { [string]: { low: { number }, high: { number } } } = {}
    for name, piece in enemy.pieces do
        local box = boxes[piece.limb] or { low = { 99, 99, 99 }, high = { -99, -99, -99 } }
        boxes[piece.limb] = box
        for axis = 1, 3 do
            box.low[axis] = math.min(box.low[axis], piece.offset[axis] - piece.size[axis] / 2)
            box.high[axis] = math.max(box.high[axis], piece.offset[axis] + piece.size[axis] / 2)
        end
        local glow = string.find(piece.limb, "Glow$") ~= nil
        assert(piece.glows == glow, `{kind} {name}: only what strikes lights up`)
        assert(enemy.looks[name] or enemy.look, `{kind} {name} has no look`)
    end
    local parts: { [string]: { number } } = {}
    for name, limb in plan.limbs do
        parts[name] = limb.size
    end
    for _, piece in plan.decor do
        parts[piece.name] = piece.size
    end
    for name, size in parts do
        local box = boxes[name]
        assert(box, `{kind} {name} has no model`)
        for axis = 1, 3 do
            assert(math.abs(box.low[axis] + size[axis] / 2) < 0.03 and math.abs(box.high[axis] - size[axis] / 2) < 0.03, `{kind} {name}: the model sticks out along axis {axis}`)
        end
    end
end

-- The gate and the Keeper stand on their greybox parts. The way through the gate stays open.
near(Layout.world.Sanctuary.pieces[1].at, { 0, 0, -19 }, "gate")
for _, piece in Layout.world.Sanctuary.pieces do
    assert(piece.at[2] == 0, piece.kind .. " floats")
    if piece.kind == "Keeper" then
        near(piece.at, { -9, 0, -8 }, "Keeper")
    elseif piece.kind == "Brazier" then
        assert(math.abs(piece.at[1]) > 5.97 + 1.6, "a brazier stands in the gate")
    end
end
for index, side in { -1, 1 } do
    near(Layout.world.CinderLanding.pieces[index].at, { 13 * side, 0, 0 }, "pillar")
end

-- Only the parts a model replaces are hidden. Floors, walls and tells never are.
for _, name in { "TowerGate", "Keeper", "KeeperRobe" } do
    assert(Layout.isReplaced("Sanctuary", name), name .. " shows through its model")
end
assert(Layout.isReplaced("CinderLanding", "Pillar") and Layout.isReplaced("CinderLanding", "KIT_PillarCap"))
for _, name in { "Floor", "Wall", "SpawnPad", "Tell", "Trim", "KIT_Pillar_Tall" } do
    assert(not Layout.isReplaced("Sanctuary", name) and not Layout.isReplaced("CinderLanding", name), name .. " is hidden")
end

-- One id per upload, and every mesh that is used exists.
local seen: { [number]: string } = {}
for name, id in Layout.meshes do
    assert(type(id) == "number" and id > 0 and id % 1 == 0, name .. " has no id")
    assert(not seen[id], `{name} and {seen[id]} share an id`)
    seen[id] = name
end
for name in Layout.stalker do
    assert(Layout.meshes["Stalker_" .. name], "no mesh for " .. name)
end
for _, room in Layout.world do
    for _, piece in room.pieces do
        for _, part in Layout.kinds[piece.kind] do
            assert(Layout.meshes[part.mesh], "no mesh for " .. part.mesh)
        end
    end
end

print("Hero model checks passed")
