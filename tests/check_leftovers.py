"""What a fight or a screen is done with is let go: the real functions of AudioController, CombatController and CombatEffects,
cut out and run with stand-ins."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]


def cut(source, start, end):
    assert source.count(start) == 1, start
    begin = source.index(start)
    return source[begin:source.index(end, begin)]


audio = (root / "src/client/Controllers/AudioController.luau").read_text()
combat = (root / "src/client/Controllers/CombatController.luau").read_text()
effects = (root / "src/client/Effects/CombatEffects.luau").read_text()

BUTTONS = """
local function signal(): any
    local s: any = { live = 0, heard = {} }
    function s:Connect(run)
        s.live += 1
        table.insert(s.heard, run)
        local connection: any = {}
        function connection:Disconnect() s.live -= 1 end
        return connection
    end
    return s
end
local function newButton(): any
    return { MouseEnter = signal(), SelectionGained = signal(), Activated = signal(), Destroying = signal() }
end
local connections: { any } = {}
local clicks = 0
local function dispatch(event: any) clicks += if event.action == "click" then 1 else 0 end
local function track(connection: any) table.insert(connections, connection) end
local function cleanupInstances() end
local closed = false
DECLARE
BIND
local controller: any = {
TEARDOWN
}
for _ = 1, 20 do
    local button = newButton()
    bindButton(button)
    bindButton(button)
    assert(#button.Activated.heard == 1, "one click makes one sound")
    button.Activated.heard[1]()
    for _, run in button.Destroying.heard do run() end
end
local kept = #connections
for _ in boundButtons :: any do kept += 1 end
assert(clicks == 20 and kept == 0, `{kept} things kept for buttons that are gone`)
local last = newButton()
bindButton(last)
controller.teardown()
assert(last.MouseEnter.live + last.SelectionGained.live + last.Activated.live == 0, "a button is still listened to after the end")
print("Buttons that are gone are forgotten passed")
"""
BUTTONS = BUTTONS.replace("DECLARE\n", cut(audio, "\tlocal boundButtons", "\n") + "\n")
BUTTONS = BUTTONS.replace("BIND\n", cut(audio, "\tlocal function bindButton(", "\n\tend\n") + "\n\tend\n")
BUTTONS = BUTTONS.replace("TEARDOWN\n", cut(audio, "\t\tteardown = function(", "\n\t\tend,\n") + "\n\t\tend,\n")

DODGE = """
local timers: { () -> () } = {}
local task: any = { delay = function(_: number, run: () -> ()) table.insert(timers, run) end }
local tweens = 0
local function tween(part: any)
    assert(not part.gone, "a dodge moves the shadow of a body that is gone")
    tweens += 1
end
local GHOST_SETS = 3
local ghosts: any = nil
local function prepare(character: any)
    if ghosts and ghosts.character == character then return end
    for _, set in if ghosts then ghosts.sets else {} do
        for _, ghost in set do ghost.part.gone = true end
    end
    local sets = {}
    for index = 1, GHOST_SETS do sets[index] = { { source = {}, part = {} } } end
    ghosts = { character = character, sets = sets }
end
REAL
dodge("old" :: any, 0.3)
timers[1]()
prepare("new")
timers[2]() timers[3]()
assert(tweens == 1, "the shadows of the old body are over")
dodge("new" :: any, 0.3)
for index = 4, 6 do timers[index]() end
assert(tweens == 4, "a dodge has three shadows")
print("Shadows end with their body passed")
"""
DODGE = DODGE.replace("REAL\n", cut(effects, "local function dodge(", "\nend\n") + "\nend\n")

for case in (BUTTONS, DODGE):
    with tempfile.TemporaryDirectory() as temp:
        path = Path(temp) / "case.luau"
        path.write_text(case)
        result = subprocess.run(["luau", str(path)], capture_output=True, text=True)
        print((result.stdout + result.stderr).strip())
        if result.returncode:
            raise SystemExit(result.returncode)

# A finished skill still holds the body it was cast with, so its stop goes with it.
ending = cut(combat, "    local function endSkills()", "\n    end\n")
assert "SkillEffects.stopAll()" in ending and "table.clear(stopSkill)" in ending
assert combat.count("SkillEffects.stopAll()") == 1, "use endSkills"
print("Finished skills are let go passed")
