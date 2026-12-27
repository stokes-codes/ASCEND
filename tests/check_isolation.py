"""Ensure the place checker rejects server copies in disposable Rojo builds."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parents[1]
cases = {
    "shared/ServiceTypes.luau": "Unexpected replicated script",
    "shared/Nested/Other.luau": "Unexpected replicated script",
    "client/ServiceTypes.luau": "Unexpected ServiceTypes copy",
    "shared/Types.luau": "Server source copied",
}
for destination, expected in cases.items():
    with tempfile.TemporaryDirectory() as temp:
        project = Path(temp)
        shutil.copytree(root / "src", project / "src")
        shutil.copy(root / "default.project.json", project)
        (project / "tests").mkdir()
        shutil.copy(root / "tests/check_place.py", project / "tests")
        target = project / "src" / destination
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(project / "src/server/ServiceTypes.luau", target)
        result = subprocess.run([sys.executable, "tests/check_place.py"], cwd=project,
                                capture_output=True, text=True)
        if result.returncode == 0 or f"ValueError: {expected}" not in result.stderr:
            raise RuntimeError(f"Expected {expected} for {destination}. {result.stderr}")
        print("Correctly rejected", destination)
