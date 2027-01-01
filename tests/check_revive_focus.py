"""Exercise the actual revive card redraw with changing offers and input."""
from pathlib import Path
import subprocess
import tempfile

ui = (Path(__file__).resolve().parents[1] / "src/client/UI/TeamPanel.luau").read_text()
handlers = ui[ui.index("        showCard = function("):ui.index("\n    }\nend", ui.index("        showCard = function("))]
case = """
local GuiService = {}
local input = "Gamepad1"
local UserInputService = { GetLastInputType = function() return {Name = input} end }
local Panel = { copy = {}, upText = function() return "Get up" end }
local function place() end
local card, line = {Visible = false}, {}
local function button() return { IsDescendantOf = function(_, parent) return parent == card end } end
local leave, up = button(), button()
local panel = {
HANDLERS
}
panel.showCard({}, "", false)
assert(GuiService.SelectedObject == up)
panel.showCard(nil, "", false)
assert(GuiService.SelectedObject == leave, "focus stayed on hidden Get Up")
panel.hideCard()
panel.showCard({}, "", true)
assert(GuiService.SelectedObject == leave and not up.Selectable, "busy Get Up selected")
panel.showCard({}, "", false)
assert(GuiService.SelectedObject == leave and up.Selectable)
panel.hideCard()
input = "Touch"
panel.showCard({}, "", false)
assert(GuiService.SelectedObject == nil)
input = "Gamepad1"
panel.showCard({}, "", false)
assert(GuiService.SelectedObject == up, "controller pickup missed open card")
panel.hideCard()
assert(GuiService.SelectedObject == nil)
"""
with tempfile.TemporaryDirectory() as tmp:
    script = Path(tmp) / "focus.luau"
    script.write_text(case.replace("HANDLERS", handlers))
    subprocess.run(["luau", str(script)], check=True, timeout=30)
