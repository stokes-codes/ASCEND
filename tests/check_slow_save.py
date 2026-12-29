"""Exercise the real Slice0UI callbacks with table-backed widgets, outside Studio."""
from pathlib import Path
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
controller = (root / "src/client/Controllers/Slice0UI.luau").read_text()
fixture = (root / "tests/integration/slow_save_hud.luau").read_text()


def section(start, stop):
    first = controller.index("    local function " + start + "(")
    return controller[first:controller.index("    " + stop, first)]


handlers = [
    section("refreshSanctuaryChrome", "local function restResultChrome("),
    section("setSanctuary", "local function isActiveCombat("),
    section("paintVitals", "local function clearShopCards("),
    section("updateState", "function self.init("),
]
with tempfile.TemporaryDirectory() as temp:
    project = Path(temp)
    shutil.copytree(root / "src", project / "src")
    shutil.copytree(root / "tests", project / "tests")
    case = project / "tests/integration/slow_save_hud.luau"
    case.write_text(fixture.replace("-- INSERT HUD HANDLERS", "\n".join(handlers)))
    subprocess.run(["luau", str(case)], check=True, timeout=30)
