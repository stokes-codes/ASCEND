--!strict
-- Gemini's uploaded models as data (client/Art/Kits): every piece can be loaded, no name means two things, and the lobby
-- and the arena are covered where the server builds them.
local KitIndex = require("../src/client/Art/KitIndex") :: any
local KitRooms = require("../src/client/Art/KitRooms") :: any
local Bastion = require("../src/shared/Bastion") :: any
local BastionBlocks = require("../src/server/Art/BastionBlocks") :: any
local Layout = require("../src/server/Art/Layout") :: any
local ModelLayout = require("../src/client/Art/ModelLayout") :: any
local Modes = require("../src/shared/Modes") :: any
local PowerIcons = require("../src/client/Art/PowerIcons") :: any
local Skills = require("../src/shared/Skills") :: any
local Store = require("../src/shared/Store") :: any
local RoomPlans = require("../src/server/Tower/RoomPlans") :: any

local count = 0
local function check(passed: boolean, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end

-- The data
local owner: { [string]: string } = {}
for name, kit in KitIndex.kits do
    for asset, pieces in kit.assets do
        check(owner[asset] == nil, `{asset} is in {name} and in {owner[asset]}`)
        owner[asset] = name
        check(next(pieces) ~= nil, `{asset} is empty`)
        for piece, data in pieces do
            local label = `{name}/{asset}/{piece}`
            check(data.mesh > 1e9 and data.mesh % 1 == 0, `{label}: no asset id`)
            local look = kit.looks[data.look]
            check(look ~= nil, `{label}: no look {data.look}`)
            check((look.surface ~= nil) ~= (look.color ~= nil), `{label}: a texture or a color, not both`)
            check(data.size[1] > 0 and data.size[2] > 0 and data.size[3] > 0, `{label}: flat`)
        end
        check(KitIndex.find(asset).pieces == pieces, `{asset} is not found`)
    end
end
check(KitIndex.find("nonsense") == nil, "an unknown name finds something")

local function box(asset: string): ({ number }, { number })
    local low, high = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
    for _, piece in KitIndex.find(asset).pieces do
        for axis = 1, 3 do
            low[axis] = math.min(low[axis], piece.at[axis] - piece.size[axis] / 2)
            high[axis] = math.max(high[axis], piece.at[axis] + piece.size[axis] / 2)
        end
    end
    return low, high
end

-- The rooms
for name, room in KitRooms do
    for _, item in room do
        check(KitIndex.find(item.asset) ~= nil, `{name}: no model {item.asset}`)
        check(#item.at == 3, `{name}: {item.asset} has no place`)
    end
end
local function placed(room: { any }, asset: string): { any }
    local found = {}
    for _, item in room do
        if item.asset == asset then
            table.insert(found, item)
        end
    end
    return found
end

-- The lobby: a gate for each way to play, the shop where the server puts it, and a shell as large as the room.
for _, mode in Modes.list do
    if mode.gate then
        local gates = placed(KitRooms.Lobby, if mode.world == "Limitless" then "gate_limitless" else "gate_solo")
        check(#gates == 1 and gates[1].at[1] == mode.gate and gates[1].at[3] == Layout.lobby.gateZ, `{mode.id}: its gate is somewhere else`)
    end
end
local shop = placed(KitRooms.Lobby, "robux_shop_alcove")
check(#shop == 1 and shop[1].at[1] == Layout.lobby.shop.x and shop[1].at[3] == Layout.lobby.shop.z, "the shop is somewhere else")
local low, high = box("lobby_floor")
check(high[1] - low[1] >= Layout.lobby.width and high[3] - low[3] >= Layout.lobby.depth, "the floor of the lobby is too small")
check(#placed(KitRooms.Lobby, "lobby_walls") == 1 and #placed(KitRooms.Lobby, "lobby_ceiling") == 1, "the lobby is open")

-- The Bastion: every model where the server has its place, and a model over every gray block.
local function stands(asset: string, at: { number })
    for _, item in placed(KitRooms.Bastion, asset) do
        if item.at[1] == at[1] and item.at[3] == at[2] then
            return check(true, asset)
        end
    end
    check(false, `{asset} is not at {at[1]}, {at[2]}`)
end
for _, gate in Bastion.gates do
    stands(if gate.world == "Tower" then "tower_gatehouse" else "limitless_observatory", gate.at)
    stands(if gate.world == "Tower" then "campaign_portal" else "limitless_portal", gate.at)
end
for _, bay in Bastion.bays do
    local mode = Modes.get(bay.mode)
    stands(`{if mode.world == "Tower" then "tower" else "limitless"}_bay_{mode.size}`, bay.at)
end
stands("shop_stall", Bastion.shop)
for _, at in Bastion.dummies do
    stands("training_dummy", at)
end
-- The wares of the stall: what the shop really has, inside the stall, over the counter and clear of each other.
local wares: { any } = {}
for _, item in KitRooms.Bastion do
    if item.isLate then
        table.insert(wares, item)
    end
end
check(#wares >= 5, "the stall is empty")
local sold: { [string]: boolean } = {}
for _, look in Store.looks do
    if look.model then
        sold[look.model] = true
    end
end
local lastEnd = -math.huge
table.sort(wares, function(a, b) return a.at[1] < b.at[1] end)
for _, item in wares do
    check(sold[item.asset], `{item.asset} hangs in the stall, and the shop does not have it`)
    local from, to = box(item.asset)
    check((item.turn or 0) % 180 == 0, `{item.asset} hangs across`)
    local left, right = from[1], to[1]
    if item.turn == 180 then
        left, right = -to[1], -from[1]
    end
    check(item.at[1] + left > lastEnd, `{item.asset} is in its neighbor`)
    lastEnd = item.at[1] + right
    check(item.at[1] + left > Bastion.shop[1] - 5.2 and lastEnd < Bastion.shop[1] + 5.2, `{item.asset} is outside the stall`)
    check(item.at[2] + from[2] > 2.3 and item.at[2] + to[2] < 7.6, `{item.asset} is behind the counter or in the roof`)
    check(item.at[3] > Bastion.shop[2] - 3.3 and item.at[3] < Bastion.shop[2], `{item.asset} is in a wall or on the counter`)
end
for _, block in BastionBlocks do
    check(ModelLayout.isReplaced("Bastion", block.name), `the gray {block.name} shows through the models`)
end
for index, x in Bastion.statues.x do
    local guard = ModelLayout.world.Bastion.pieces[index]
    check(guard.at[1] == x and guard.at[2] == Bastion.statues.plinth and guard.at[3] == Bastion.statues.z, "a guard beside its plinth")
end

-- The arena: as large as the server's, with a gate at every way in, and nothing in the middle.
local arena = RoomPlans.arena()
low, high = box("limitless_floor")
check(high[1] - low[1] >= 100 and high[3] - low[3] >= 100, "the floor of the arena is too small")
local gates = placed(KitRooms.Limitless, "gate_limitless")
check(#gates == #arena.spawns, "a way in without a gate")
for index, gate in gates do
    local spawn = arena.spawns[index]
    local out = math.sqrt(gate.at[1] ^ 2 + gate.at[3] ^ 2)
    check(out > 42, `gate {index} stands in the fight`)
    -- Behind the place the enemy appears at, and turned to the middle.
    check(math.abs(gate.at[1] / out - spawn[1] / 38) < 0.01 and math.abs(gate.at[3] / out - spawn[3] / 38) < 0.01, `gate {index} is not behind its spawn`)
    local turn = math.rad(gate.turn)
    check(math.abs(math.sin(turn) + gate.at[1] / out) < 0.01 and math.abs(math.cos(turn) + gate.at[3] / out) < 0.01, `gate {index} looks away`)
end

-- The painted pictures: every place has one, and none is used twice.
local usedBy: { [number]: string } = {}
local function picture(id: any, label: string)
    check(type(id) == "number" and id > 1e9 and id % 1 == 0, `{label}: no picture`)
    check(usedBy[id] == nil, `{label} has the picture of {usedBy[id]}`)
    usedBy[id] = label
end
for name, id in Modes.pictures do
    picture(id, name)
end
for _, pass in Store.passes do
    -- The card of a sword or an armor shows the real model.
    if pass.gear then
        check(KitIndex.find(pass.gear) ~= nil, `{pass.id}: no model`)
    elseif not pass.floor then
        picture(pass.picture, pass.id)
    end
end
picture(Store.art.header, "the shop's head")
picture(Store.art.vipRibbon, "the ribbon")
local icons = 0
for name, icon in PowerIcons.icons do
    icons += 1
    for _, state in { "ready", "cooldown", "locked" } do
        picture(icon[state], `{name} {state}`)
    end
end
check(icons == 19, "an icon too many or too few")
for _, action in { "Basic", "Dodge", "Parry", "Block" } do
    check(PowerIcons.of(nil, action) == PowerIcons.icons[action], `{action} looks the same with every power`)
end
for _, power in Skills.powers do
    check(PowerIcons.icons[power] ~= nil, `{power}: no icon for its card`)
    for _, action in Skills.order do
        check(PowerIcons.of(power, action) ~= nil and PowerIcons.of(nil, action) == nil, `{power} {action}: icon`)
    end
end
print(`Kit checks passed ({count})`)
