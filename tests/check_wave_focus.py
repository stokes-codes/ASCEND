"""Run the actual Limitless break and summary callbacks with controller changes."""
from pathlib import Path
import subprocess
import tempfile

ui = (Path(__file__).resolve().parents[1] / "src/client/UI/WavePanel.luau").read_text()
start = ui.index('hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)')
body = ui[ui.index("\n", start):ui.index("\nend", start)]
case = """
local input, closes = "Touch", 0
local GuiService, card = {}, { Visible = false }
local function button() return { Visible = false, IsDescendantOf = function() return false end } end
local shop, goOn, again, close = button(), button(), button(), button()
local Panel = {copy = {}, summaryRows = function() return {} end}
local Enum = {KeyCode = {ButtonB = "B"}}
local function signal() return {Connect = function(self, fn) self.fire = fn end} end
local UserInputService = { LastInputTypeChanged = signal(), InputBegan = signal(),
    GetLastInputType = function() return {Name = input} end }
local function switch(kind)
    input = kind
    local fn = UserInputService.LastInputTypeChanged.fire
    if fn then fn({Name = kind}) end
end
local function place() end
local actions = {close = function() closes += 1 end}
local function make()
BODY
end
local panel = make()
panel.showBreak(false)
switch("Gamepad1")
assert(GuiService.SelectedObject == shop, "controller missed visible wave break")
GuiService.SelectedObject = goOn
panel.showBreak(true)
assert(GuiService.SelectedObject == goOn)
switch("Touch")
assert(not GuiService.SelectedObject)
panel.hideBreak()
panel.showSummary({})
switch("Gamepad1")
assert(GuiService.SelectedObject == again)
UserInputService.InputBegan.fire({KeyCode = "B"}, false)
assert(closes == 1)
card.Visible = false
UserInputService.InputBegan.fire({KeyCode = "B"}, false)
assert(closes == 1)
"""
with tempfile.TemporaryDirectory() as tmp:
    script = Path(tmp) / "wave.luau"
    script.write_text(case.replace("BODY", body))
    subprocess.run(["luau", str(script)], check=True, timeout=30)
