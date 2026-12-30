--!strict
local State = require("../src/client/UI/CollectionState")
local Layout = require("../src/client/UI/GearLayout")
local Gear = require("../src/shared/Gear")
local view: State.View = {owned={}, worn=nil, sword=nil, pending=nil}
local function expect(tab: State.Tab, id: string, wanted: string, canEquip: boolean)
    local status, enabled = State.status(tab, id, view)
    assert(status == wanted and enabled == canEquip, id .. " " .. status)
end
local armor, sword = Gear.chests[1].armorId, Gear.swords[1].id
expect("Armor", armor, "Locked", false)
expect("Swords", sword, "Locked", false)
view.owned[armor], view.owned[sword] = true, true
expect("Armor", armor, "Owned", true)
view.pending = armor
expect("Armor", armor, "Equipping", false)
expect("Swords", sword, "Owned", false)
view.pending = nil
expect("Armor", armor, "Owned", true)
view.worn = armor
expect("Armor", armor, "Equipped", false)
expect("Swords", sword, "Owned", true)
view.sword = sword
expect("Swords", sword, "Equipped", false)
expect("Armor", armor, "Equipped", false)
view.owned[sword] = nil
expect("Swords", sword, "Locked", false)

local items: { [string]: State.Item } = {}
for _, id in {"z","a","c"} do items[id] = {id=id,name=id} end
local ordered = State.armorOrder(items, {"c","missing","c"})
assert(#ordered == 3 and ordered[1].id == "c" and ordered[2].id == "a" and ordered[3].id == "z")
local cases = 0
for width = 320, 1920, 8 do
    for _, height in {320, 360, 390, 480, 568, 720, 844, 1080} do
        local layout = Layout.measure(width, height, #Gear.chests)
        local start = layout.tabs[1]
        local limit = if layout.gold.y > start.y then layout.close.x else layout.gold.x
        local w = State.tabWidth(start.x, limit)
        assert(w >= 44 and start.h >= 44 and start.x + 4*w + 12 <= limit)
        assert(layout.panel.h - layout.header - 6 >= 68)
        assert(layout.panel.w - 2 * layout.cards[1].x - 12 - 164 >= 100)
        cases += 1
    end
end
print("Collection states, ordering and header layout passed", cases, "viewports")
