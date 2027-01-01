"""The ending choices are unavailable during the opening delay and while waiting for the server."""
from pathlib import Path
import subprocess
import tempfile

source = (Path(__file__).resolve().parents[1] / "src/client/UI/EndingPrompt.luau").read_text()
arm = source[source.index("        local function arm("):source.index("        local function choice(")]
case = """
local input = "Gamepad1"
local UserInputService = { GetLastInputType = function() return {Name = input} end }
local buttons = {{Selectable=true}, {Selectable=true}}
local GuiService = { SelectedObject = buttons[2] }
local ready = true
ARM
arm(false)
assert(not buttons[1].Selectable and not GuiService.SelectedObject, "inactive ending still selected")
arm(true)
assert(buttons[1].Selectable and GuiService.SelectedObject == buttons[1])
GuiService.SelectedObject = buttons[2]
arm(true)
assert(GuiService.SelectedObject == buttons[2])
input = "Touch"
arm(true)
assert(not GuiService.SelectedObject and buttons[1].Active)
"""
with tempfile.TemporaryDirectory() as tmp:
    script = Path(tmp) / "ending.luau"
    script.write_text(case.replace("ARM", arm))
    subprocess.run(["luau", str(script)], check=True, timeout=30)
