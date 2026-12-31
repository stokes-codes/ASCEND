"""Exercise TutorialController's actual input handler while the Floor 1 camera owns the screen."""
from pathlib import Path
import subprocess
import tempfile

source = (Path(__file__).resolve().parents[1] / "src/client/Controllers/TutorialController.luau").read_text()
begin = source[source.index("    local function begin()"):source.index("    local function onState(")]
hidden = source[source.index("    local function step()"):source.index("        local now = os.clock()", source.index("    local function step()"))]
key = next(line for line in source.splitlines() if line.startswith("local SKIP_KEY = "))
case = """
local Enum = { KeyCode = { DPadDown = 1 }, CameraType = { Scriptable = 2 } }
KEY_BINDING
local Players = { LocalPlayer = { Character = {
    FindFirstChild = function() return { IsA = function() return true end } end,
    FindFirstChildOfClass = function() return {} end,
} } }
local Workspace = { CurrentCamera = { CameraType = 2 } }
local trail = { hide = function() end }
local function setSlow() end
local running, over, card, skipKey, link
local function stop() running = false end
local function buildCard() return { gui = { Enabled = false } } end
local UserInputService = { InputBegan = { Connect = function(_, fn) return fn end } }
local RunService = { RenderStepped = UserInputService.InputBegan }
HIDDEN_PATH
    shown.gui.Enabled = true
end
BEGIN_PATH
begin()
local down = { KeyCode = Enum.KeyCode.DPadDown }
link()
assert(not card.gui.Enabled)
skipKey(down, false)
assert(not over and running, "D-pad Down skipped hidden lessons during Cinder Landing")
Workspace.CurrentCamera.CameraType = 0
link()
skipKey(down, true)
assert(not over and running, "processed input skipped lessons")
skipKey(down, false)
assert(over and not running, "visible tutorial cannot be skipped")
print("Tutorial input passed")
"""
with tempfile.TemporaryDirectory() as temp:
    script = Path(temp) / "tutorial_input.luau"
    script.write_text(case.replace("KEY_BINDING", key).replace("HIDDEN_PATH", hidden).replace("BEGIN_PATH", begin))
    subprocess.run(["luau", str(script)], check=True, timeout=30)
