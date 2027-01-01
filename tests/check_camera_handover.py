"""One screen effect takes the camera from another: the first has to give it back before the next remembers it.

Studio, on the code before this: a gate that crossed while a chest opened left the view at 55 degrees for good.
The real `begin` of GateController and `makeWay` of GearController run here against stand-ins for Roblox."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
client = root / "src/client"


def cut(source, start, end):
    assert source.count(start) == 1, start
    begin = source.index(start)
    return source[begin:source.index(end, begin)]


gate = (client / "Controllers/GateController.luau").read_text()
gear = (client / "Controllers/GearController.luau").read_text()
boot = (client / "Bootstrap.client.luau").read_text()
scenes = (client / "Controllers/CutsceneController.luau").read_text()
begin = cut(gate, "    local function begin(", "    -- The server marks the gate of this player's room")
way = cut(gear, "    local function makeWay()", "    local function onRun(")
wiring = cut(boot, "local gates = GateController.new(", "local tutorial")
assert "makeWay()" in cut(gear, "    local function onRun(", "local between")
assert "task.defer(enter)" in cut(scenes, "    local function once(", "    local function onRun(")

case = """
local camera: any = { CameraType = "Custom", FieldOfView = 70, CFrame = 0 }
local hud: any = { Name = "HUD", Enabled = true, IsA = function() return true end }
local gear: any, audio: any = {}, { enterPortal = function() end }
-- The shop with a chest that opens, as ChestOpening leaves the screen.
local shopOpen, settingsOpen = true, true
do
    local opening: any = nil
    local settings: any = { close = function() settingsOpen = false end }
    local function close() shopOpen = false end
    WAY
    gear.makeWay = makeWay
    gear.watch = function()
        camera.CameraType, camera.FieldOfView, hud.Enabled = "Scriptable", 55, false
        opening = { finish = function()
            opening = nil
            camera.CameraType, camera.FieldOfView, hud.Enabled = "Custom", 70, true
        end }
    end
end
local entered: any = nil
local GateController = { new = function(onEnter: any) entered = onEnter end }
WIRING
local crossing: any = nil
do
    local onEnter = entered
    local function thing(): any
        return setmetatable({}, { __index = function(_, key) return if key == "IsA" then function() return true end else nil end })
    end
    local veil = thing()
    veil.Position, veil.Size = vector.create(0, 6, 0), { Y = 12 }
    veil.FindFirstChildOfClass = function() return nil end
    local gate: any = { FindFirstChild = function(_: any, name: string) return if name == "Veil" then veil else nil end }
    local body: any = { FindFirstChild = thing, FindFirstChildOfClass = thing, GetDescendants = function() return {} end }
    local playerGui = { FindFirstChild = function() return hud end }
    local Players = { LocalPlayer = { Character = body, FindFirstChildOfClass = function() return playerGui end } }
    local Workspace = { CurrentCamera = camera }
    local Theme = { reducedMotionEnabled = function() return false end }
    local Instance = { new = thing }
    local Vector2 = { new = function() return 0 end }
    local Vector3 = { new = vector.create, yAxis = vector.create(0, 1, 0) }
    local UDim2 = { fromScale = function() return 0 end }
    local Enum = {
        CameraType = { Scriptable = "Scriptable" }, HighlightDepthMode = {},
        RenderPriority = { Input = { Value = 100 }, Camera = { Value = 200 } },
    }
    local RunService = { BindToRenderStep = function() end }
    local HUD, DISPLAY_ORDER, STEP, WALK, BODY, LIGHT = "HUD", 1, "s", "w", 0, 0
    local function makeMotes(): any return thing() end
    local function makeRings(): any return nil, {} end
    local function walk() end
    local function step() end
    BEGIN
    gear.watch()
    begin("won", gate, 1.4)
end
assert(crossing, "the gate did not start")
assert(crossing.field == 70, `the gate gives back a view of {crossing.field}`)
assert(crossing.cameraType == "Custom", `the gate gives back a camera that is {crossing.cameraType}`)
assert(crossing.hud == hud and not hud.Enabled, "the HUD shows on the way through")
assert(camera.CameraType == "Scriptable", "the gate has the camera")
assert(not shopOpen and not settingsOpen, "a menu is still open")
print("Camera handover passed")
"""


def plain(source):
    # The types of the controller are not here.
    for old, new in {"gate: Model": "gate: any", "{ Fade }": "{ any }", ": Crossing": ": any", ": SurfaceGui?, rings: { Frame }": ": any, rings: any"}.items():
        source = source.replace(old, new)
    return source


with tempfile.TemporaryDirectory() as temp:
    script = Path(temp) / "handover.luau"
    script.write_text(case.replace("WAY", way, 1).replace("WIRING", wiring, 1).replace("    BEGIN\n", plain(begin), 1))
    subprocess.run(["luau", str(script)], check=True, timeout=30)
