"""Exercise GearController's actual gamepad handler with local input stand-ins."""
from pathlib import Path
import subprocess
import tempfile

source = (Path(__file__).resolve().parents[1] / "src/client/Controllers/GearController.luau").read_text()
start = source.index("UserInputService.InputBegan:Connect(")
handler = source[start:source.index("\n        readGear()", start)]
with tempfile.TemporaryDirectory() as tmp:
    test = Path(tmp) / "input.luau"
    test.write_text("""
local Enum = {KeyCode={ButtonX="X", ButtonB="B"}}
local callback, focused
local UserInputService = {
    InputBegan={Connect=function(_, fn) callback=fn end},
    GetFocusedTextBox=function() return focused end,
}
local view, gui = {}, {Enabled=true}
local offered, opened, opening, settings = false, false, nil, nil
local count = 0
local function whenPressed() count += 1 opened=true end
local function close() opened=false end
""" + handler + """
local function press(processed) callback({KeyCode="X"}, processed or false) end
offered=true
press()
view.nextFloor=9
offered=false
press()
offered=true
press(true)
focused={}
press()
focused=nil
gui.Enabled=false
press()
gui.Enabled=true
opening={}
press()
opening=nil
settings={isOpen=function() return true end}
press()
settings=nil
assert(count==0)
press()
press()
assert(count==1 and opened)
callback({KeyCode="B"},false)
assert(not opened)
print("Gate shortcut eligibility, duplicate input and close passed")
""")
    subprocess.run(["luau", str(test)], check=True)
