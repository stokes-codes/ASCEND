"""The key that opens the mode screen does nothing behind an open store, and never starts a run alone from there.

The real `pick` of TeamController runs here against a stand-in for both screens."""
from pathlib import Path
import subprocess
import tempfile

source = (Path(__file__).resolve().parents[1] / "src/client/Controllers/TeamController.luau").read_text()
start = "        pick = function("
assert source.count(start) == 1
begin = source.index(start)
pick = source[begin:source.index("        init = function()", begin)]

case = """
local inLobby, storeOpen, opened, refreshed = true, false, false, 0
local modes: any = { isOpen = function() return opened end, open = function() opened = true end }
local store: any = { isOpen = function() return storeOpen end }
local function mayPick() return inLobby end
local function refresh() refreshed += 1 end
local team = {
PICK
}
storeOpen = true
assert(team.pick() == true, "the press was not used up, so a run alone would start behind the store")
assert(not opened, "the mode screen opened over the store")
storeOpen = false
assert(team.pick() == true and opened and refreshed == 1, "the mode screen did not open")
assert(team.pick() == true and refreshed == 1, "opened twice")
opened, inLobby = false, false
assert(team.pick() == false and not opened, "outside the lobby")
inLobby, store = true, nil
assert(team.pick() == true and opened, "no store on this server")
modes = nil
assert(team.pick() == false, "no mode screen on this server")
print("Store and mode screen passed")
"""
with tempfile.TemporaryDirectory() as temp:
    script = Path(temp) / "pick.luau"
    script.write_text(case.replace("PICK\n", pick))
    subprocess.run(["luau", str(script)], check=True, timeout=30)
