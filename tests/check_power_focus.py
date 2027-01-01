"""Exercise PowerChoice.new with deterministic input. Studio owns actual navigation."""
from pathlib import Path
import subprocess
import tempfile

source = Path("src/client/UI/PowerChoice.luau").read_text()
setup = """
local function noop() end
local function signal()
    local callbacks = {}
    return {
        Connect = function(_, callback) table.insert(callbacks, callback) end,
        fire = function(...)
            for _, callback in callbacks do callback(...) end
        end,
    }
end
local pad = "Gamepad1"
local input = {
    GetLastInputType = function() return {Name = pad} end,
    LastInputTypeChanged = signal(), InputBegan = signal(),
}
local focus = {}
local services = {GuiService = focus, UserInputService = input}
local game = {GetService = function(_, key) return assert(services[key]) end}
local nodes = {}
local function find(parent, name)
    for _, node in nodes do
        if node.Name == name and (not parent or node.Parent == parent) then return node end
    end
    error(name)
end
local Instance = {new = function()
    local node = {
        Activated = signal(), AbsoluteSize = {X = 844, Y = 390},
        GetPropertyChangedSignal = signal, FindFirstChild = find,
        IsDescendantOf = function(self, ancestor)
            while self.Parent do
                self = self.Parent
                if self == ancestor then return true end
            end
            return false
        end,
    }
    table.insert(nodes, node)
    return node
end}
local Vector2 = {new = noop}
local UDim2 = {new = noop, fromScale = noop, fromOffset = noop}
local Enum = {
    KeyCode = {One = 1, Two = 2, Three = 3, Return = 4},
    SelectionBehavior = {Stop = "Stop"}, TextXAlignment = {}, TextYAlignment = {}, TextTruncate = {},
}
local script = {Parent = {
    Slice0UITheme = {
        color = function(name) return name end, stylePanel = noop, styleLabel = noop,
        styleButton = noop, bindHoverPress = noop, resizeLabel = noop,
    },
    PowerPicture = {new = function() return {image = {}, show = noop} end},
}}
local function require(module) return module end
local now = 0
local os = {clock = function() return now end}
local Screen = (function()
"""
checks = """
end)()
local options, sent = {}, {}
for _, id in {"Flame", "Lightning", "Frost"} do
    table.insert(options, {id = id, attacks = {"A", "B", "C", "D"}, line = id})
end
local screen = Screen.new({}, options, 5, function(id) table.insert(sent, id) end)
local action, frost = find(nil, "Action"), find(nil, "Frost")
local outside = Instance.new()
local function switch(device)
    pad = device
    input.LastInputTypeChanged.fire()
end
screen.show(nil)
assert(focus.SelectedObject == find(nil, "Flame"))
focus.SelectedObject = frost
screen.show(29)
assert(focus.SelectedObject == frost)
frost.Activated.fire()
screen.show(28)
assert(focus.SelectedObject == action and action.Text == "Fight with Frost")
action.Activated.fire()
action.Activated.fire()
assert(#sent == 1 and sent[1] == "Frost")
switch("Touch")
assert(focus.SelectedObject == nil)
switch("Gamepad2")
assert(focus.SelectedObject == frost)
screen.hide()
assert(focus.SelectedObject == nil)
now = 2
action.Activated.fire()
input.InputBegan.fire({KeyCode = 4}, false)
assert(#sent == 1)
screen.show(1)
assert(focus.SelectedObject == frost)
focus.SelectedObject = outside
screen.hide()
assert(focus.SelectedObject == outside)
-- A button let go after the time ran out still reports its press.
find(nil, "Flame").Activated.fire()
assert(focus.SelectedObject == outside, "a closed screen took the controller")
screen.show(nil)
assert(action.Text == "Fight with Frost", "a closed screen changed the choice")
screen.hide()
switch("Keyboard")
screen.show(nil)
input.InputBegan.fire({KeyCode = 2}, false)
input.InputBegan.fire({KeyCode = 4}, true)
assert(#sent == 1)
input.InputBegan.fire({KeyCode = 4}, false)
assert(#sent == 2 and sent[2] == "Lightning")
screen.hide()
"""
with tempfile.TemporaryDirectory() as folder:
    path = Path(folder) / "focus.luau"
    path.write_text(setup + source + "\n" + checks)
    subprocess.run(["luau", str(path)], check=True)
