"""Exercise TutorialController's actual input handler while the Floor 1 camera owns the screen."""
from pathlib import Path
import subprocess
import tempfile

source = (Path(__file__).resolve().parents[1] / "src/client/Controllers/TutorialController.luau").read_text()
begin = source[source.index("    local function begin("):source.index("    local function onState(")]
hidden = source[source.index("    local function step()"):source.index("        local now = os.clock()", source.index("    local function step()"))]
run = source[source.index("    local function onRun("):source.index("    local function onTell(")]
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
local running, over, card, skipKey, link, endsAt, learned
local plan = { isShort = false, learned = {} }
local knowsAll = false
local LessonPlan = {
    follow = function(before, isShort) return if before.isShort == isShort then before else { isShort = isShort, learned = {} } end,
    isOver = function() return knowsAll end, noteAlive = function() end, noteHits = function() end,
}
local profile = { level = 1, xp = 0 }
local FirstRun = {
    isNew = function(who) return who.xp == 0 end, isLearning = function(who, floor) return floor == 1 and who.xp == 0 end,
}
local alive, feed, Team, HitFeed = {}, {}, {}, { run = function() return {} end }
local function stop() running = false end
local function buildCard() return { gui = { Enabled = false } } end
local UserInputService = { InputBegan = { Connect = function(_, fn) return fn end } }
local RunService = { RenderStepped = UserInputService.InputBegan }
HIDDEN_PATH
    shown.gui.Enabled = true
end
BEGIN_PATH
RUN_PATH
begin(false)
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
local function news(floor, phase)
    onRun({ floor = floor, phase = phase, enemies = {} })
    return running
end
assert(not news(0, "Combat"), "skipped tips came back")
over = false
assert(news(0, "Combat") and plan.isShort, "no tips in the first run of Limitless")
assert(not news(0, "Victory"), "tips stay after the wave")
assert(news(1, "Combat") and not plan.isShort, "the first floor has the whole lesson")
news(1, "Victory")
assert(not news(2, "Combat"), "tips on a later floor")
knowsAll = true
assert(not news(0, "Combat"), "taught twice")
knowsAll, profile = false, { level = 1, xp = 5 }
assert(not news(0, "Combat"), "tips for somebody who knows the game")
print("Tutorial input passed")
"""
with tempfile.TemporaryDirectory() as temp:
    script = Path(temp) / "tutorial_input.luau"
    script.write_text(case.replace("KEY_BINDING", key).replace("HIDDEN_PATH", hidden).replace("BEGIN_PATH", begin).replace("RUN_PATH", run))
    subprocess.run(["luau", str(script)], check=True, timeout=30)
