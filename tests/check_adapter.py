"""Run the server adapter in Luau with local Player, signal and Vector3 doubles."""
from pathlib import Path
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
server = root / "src/server"
with tempfile.TemporaryDirectory() as temp:
    folder = Path(temp)
    for path in (server / "ServiceTypes.luau", server / "Network/BlockRelease.luau"):
        shutil.copy(path, folder)
    adapter = (server / "Network/CombatActionAdapter.luau").read_text()
    harness = (root / "tests/combat_adapter.luau").read_text()
    script = folder / "test.luau"
    script.write_text(harness.replace("-- INSERT ADAPTER", adapter))
    subprocess.run(["luau", str(script)], check=True, timeout=30)
