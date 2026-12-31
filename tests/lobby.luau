--!strict
-- The gates of the lobby: the server's room, the models on the screen and the walk-in zones agree.
local Layout = require("../src/server/Art/Layout") :: any
local ModelLayout = require("../src/client/Art/ModelLayout") :: any
local KitRooms = require("../src/client/Art/KitRooms") :: any
local Modes = require("../src/shared/Modes") :: any
local withGates: { any } = {}
for _, mode in Modes.list do
    if mode.gate then
        table.insert(withGates, mode)
    end
end

local count = 0
local function check(passed: boolean, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end
local lobby = Layout.lobby
-- Half of the gate model, and half of the way through it.
local HALF, OPEN = 5.97, 4

-- Every way to play has its own gate, and they do not touch.
local places: { number } = {}
for _, mode in withGates do
    check(type(mode.gate) == "number", `{mode.id} has no gate`)
    for _, other in places do
        check(math.abs(other - mode.gate) >= HALF * 2, `{mode.id}: its gate stands in another`)
    end
    table.insert(places, mode.gate)
    check(math.abs(mode.gate) + HALF <= lobby.width / 2, `{mode.id}: its gate leaves the room`)
end
-- Joshua, 2026-12-31: "the waiting area should just be a place where you pick if you wanna do the campain … or the limitless".
check(#withGates == 2 and Modes.gateAt(-14, -18) == "Solo" and Modes.gateAt(14, -18) == "Limitless", "two gates: the campaign and Limitless")

-- The server's posts and the models on the screen are where the list says.
local built: { [number]: boolean } = {}
for _, x in lobby.gateX do
    built[x] = true
end
local drawn: { [number]: boolean } = {}
for _, piece in ModelLayout.world.Lobby.pieces do
    local x = piece.at[1]
    if piece.kind == "Brazier" then
        for _, place in places do
            check(math.abs(x - place) > OPEN + 1.6, `a brazier at {x} stands in the way to the gate at {place}`)
        end
        check(math.abs(x) < lobby.width / 2 - 1.6, "a brazier in the wall")
    end
end
for _, item in KitRooms.Lobby do
    if string.sub(item.asset, 1, 5) == "gate_" then
        check(item.at[3] == lobby.gateZ, "a gate stands in front of the others")
        drawn[item.at[1]] = true
    end
end
for _, mode in withGates do
    check(built[mode.gate] and drawn[mode.gate], `{mode.id}: the gate is not in the room`)
end
check(ModelLayout.isReplaced("Lobby", "ModeGate"), "posts show through the models")
check(not ModelLayout.isReplaced("Lobby", "Floor"), "a floor is hidden")
for _, piece in ModelLayout.world.Lobby.pieces do
    check(piece.kind ~= "Keeper", "the Keeper belongs to the campaign")
end
-- The way up from the campaign's hall is where the server looks for it.
local gate: any = nil
for _, piece in ModelLayout.world.Sanctuary.pieces do
    gate = if piece.kind == "Gate" then piece else gate
end
check(gate ~= nil and gate.at[1] == 0 and gate.at[3] == Layout.sanctuary.gatePostZ, "the Sanctuary has no gate")

-- Walking in: only right at the gate, and one gate at a time.
for _, mode in withGates do
    check(Modes.gateAt(mode.gate, -18.5) == mode.id, `{mode.id}: walking in`)
    check(Modes.gateAt(mode.gate + OPEN - 0.5, -18) == mode.id, `{mode.id}: at its side`)
    check(Modes.gateAt(mode.gate, -12) == nil, `{mode.id}: from far`)
    check(Modes.gateAt(mode.gate + 6.5, -18.5) == nil, `{mode.id}: between two gates`)
end
check(Modes.gateAt(0, 10) == nil, "on the pad")
print(`Lobby checks passed ({count})`)
