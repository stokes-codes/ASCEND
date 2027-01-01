"""Drive lobby panel callbacks with fake input events, including inactive shop cards."""
from pathlib import Path
import subprocess
import tempfile

folder = Path(__file__).resolve().parents[1] / "src/client/UI"
common = """
local input = "Gamepad1"
local Enum = {KeyCode = {ButtonB = "B", One = "One", Two = "Two", Three = "Three", Return = "Return"}}
local GuiService, gui = {}, { Enabled = false }
local function button()
    return {Active = true, Visible = true, IsDescendantOf = function(_, parent) return parent == gui end}
end
local function signal() return { Connect = function(self, f) self.fire = f end } end
local UserInputService = {InputBegan = signal(), LastInputTypeChanged = signal(),
    GetLastInputType = function() return {Name = input} end}
local function switch(kind)
    input = kind
    local f = UserInputService.LastInputTypeChanged.fire
    if f then f({Name = input}) end
end
local list, shown, cards = {}, {}, {}
local close, action, cancel, store, toCrates = button(), button(), button(), button(), button()
for index = 1, 2 do cards[index] = {frame = button()} end
local options, choose, chosen, chosenAt, timer, Screen = {{id = "a"}, {id = "b"}}, nil, 1, nil, {}, {timerText = function(left) return left end}
local function pick(index)
    chosen = index
    if string.find(input, "Gamepad") then GuiService.SelectedObject = action end
end
local function usesGamepad() return string.find(input, "Gamepad") ~= nil end
local function confirm() choose(options[chosen].id) end
local Panel = {buttonText = function() return "" end}
local Vector2 = {}
local items = {{id = "a"}, {id = "b"}}
for _, item in items do cards[item.id] = {button = button(), frame = {}} end
local modes, waitingNow = {}, nil
local function drawNear() end
local function place() end
local function draw() end
local function make()
BODY
end
local panel = make()
"""
cases = {
    "StorePanel": """
panel.render({a={floor=4}, b={isOwned=true}})
panel.open()
assert(GuiService.SelectedObject == cards.b.button, "selected locked item")
panel.render({a={floor=4}, b={isBusy=true}})
assert(GuiService.SelectedObject == close, "busy selection persisted")
panel.render({a={isOwned=true}})
GuiService.SelectedObject = cards.a.button
panel.render({b={isOwned=true}})
assert(GuiService.SelectedObject == cards.b.button, "hidden card kept focus")
""",
    "PowerChoice": """
local sentAt = {}
function choose(id) table.insert(sentAt, id) end
input = "Touch"
panel.show(nil)
assert(not GuiService.SelectedObject, "a thumb got the controller's mark")
switch("Gamepad1")
assert(GuiService.SelectedObject == cards[1].frame, "the powers missed the controller")
UserInputService.InputBegan.fire({KeyCode = "Two"}, false)
assert(chosen == 2 and GuiService.SelectedObject == action)
-- The countdown goes on and leaves the mark where it is.
panel.show(12)
assert(GuiService.SelectedObject == action and timer.Text == 12)
UserInputService.InputBegan.fire({KeyCode = "Return"}, true)
assert(#sentAt == 0, "a chat line picked a power")
UserInputService.InputBegan.fire({KeyCode = "Return"}, false)
assert(sentAt[1] == "b")
panel.close = panel.hide
""",
    "ModeScreen": """
input = "Touch"
panel.open()
switch("Gamepad1")
assert(GuiService.SelectedObject == action, "mode pickup missed")
""",
}
# The crates have their own opening scene, in which nothing may be selected: any press ends it.
crates = (folder / "CratePanel.luau").read_text()
crate_focus = crates[crates.index("    local function usesPad()"):crates.index("    local function refresh()")]
crate_listener = crates[crates.index("    -- Somebody picked up a controller, or put it down."):crates.index("    choose(1)\n")]
crate_case = common[:common.index("local list, shown")] + """
gui.Enabled = true
local tabs, chosen, wear = { button(), button() }, 2, button()
local current: any, finished = nil, true
""" + crate_focus + crate_listener + """
switch("Gamepad1")
assert(GuiService.SelectedObject == tabs[2], "crates missed the controller")
local open = button()
GuiService.SelectedObject = open
switch("Gamepad1")
assert(GuiService.SelectedObject == open, "crates moved a selection that was fine")
switch("Touch")
assert(not GuiService.SelectedObject)
current, finished = {}, false
switch("Gamepad1")
assert(not GuiService.SelectedObject, "selected during the opening scene")
finished = true
switch("Gamepad1")
assert(GuiService.SelectedObject == wear)
GuiService.SelectedObject, gui.Enabled = nil, false
switch("Gamepad1")
assert(not GuiService.SelectedObject, "closed crates took the controller")
"""
with tempfile.TemporaryDirectory() as tmp:
    script = Path(tmp) / "crates.luau"
    script.write_text(crate_case)
    subprocess.run(["luau", str(script)], check=True, timeout=30)
    for name, case in cases.items():
        source = (folder / (name + ".luau")).read_text()
        marker = 'gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)'
        body = source[source.index(marker) + len(marker):source.rindex("\nend")]
        script = Path(tmp) / (name + ".luau")
        script.write_text(common.replace("BODY", body) + case + """
switch("Touch")
assert(not GuiService.SelectedObject)
switch("Gamepad1")
assert(GuiService.SelectedObject)
panel.close()
assert(not GuiService.SelectedObject)
switch("Gamepad1")
assert(not GuiService.SelectedObject)
""")
        subprocess.run(["luau", str(script)], check=True, timeout=30)
