"""A queued activation must not buy from a hidden page or a closing shop."""
from pathlib import Path
import subprocess
import tempfile

source = (Path(__file__).resolve().parents[1] / "src/client/UI/GearPanel.luau").read_text()
start = source.index("        card.button.Activated:Connect(")
handler = source[start:source.index("\n    end\n", start)]
start = source.index("        setVisible = function(visible: boolean)")
hide = source[start:source.index("        hideNow = ", start)]
case = """
local calls, press = 0, nil
local gui, shade, panel = {Enabled=true}, {Visible=true}, {Visible=true}
local card = {id="test", action="Buy", frame={Visible=false},
    button={Activated={Connect=function(_, fn) press=fn end}}}
local function onAction() calls += 1 end
HANDLER
press()
assert(calls == 0, "hidden page sent a request")
card.frame.Visible, shade.Visible = true, false
press()
assert(calls == 0, "close tween sent a request")
shade.Visible, gui.Enabled = true, false
press()
assert(calls == 0, "disabled shop sent a request")
gui.Enabled = true
press()
assert(calls == 1)
local Theme = {playPanelClose=function() end}
local GuiService = {SelectedObject={IsDescendantOf=function(_, item) return item==panel end}}
local handle = {
HIDE
}
handle.setVisible(false)
assert(not GuiService.SelectedObject, "closing shop kept controller focus")
"""
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "gear.luau"
    path.write_text(case.replace("HANDLER", handler).replace("HIDE", hide))
    subprocess.run(["luau", str(path)], check=True, timeout=30)
