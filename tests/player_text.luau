--!strict
-- Cross-check player-facing promises against the data used by the services.
local Gear = require("../src/shared/Gear") :: any
local Skills = require("../src/shared/Skills") :: any
local Trials = require("../src/shared/Trials") :: any
local Store = require("../src/shared/Store") :: any
local Modes = require("../src/shared/Modes") :: any
local Tower = require("../src/server/Tower/TowerService") :: any
local Limitless = require("../src/server/Limitless/LimitlessService") :: any
local Theme = require("../src/client/UI/Slice0UITheme") :: any
local Settings = require("../src/client/UI/Settings") :: any
local Cards = require("../src/client/UI/GearState") :: any
local Panel = require("../src/client/UI/StorePanel") :: any

for _, mode in Modes.list do
    local sizes = if mode.world == "Tower" then Tower.SIZES else Limitless.SIZES
    local size = sizes[mode.id]
    if size > 1 then
        assert(string.find(mode.line, `{size} players`, 1, true), mode.id)
        -- Joshua, 2026-12-30: two, three and four times the enemies. A boss is one for all.
        local much = if mode.world == "Tower" then `{size}x the foes` else `{size} waves at once`
        assert(string.find(mode.line, much, 1, true) and string.find(mode.line, "shared bosses", 1, true), mode.line)
    end
end

local view = { owned = {}, gold = 0 }
for _, chest in Gear.chests do
    view.gold = chest.price
    local card = Cards.card(chest, view)
    assert(card.button == `Open for {chest.price} Gold` and card.id == chest.id)
    local armor = Gear.armor[chest.armorId]
    local boost = Gear.boost(1, chest.armorId, nil, 1)
    local lines = Cards.effects(armor)
    if boost.taken < 1 then
        assert(table.find(lines, `{math.round((1 - boost.taken) * 100)}% less damage taken`), armor.name)
    end
    if boost.dealt > 1 then
        assert(table.find(lines, `{math.round((boost.dealt - 1) * 100)}% more damage dealt`), armor.name)
    end
end
for _, sword in Gear.swords do
    view.gold = sword.price
    local card = Cards.swordCard(sword, view)
    assert(card.button == `Buy for {sword.price} Gold` and card.id == sword.id)
    assert(Gear.keenness(sword.id, sword.sharpTo) == 1)
    if sword.sharpTo < 100 then
        assert(Cards.sharpLine(sword.sharpTo) == `Sharp up to Floor {sword.sharpTo}`)
        assert(Gear.keenness(sword.id, sword.sharpTo + 1) < 1)
    end
end
for _, item in Store.earned do
    assert(Panel.buttonText({ floor = item.floor }) == `Clear Floor {item.floor}`, item.name)
    for _, id in item.gives do assert(Store.looks[id], id) end
end
for power, trial in Trials do
    local verb = if trial.deed == "Evaded" then "Dodge through" else "Parry"
    local state = { level = Skills.changeLevel }
    local locked = Cards.powerCard(power, state, Skills.changeLevel, trial, trial.count - 1)
    assert(locked.task == `{verb} {trial.count} attacks` and not locked.action)
    assert(Cards.powerCard(power, state, Skills.changeLevel, trial, trial.count).action == "Power")
end
local storm = Skills.get("Lightning", "Ultimate")
assert(string.find(storm.line, `for {storm.storm.seconds} seconds`, 1, true) ~= nil)
local ice = Skills.get("Frost", "Skill3")
assert(ice.ward.share == 0.5 and string.find(ice.line, `Halves one hit within {ice.ward.seconds}s`, 1, true) ~= nil)
assert(#Skills.get("Lightning", "Skill3").falloff == 2)

local buttons: { [string]: string } = { Skill1 = "Y", Skill2 = "R1", Skill3 = "L2", Ultimate = "D-UP" }
for _, power in Skills.powers do
    for action, button in buttons do
        local skill = Skills.get(power, action)
        local name = `<b>{skill.name}</b>`
        assert(Theme.skillLine(action, skill.name, "Gamepad1") == `{name}  [{button}]`)
        assert(Theme.skillLine(action, skill.name, "Touch") == name)
        assert(Theme.skillLine(action, skill.name, "Keyboard") == `{name}  [{Settings.label(Settings.keyOf(action))}]`)
    end
end
assert(Settings.bind("Skill1", "H").ok)
Theme.keybinds.Skill1 = Settings.label(Settings.keyOf("Skill1"))
assert(Theme.skillLine("Skill1", "Volt Dash", "Keyboard") == "<b>Volt Dash</b>  [H]")
assert(Theme.skillLine("Skill1", "Volt Dash", "Gamepad1") == "<b>Volt Dash</b>  [Y]")
print("Player text checks passed")
