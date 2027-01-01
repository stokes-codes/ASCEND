"""Offline request boundary checks. Arguments are seed count and first seed."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

tests = Path(__file__).resolve().parent
server = tests.parent / "src/server"
modules = ["GearWiring", "ReviveWiring", "StoreWiring", "CrateWiring", "SkipAheadWiring"] + [
    "Network/" + name + "Adapter" for name in
    ("SkipReturn", "SkipFloor", "Ending", "CombatAction", "SessionRequest", "SnapshotRequest")
]
source = (tests / "random_requests.luau").read_text()
for module in modules:
    marker = "-- INSERT " + Path(module).name
    assert source.count(marker) == 1
    source = source.replace(marker, (server / (module + ".luau")).read_text())

with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    for module in ("Combat/ActionRequest", "Network/BlockRelease", "Progression/GearService",
                   "Store/StoreService", "Store/CrateService", "Tower/Revives", "Tower/Skips", "ServiceTypes", "Powers/StarterPower",
                   "Admins", "Tower/Climb"):
        path = module + ".luau"
        (folder / path).parent.mkdir(exist_ok=True)
        shutil.copy(server / path, folder / path)
    script = folder / "requests.luau"
    script.write_text(source)
    subprocess.run(["luau", str(script), "-a", *(sys.argv[1:] or ["40"])], check=True, timeout=90)
