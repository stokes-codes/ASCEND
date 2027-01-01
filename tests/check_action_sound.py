"""An attack sounds when it goes out, whatever started it: the real `send` and `press` of CombatController with the real `act`
of AudioController. A tap on a button and the dodge key reach the game as processed input, so a key listener misses them."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]


def cut(source, start, end):
    assert source.count(start) == 1, start
    begin = source.index(start)
    return source[begin:source.index(end, begin)]


combat = (root / "src/client/Controllers/CombatController.luau").read_text()
audio = (root / "src/client/Controllers/AudioController.luau").read_text()
boot = (root / "src/client/Bootstrap.client.luau").read_text()
assert "InputBegan" not in audio, "the sounds listen to keys again: taps and the dodge key would be silent"
assert "combat.setOnAction(audio.act)" in boot, "nobody tells the sounds about an action"
assert 'actionId = if string.sub(id, 1, 5) == "Skill"' not in audio, "skills still collapse to Skill1"

case = """
local function vec(x: number): any
    return setmetatable({ x = x, Magnitude = math.abs(x), Unit = x }, { __unm = function() return vec(-x) end })
end
local Vector3: any = { zAxis = vec(1) }
local heard: { string } = {}
local function dispatch(event: any) table.insert(heard, event.actionId) end
ACT
local onAction: (string) -> () = act
local refused, onRefused = 0, nil :: any
onRefused = function() refused += 1 end
local fired = 0
local remote: any = { FireServer = function() fired += 1 end }
local body: any = { humanoid = { MoveDirection = vec(1) }, root = { CFrame = { LookVector = vec(1) } } }
local answer: string, reason: string? = "Send", nil
local ActionGate: any = { press = function() return answer, reason end, sent = function() end }
local LockedSkillPose: any = { clipName = function() return nil end, locked = function() return false end }
local Timing: any = { Basic = { combo = { { reach = 1 } } }, Skill1 = { reach = 1 } }
local RemoteGate: any = { missing = function() return false end }
local gate: any, remoteGate: any = { comboStep = 1, skills = {} }, {}
local GUARD_RANGE, powerId, fighting, blockHeld = 1, "Flame", true, false
local lastAction, lastAttackAt = "", 0
local runSkills: number? = nil
local Players: any = { LocalPlayer = { GetAttribute = function(_, name) return if name == "WaveSkills" then runSkills else nil end } }
local function getBody(): any return body end
local function flat(v: any): any return v end
local function stopGuard() end
local function aimAt(): any return vec(1) end
local function aimAlongCamera(): any return vec(1) end
local function hasFreeMouse() return false end
local function perform() end
SEND

for _, id in { "Basic", "Dodge", "Parry", "Block", "Skill1" } do press(id) end
assert(table.concat(heard, ",") == "Basic,Dodge,Parry,Block,Skill1", "heard " .. table.concat(heard, ","))
-- No key reaches the arena while the powers of a Limitless run are on the screen.
table.clear(heard)
local before = fired
runSkills = 0
for _, id in { "Basic", "Dodge", "Skill1" } do press(id) end
assert(#heard == 0 and fired == before and refused == 0, "fought before the power was picked")
runSkills = 1
press("Basic")
assert(fired == before + 1)
runSkills, fired = nil, before
-- Skill identity now reaches AudioController instead of collapsing to Skill1.
table.clear(heard)
press("Skill2") press("Ultimate")
assert(table.concat(heard, ",") == "Skill2,Ultimate", "heard " .. table.concat(heard, ","))
-- What does not go out makes no sound: too early, no server, no body.
table.clear(heard)
answer, reason = "Refused", "Mana"
press("Skill1")
answer, remote = "Send", nil
press("Skill1")
body = nil
press("Skill1")
assert(#heard == 0 and refused == 2 and fired == 7, `{#heard} heard, {refused} refused, {fired} sent`)
print("Sounds follow the actions that go out passed")
"""
case = case.replace("ACT\n", cut(audio, "\tlocal function act(", "\n\tend\n") + "\n\tend\n")
case = case.replace("SEND\n", cut(combat, "    local function send(id: string)", "    local function release("))
with tempfile.TemporaryDirectory() as temp:
    path = Path(temp) / "case.luau"
    path.write_text(case)
    result = subprocess.run(["luau", str(path)], capture_output=True, text=True)
    print((result.stdout + result.stderr).strip())
    raise SystemExit(result.returncode)
