"""Goes in and out of the lobby with the real code of Slice0UI and SanctuaryLayout, and counts how often the power panel opens."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
ui = (root / "src/client/Controllers/Slice0UI.luau").read_text()


def cut(start, end):
    assert ui.count(start) == 1, start
    begin = ui.index(start)
    return ui[begin:ui.index(end, begin)]


case = """
local SanctuaryLayout = require("LAYOUT")
local now, opened, closed = 100, 0, 0
local os = { clock = function() return now end }
local room: string? = nil
local function isInRoom(name: string): boolean return room == name end
local latestState, latestRun, shopOpen = nil :: any, nil :: any, false
local sanctuary, entry = {}, { selectFlame = function() end }
local Theme = { playPanelOpen = function() opened += 1 end, playPanelClose = function() closed += 1 end }
ENTRY
local function step(seconds: number) now += seconds refreshEntry() end

step(1)
assert(opened == 0, "asks before the server said anything")
latestState, room = { powerId = nil }, "Lobby"
step(1)
assert(opened == 0, "the lobby asks for a power")
room = "Sanctuary"
latestState = { powerId = nil }
step(0)
assert(opened == 1, "a new player has to choose")
-- The server gives the power.
latestState, boundAt = { powerId = "Flame" }, now
step(0)
assert(opened == 1 and closed == 0, "the same panel says it")
step(10)
assert(closed == 1, "it goes by itself")
for _ = 1, 3 do
    latestRun = {} step(5) latestRun = nil step(5) shopOpen = true step(5) shopOpen = false step(5)
end
assert(opened == 1, `after three runs and three visits to the shop the panel has opened {opened} times`)
-- Somebody who joins with a power never sees it.
opened, boundAt, latestState = 0, nil, nil
step(1)
latestState = { powerId = "Frost" }
step(1)
assert(opened == 0)
-- The shop for Gold: in the hall, between floors and between waves, but not in the lobby.
local UIState = require("STATE")
assert(not UIState.mayOpenShop("Lobby", false, false), "the lobby sells for Gold")
assert(UIState.mayOpenShop("Sanctuary", false, false) and UIState.mayOpenShop(nil, false, false))
assert(not UIState.mayOpenShop("Sanctuary", true, false), "a shop in a fight")
assert(UIState.mayOpenShop("Lobby", true, true), "Limitless began in the lobby, and its break has no shop")
print("The power panel shows once")
"""
with tempfile.TemporaryDirectory(dir=root / "tests") as temp:
    script = Path(temp) / "entry.luau"
    script.write_text(case.replace("LAYOUT", "../../src/client/UI/SanctuaryLayout").replace("STATE", "../../src/client/UI/Slice0UIState").replace(
        "ENTRY", cut("    -- When the player got their power.", "    local function refreshSanctuaryChrome()")))
    subprocess.run(["luau", str(script)], check=True, timeout=30)
assert "if shopOpen or not UIState.mayOpenShop(player:GetAttribute(\"Room\"), latestRun ~= nil, between or isWaveBreak()) then" in ui
# Nothing else may open it.
assert ui.count("Theme.playPanelOpen(sanctuary)") == 1, "something else opens the power panel"
