"""Run the server adapters in Luau with local Player, signal and Vector3 doubles."""
from pathlib import Path
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
server = root / "src/server"
with tempfile.TemporaryDirectory() as temp:
    folder = Path(temp)
    shutil.copy(server / "ServiceTypes.luau", folder)
    shutil.copytree(server / "Combat", folder / "Combat")
    (folder / "Network").mkdir()
    shutil.copy(server / "Network/BlockRelease.luau", folder / "Network")
    adapter = (server / "Network/CombatActionAdapter.luau").read_text()
    harness = (root / "tests/combat_adapter.luau").read_text()
    script = folder / "test.luau"
    script.write_text(harness.replace("-- INSERT ADAPTER", adapter))
    subprocess.run(["luau", str(script)], check=True, timeout=30)

    # ChoosePower and StartRun, with the real StarterPower and TowerService.
    shutil.copytree(server / "Powers", folder / "Powers")
    shutil.copytree(server / "Tower", folder / "Tower")
    session = (server / "Network/SessionRequestAdapter.luau").read_text()
    harness = (root / "tests/session_requests.luau").read_text()
    assert harness.count("-- INSERT SESSION") == 1
    script.write_text(harness.replace("-- INSERT SESSION", session))
    subprocess.run(["luau", str(script)], check=True, timeout=30)
