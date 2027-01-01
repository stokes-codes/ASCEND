"""Roblox can drop an Instance from a weak table while it is still in the game: only the Lua side of it has to be unused.

On 2026-12-31 that dressed the Sanctuary again and again, so a second Keeper stood at home while the first one walked.
"""
from pathlib import Path
import re
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]

# A weak table may only hold work that is still running, because that keeps its own Instance alive.
allowed = {
    "src/client/Art/GearModels.luau": {"wanted", "watched"},
    "src/server/Places/Roblox/Travel.luau": {"current"},
}
for file in sorted((root / "src").rglob("*.luau")):
    name = str(file.relative_to(root))
    for table in re.findall(r"local (\w+)[^\n]*setmetatable\(\{\}, \{ *__mode", file.read_text()):
        assert table in allowed.get(name, set()), f"{name}: {table} can forget an Instance that is still there"

# The whole module with a small stand-in for Roblox, in which every weak table forgets everything between two looks.
source = (root / "src/client/Art/WorldModels.luau").read_text()
case = """
local weak = {}
local function setmetatable(t, meta) if meta.__mode then table.insert(weak, t) end return t end
local function instance(name, class)
    local made = { Name = name, children = {}, attributes = {}, LocalTransparencyModifier = 0, CastShadow = true }
    made = (getfenv() :: any).setmetatable(made, { __newindex = function(t, key, value)
        if key == "Parent" then table.insert(value.children, t) end
        rawset(t, key, value)
    end })
    function made:IsA(kind) return kind == class or (kind == "BasePart" and (class == "Part" or class == "MeshPart")) end
    function made:GetChildren() return table.clone(self.children) end
    function made:GetDescendants() return table.clone(self.children) end
    function made:FindFirstChild(wanted) for _, child in self.children do if child.Name == wanted then return child end end return nil end
    function made:SetAttribute(key, value) self.attributes[key] = value end
    function made:GetAttribute(key) return self.attributes[key] end
    made.DescendantAdded = { Connect = function() end }
    return made
end
local frame = (getfenv() :: any).setmetatable({}, { __mul = function(a) return a end })
local CFrame = { new = function() return frame end, Angles = function() return frame end }
local Color3 = { fromRGB = function() return {} end }
local tower, room, floor, box = instance("Tower", "Model"), instance("Sanctuary", "Model"), instance("Floor", "Part"), instance("Keeper", "Part")
floor.CFrame, floor.Size = frame, { X = 1, Y = 1, Z = 1 }
room.Parent = tower floor.Parent = room box.Parent = room
local workspace = { FindFirstChild = function() return tower end, ASCEND = { Bastion = "Bastion" } }
local game = { GetService = function() return workspace end }
local modules = {
    Bastion = { isOpen = false }, KitRoom = {}, KitRooms = {}, VaultLayout = { plan = function() return {} end },
    ModelLayout = {
        world = { Lobby = { pieces = {} }, Sanctuary = { pieces = { { kind = "Keeper", at = { 0, 0, 0 } } } } },
        kinds = { Keeper = { { mesh = "Keeper", look = "Keeper", center = { 0, 0, 0 } } } },
        isReplaced = function(_, name) return name == "Keeper" end,
    },
    ModelLibrary = { load = function() return true end, copy = function() return instance("Model_Keeper", "MeshPart") end },
}
local script = { Parent = (getfenv() :: any).setmetatable({}, { __index = function(_, name) return name end }) }
local function require(name) return modules[name] end
local looks = {}
local task = {
    spawn = function(act) local thread = coroutine.create(act) assert(coroutine.resume(thread)) if coroutine.status(thread) == "suspended" then table.insert(looks, thread) end end,
    wait = function() coroutine.yield() end,
}
local module = (function()
SOURCE
end)()
module.start()
assert(#looks == 1)
local function keepers() local n = 0 for _, child in room.children do if child.Name == "Model_Keeper" then n += 1 end end return n end
for look = 1, 5 do
    for _, t in weak do table.clear(t) end
    assert(coroutine.resume(looks[1]))
    assert(keepers() == 1, `{keepers()} Keepers after look {look}`)
end
assert(box.LocalTransparencyModifier == 1, "the server's own Keeper still shows")
-- A new room after the old one went away gets its own.
local again, ground = instance("Sanctuary", "Model"), instance("Floor", "Part")
ground.CFrame, ground.Size = frame, { X = 1, Y = 1, Z = 1 }
ground.Parent = again tower.children = { again } room = again
assert(coroutine.resume(looks[1]))
assert(keepers() == 1, "the new room has no Keeper")
"""
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "world.luau"
    path.write_text(case.replace("SOURCE", source.replace("--!strict", "")))
    subprocess.run(["luau", str(path)], check=True, timeout=30)

# The player's own new body: armor once it is whole, and again when Roblox swaps a limb. Also when it comes in the same moment as the last one.
source = (root / "src/client/Controllers/GearController.luau").read_text()
start = source.index("    local limbs: RBXScriptConnection? = nil")
part = source[start:source.index("\n    local function build()", start)]
case = """
type Model = any
type RBXScriptConnection = any
local LIMB_TIMEOUT = 20
local later, slow, dressed = {}, {}, {}
local task = { defer = function(act) table.insert(later, act) end, delay = function(_, act) table.insert(slow, act) end }
local function flush(list) for _, act in table.clone(list) do act() end table.clear(list) end
local function body(name)
    local made = { name = name, isWhole = false, listeners = {} }
    made.ChildAdded = { Connect = function(_, act) made.listeners[act] = true return { Disconnect = function() made.listeners[act] = nil end } end }
    function made.add(isPart) for act in table.clone(made.listeners) do act({ IsA = function() return isPart end }) end end
    return made
end
local player: any = { Character = nil }
local GearModels = { hasLimbs = function(character) return character.isWhole end }
local function dressNow() table.insert(dressed, player.Character.name) end
PART
local first, second = body("first"), body("second")
player.Character = first onCharacter(first) first.add(true) flush(later)
assert(#dressed == 0, "dressed before the body was whole")
first.isWhole = true first.add(true) first.add(true) flush(later)
assert(#dressed == 1, `dressed {#dressed} times when the head came`)
first.add(false) flush(later)
assert(#dressed == 1, "the armor itself started it again")
first.add(true) flush(later)
assert(#dressed == 2, "a swapped head has no helmet")
first.add(true) second.isWhole = true player.Character = second onCharacter(second) flush(later)
assert(#dressed == 3 and dressed[3] == "second", "the new body was forgotten")
first.add(true) flush(later)
assert(#dressed == 3, "the old body still listens")
flush(slow) assert(#dressed == 3, "a whole body is dressed again after the wait")
-- News of the first body can come after the second one stands there.
onCharacter(first) flush(later) second.add(true) flush(later)
assert(#dressed == 4 and dressed[4] == "second", "late news of an old body took the armor's ear off the new one")
local odd = body("odd") player.Character = odd onCharacter(odd) flush(later) flush(slow)
assert(dressed[5] == "odd", "a body that is never whole stays bare")
"""
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "body.luau"
    path.write_text(case.replace("PART", part))
    subprocess.run(["luau", str(path)], check=True, timeout=30)
print("Remembered instances passed")
