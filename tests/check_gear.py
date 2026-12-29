"""Runs GearWiring with fake engine services and the real rules. Only the temporary copy is changed."""
from pathlib import Path
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as temp:
    project = Path(temp) / "src"
    shutil.copytree(root / "src", project)
    harness = (root / "tests/gear_wiring.luau").read_text()
    marker = "-- INSERT GEAR"
    assert harness.count(marker) == 1
    case = project / "server/check.luau"
    case.write_text(harness.replace(marker, (root / "src/server/GearWiring.luau").read_text()))
    subprocess.run(["luau", str(case)], check=True, timeout=30)
