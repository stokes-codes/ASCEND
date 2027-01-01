"""Exercise the real locker rows against lightweight Luau UI stand-ins."""
from pathlib import Path
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
ui = root / "src/client/UI"
with tempfile.TemporaryDirectory() as tmp:
    stage = Path(tmp)
    for source in [ui / "CollectionState.luau", ui / "GearState.luau", root / "src/shared/Gear.luau"]:
        shutil.copy(source, stage)
    view = (ui / "CollectionView.luau").read_text()
    code = """
local Gear = require("./Gear")
local State = require("./CollectionState")
local Theme = {color=function(c) return c end, styleLabel=function() end, applyCorner=function() end}
local Enum = {ScrollingDirection={Y=1},TextXAlignment={Left=1}}
local UDim2 = {fromOffset=function(x,y) return {Y={Offset=y}} end, new=function() return {} end, fromScale=function() return {} end}
local Vector2 = {zero={Y=0},new=function(x,y) return {Y=y} end}
local function signal()
    return {Connect=function(self,fn) self.fire=fn end}
end
local Instance = {new=function(class)
    assert(class ~= "ViewportFrame" and class ~= "WorldModel")
    return {Activated=signal(),SelectionGained=signal(),AbsoluteWindowSize={Y=95}}
end}
local Icons = (function()
""" + (ui / "CollectionIcons.luau").read_text() + """
end)()
""" + view[view.index("export type Focus"):view.index("return table.freeze({ new")] + """
local panel = {Visible=true}
local calls = {}
local snapshot = {owned={},pending=nil}
local locker = new(panel, function(id)
    table.insert(calls,id)
    snapshot.pending=id
end)
local tab = {}
locker.render(snapshot)
locker.show("Armor",tab)
local armor=locker.cards()
assert(#armor==#Gear.chests+1 and armor[1].button.NextSelectionUp==tab)
assert(armor[1].button.NextSelectionDown==armor[2].button)
armor[1].button.Activated.fire()
assert(#calls==0)
local id=Gear.chests[1].armorId
snapshot.owned[id]=true
locker.render(snapshot)
armor[1].button.Activated.fire()
armor[1].button.Activated.fire()
assert(#calls==1 and calls[1]==id)
snapshot.pending=nil
snapshot.worn=id
locker.render(snapshot)
armor[1].button.Activated.fire()
locker.show("Swords",tab)
local swords=locker.cards()
-- The one everybody has, then all from the shop, then the one for Robux. The shop shows three at a time, the locker scrolls through every sword.
assert(#swords==#Gear.swords+2 and not armor[1].button.Visible)
for i, item in swords do
    local button = item.button
    assert(button.Name==(if i==1 then Gear.starter elseif i==#swords then Gear.premiumSword else Gear.swords[i-1]).id)
    button.SelectionGained.fire()
    local top = locker.list.CanvasPosition.Y
    local y = button.Position.Y.Offset
    assert(top<=y and y+HEIGHT<=top+locker.list.AbsoluteWindowSize.Y)
    assert(y+HEIGHT<=locker.list.CanvasSize.Y.Offset)
end
snapshot.worn=nil
armor[1].button.Activated.fire()
assert(#calls==1)
swords[3].button.SelectionGained.fire()
assert(locker.list.CanvasPosition.Y>0)
local sword=Gear.swords[2].id
snapshot.owned[sword]=true
locker.render(snapshot)
swords[3].button.Activated.fire()
assert(calls[2]==sword)
snapshot.pending=nil
locker.show(nil,tab)
swords[3].button.Activated.fire()
assert(#calls==2 and #locker.cards()==0 and locker.list.CanvasPosition.Y==0)
print("Collection row, focus, scroll, hidden action and double press checks passed")
"""
    # Exercise the real tab callbacks and render prelude without building shop models.
    panel = (ui / "GearPanel.luau").read_text()
    tabs = panel[panel.index("    local browsing ="):panel.index("    function resize()")]
    render = panel[panel.index("    local function render(shown:"):].split("        for _, card in cards do")[0]
    code += """
local GearState = require("./GearState")
local UIState = {isMaxLevel=function() return true end}
local collection = locker
local page, tabs, cards = "Armor", {}, {}
local message, level, gold, close = {}, {}, {}, {}
local function text() return {} end
local function ink(c) return c end
Enum.Font = {BuilderSansBold=1, BuilderSansMedium=2}
Enum.TextXAlignment = {Center=1}
Theme.applyCorner = function() end
local Skills = {powers={1,2,3}}
local panel = {Visible=true}
Theme.resizeLabel = function() end
Theme.applyStroke = function() end
Instance.new = function()
    return {Visible=true, Activated=signal(), FindFirstChildOfClass=function() end, FindFirstChild=function() end}
end
""" + tabs + """
function resize() end
""" + render + """
end
local v = {gold=0,level=1,maxMana=10,skills=true,owned={}}
render(v)
tabs[3].Activated.fire()
assert(page=="Powers")
v.nextFloor=12
render(v)
assert(page=="Armor" and not tabs[3].Visible)
local warning = GearState.dullLine(12, Gear.keenness(nil,12))
assert(warning and message.Text==warning)
tabs[4].Activated.fire()
tabs[2].Activated.fire()
tabs[3].Activated.fire()
assert(browsing and page=="Swords" and message.Text==warning)
v.message="Request declined"
render(v)
assert(message.Text==v.message)
v.message=nil
v.sword=Gear.swords[3].id
render(v)
assert(message.Text=="Select an owned item to equip")
tabs[4].Activated.fire()
assert(not browsing and not tabs[3].Visible and page=="Swords")
v.nextFloor=nil
render(v)
assert(tabs[3].Visible)
tabs[3].Activated.fire()
assert(page=="Powers" and not onward.Visible)
tabs[1].Activated.fire()
assert(onward.Visible and onward.Active and not back.Active and firsts.Armor==1)
back.Activated.fire()
assert(firsts.Armor==1)
onward.Activated.fire()
assert(firsts.Armor==4 and back.Active)
for _ = 1, 9 do onward.Activated.fire() end
assert(firsts.Armor==#Gear.chests-2 and not onward.Active)
render(v)
assert(firsts.Armor==#Gear.chests-2)
v.owned={sentinel_plate=true}
render(v)
assert(firsts.Armor==3)
print("Locker, gate restrictions, sword warning and Sanctuary return passed")
"""
    (stage / "check.luau").write_text(code)
    subprocess.run(["luau", "check.luau"], cwd=stage, check=True)
