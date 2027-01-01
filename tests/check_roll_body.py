"""The altar roll only moves a body that stands in the hall. A new body can take over in the middle of the opening.

The real `enterRoll` of CutsceneController runs here against stand-ins for Roblox."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
source = (root / "src/client/Controllers/CutsceneController.luau").read_text()
start = "    local function enterRoll("
assert source.count(start) == 1
begin = source.index(start)
roll = source[begin:source.index("    local function enterOpening(", begin)].replace("middle: CFrame", "middle: any")
reach = next(line for line in source.splitlines() if line.startswith("local ARRIVE_DISTANCE = "))

case = """
REACH
local ROLLED = "Flame"
local GuiService = { ReducedMotionEnabled = false }
local CutsceneShots = { Roll = { pad = { x = 0, z = 6 }, altar = { x = 0, z = -4 }, shots = {}, lines = {} } }
local PowerRoll = { new = function() return { close = function() end } end }
local UserInputService = { InputBegan = { Connect = function() return { Disconnect = function() end } end } }
local Players = { LocalPlayer = { FindFirstChildOfClass = function() return {} end } }
local CFrame = { new = function(x, y, z) return vector.create(x, y, z) end }
-- The hall lies where the tower has it, without a turn.
local HALL, LOBBY = vector.create(0, 100, 0), vector.create(-160, 100, 0)
local middle: any = setmetatable({
    Position = HALL, PointToObjectSpace = function(_: any, at) return { Y = at.y - HALL.y } end,
}, { __mul = function(_, at) return HALL + at end })

local function run(at: vector?, fighting: boolean): (any, number, number, number)
    local body: any = nil
    if at then
        -- A Vector3 of Roblox knows its length.
        body = { Position = setmetatable({ y = at.y }, { __sub = function() return { Magnitude = vector.magnitude(at - HALL) } end }) }
    end
    local ended, shown, played = 0, 0, 0
    local power: string?, powerDue, overlay = nil, 0, nil :: any
    local POWER_WAIT, INPUT_GRACE, ROLL_WAIT, ROLL_KEYS = 3, 0.5, 10, {}
    local RollMotion = { READY = 1, LAND = 2 }
    local function getBody(): (any, any) return body, body end
    local function showHud() shown += 1 end
    local function choosePower() end
    local function rollPrompt() return "" end
    local function play() played += 1 return true end
ROLL
    enterRoll(middle, function() ended += 1 end)
    return if body then body.CFrame else nil, ended, shown, played
end

local moved, ended, shown, played = run(HALL + vector.create(3, 3, 9), false)
assert(moved == HALL + vector.create(0, 3, 6) and played == 1 and ended == 0, "no roll for a body in the hall")
moved, ended, shown, played = run(LOBBY + vector.create(0, 3, 0), false)
assert(moved == nil, "the roll pulled a body out of the lobby")
assert(played == 0 and ended == 1 and shown == 1, "the Keeper or the HUD did not get their turn")
moved, ended, shown, played = run(nil, false)
assert(played == 0 and ended == 1 and shown == 1, "no body")
moved, ended, shown, played = run(HALL, true)
assert(moved == nil and played == 0 and ended == 1 and shown == 1, "a roll in a fight")
print("Roll body passed")
"""
with tempfile.TemporaryDirectory() as temp:
    script = Path(temp) / "roll.luau"
    script.write_text(case.replace("REACH", reach, 1).replace("\nROLL\n", "\n" + roll, 1))
    subprocess.run(["luau", str(script)], check=True, timeout=30)
