"""C21 integration simulation. Only the temporary CLI place has fake engine services."""
from pathlib import Path
import argparse
import shutil
import subprocess
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument("--reward-refresh", action="store_true", help="Run the optional B01 combined fixture")
args = parser.parse_args()

root = Path(__file__).resolve().parents[1]
server = root / "src/server"
with tempfile.TemporaryDirectory() as temp:
    project = Path(temp) / "src"
    shutil.copytree(root / "src", project)
    # Run beside CombatRuntime to keep its relative imports unchanged.
    case = project / "server/Combat/Roblox/check.luau"
    harness = (root / "tests/combat_wiring.luau").read_text()
    for key, path in {
        "RUNTIME": "Combat/Roblox/CombatRuntime.luau",
        "ADAPTER": "Network/CombatActionAdapter.luau",
        "TOWER_RUNTIME": "Tower/Roblox/TowerRuntime.luau",
        "TOWER_WIRING": "TowerWiring.luau",
        "ENCOUNTERS": "EncounterWiring.luau",
        "SPAWN": "PlayerSpawn.luau",
        "SESSION_ADAPTER": "Network/SessionRequestAdapter.luau",
        "SNAPSHOT_ADAPTER": "Network/SnapshotRequestAdapter.luau",
        "SESSION_WIRING": "SessionWiring.luau",
        "SKIP": "Network/SkipReturnAdapter.luau",
        "WIRING": "CombatWiring.luau",
    }.items():
        marker = "-- INSERT " + key
        assert harness.count(marker) == 1
        harness = harness.replace(marker, (server / path).read_text())
    if args.reward_refresh:
        marker = "-- OPTIONAL REWARD REFRESH"
        assert harness.count(marker) == 1
        probe = (root / "tests/integration/reward_refresh.luau").read_text()
        harness = harness.replace(marker, probe)
    case.write_text(harness)
    subprocess.run(["luau", str(case)], check=True, timeout=30)
