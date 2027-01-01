"""Picks up a controller while menus are open, with the real code of Slice0UI and GearController and stand-in buttons."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]


def cut(source, start, end):
    assert source.count(start) == 1, start
    begin = source.index(start) + len(start)
    return source[begin:source.index(end, begin)]


ui = (root / "src/client/Controllers/Slice0UI.luau").read_text()
gear = (root / "src/client/Controllers/GearController.luau").read_text()
switched = cut(ui, "        UserInputService.LastInputTypeChanged:Connect(function()\n", "\n        end)\n")
selecting = "local function selectFirst()\n" + cut(
    gear, "    local function selectFirst()\n", "    local function readState(")
case = """
local input = "Gamepad1"
local GuiService: any = { SelectedObject = nil }
local UserInputService = { GetLastInputType = function() return { Name = input } end }
local function button(name: string): any return { Name = name, Visible = true } end
local cards: any = {
    { button = button("one"), action = nil }, { button = button("two"), action = "Buy" }, { button = button("three"), action = "Buy" },
}
local panel: any = { cards = function() return cards end }
local gui: any = { Enabled = true }
local entry = button("entry")
local opened, opening = false, nil :: any
-- The settings lie over everything else while they are open.
local inSettings = false
local settings: any = { isOpen = function() return inSettings end, focus = function() GuiService.SelectedObject = { Name = "settings" } end }
SELECTING
local gear: any = { ready = function() return true end, focus = (focus :: any), inSettings = function() return inSettings end }
local latestRun, shopOpen, entryShown = nil :: any, false, "Choose" :: string?
local shopClose, playButton, flame = button("shopClose"), button("play"), button("flame")
local function currentInputKind() return if string.find(input, "Gamepad") then "gamepad" else "mouse" end
local function refreshKeybinds() end
local painted = 0
local function paintActions() painted += 1 end
local function isPractising() return false end
-- The mode screen, the store, the crates or the result of a Limitless run lies over the lobby.
local hasScreen = false
local team: any = { hasScreen = function() return hasScreen end }
ENTRY_FOCUS
local function switch()
SWITCHED
end
local function selected(): string? return GuiService.SelectedObject and GuiService.SelectedObject.Name end

switch()
assert(selected() == "flame")
assert(painted == 1, "the skill buttons follow the input: a finger needs them")
entryShown = nil
switch()
assert(selected() == "play", "with a power it starts on Play")
playButton.Visible = false
switch()
assert(selected() == "entry", "hidden Play took selection in the hall")
entry.Visible = false
switch()
assert(selected() == nil, "hidden entry retained focus")
entry.Visible, playButton.Visible = true, true
-- A screen over the lobby picks its own button. Which of the two hears of the controller first is not certain.
hasScreen, GuiService.SelectedObject = true, button("mode")
switch()
assert(selected() == "mode", "the lobby took the controller from the open screen: " .. tostring(selected()))
hasScreen = false
inSettings = true
switch()
assert(selected() == "settings", "the settings are open, but the controller is on " .. tostring(selected()))
inSettings = false
shopOpen, opened = true, true
switch()
assert(selected() == "two", "the chest screen is open, but the controller is on " .. tostring(selected()))
-- Already on a card, for example after touching the mouse: stay there.
GuiService.SelectedObject = cards[3].button
switch()
assert(selected() == "three")
-- Nothing to buy or wear: the first card still gets it.
for _, card in cards do card.action = nil end
GuiService.SelectedObject = nil
switch()
assert(selected() == "one")
-- While a chest opens nothing is selected, so a press only ends the scene.
GuiService.SelectedObject = nil
opening, gui.Enabled = {}, false
switch()
assert(selected() == nil, "selected behind the opening: " .. tostring(selected()))
opening, gui.Enabled = nil, true
input = "MouseMovement"
switch()
assert(selected() == nil)
-- Without the server's chests the old preview keeps its close button.
input, gear.ready = "Gamepad1", function() return false end
switch()
assert(selected() == "shopClose")
gear = nil
switch()
assert(selected() == "shopClose")
print("Controller focus on the chest screen passed")
"""
case = case.replace("ENTRY_FOCUS", "local function focusEntry()" + cut(ui, "    local function focusEntry()", "    local function setSanctuary()"))
with tempfile.TemporaryDirectory() as temp:
    script = Path(temp) / "focus.luau"
    script.write_text(case.replace("SELECTING", selecting).replace("SWITCHED", switched))
    subprocess.run(["luau", str(script)], check=True, timeout=30)
