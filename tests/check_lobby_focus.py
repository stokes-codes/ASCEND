"""Drive lobby panel callbacks with fake input events, including inactive shop cards."""
from pathlib import Path
import subprocess
import tempfile

folder = Path(__file__).resolve().parents[1] / "src/client/UI"
common = """
local input = "Gamepad1"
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
    "ModeScreen": """
input = "Touch"
panel.open()
switch("Gamepad1")
assert(GuiService.SelectedObject == action, "mode pickup missed")
""",
}
with tempfile.TemporaryDirectory() as tmp:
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
