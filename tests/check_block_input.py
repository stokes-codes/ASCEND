"""Drive the HUD's real Block handlers with independent fingers and a floor transition."""
from pathlib import Path
import subprocess
import tempfile

ui = (Path(__file__).resolve().parents[1] / "src/client/Controllers/Slice0UI.luau").read_text()


def section(start, end):
    i = ui.index(start)
    return ui[i:ui.index(end, i)]


case = """
local function signal()
    return { Connect = function(self, callback) self.fire = callback end }
end
local Enum = { UserInputType = { Touch = 1, MouseButton1 = 2 }, KeyCode = { ButtonL1 = 3 } }
local Settings = { keyOf = function() return "Q" end }
local UserInputService = { InputEnded = signal(), WindowFocusReleased = signal() }
local button = { InputBegan = signal(), InputEnded = signal() }
local actionButtons = { Block = button }
local latestRun = { phase = "Combat" }
local function isPractising() return false end
local isBlockHeld, blockTouchInput = false, nil
local presses, releases = 0, 0
local function sendAction(id, released)
    assert(id == "Block")
    if released then releases += 1 else presses += 1 end
end
""" + section("    local function isActiveCombat()", "    local function sendAction(") + section(
    "    local function beginBlock()", "    local function scaleOf("
) + section("        for actionId, button in pairs(actionButtons) do\n            if actionId == \"Block\"", "        onPressRefused(function") + section(
    "        UserInputService.InputEnded:Connect(", "        refreshKeybinds()"
) + """
local function transition(run)
""" + section("        latestRun = run\n", "        floorLabel.Text = Theme.floorChipText") + """
end
local a = { UserInputType = 1, KeyCode = { Name = "Unknown" } }
local b = table.clone(a)
button.InputBegan.fire(a)
button.InputBegan.fire(b)
button.InputEnded.fire(b)
UserInputService.InputEnded.fire(b)
assert(presses == 1 and releases == 0, "second finger released the first finger's block")
UserInputService.InputEnded.fire(a)
assert(releases == 1)
button.InputBegan.fire(a)
transition({ phase = "Cleared" })
transition({ phase = "Combat" })
button.InputBegan.fire(b)
assert(presses == 3, "old hold prevented a fresh block on the next floor")
UserInputService.InputEnded.fire(a)
assert(isBlockHeld)
UserInputService.WindowFocusReleased.fire()
assert(not isBlockHeld and not blockTouchInput)
print("Block input passed")
"""
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "block.luau"
    path.write_text(case)
    subprocess.run(["luau", str(path)], check=True, timeout=30)
