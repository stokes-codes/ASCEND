"""Run every QA-03 baseline check and print a single summary."""
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent
CHECKS = (
    "check_audio.py",
    "check_cutscene.py",
    "check_progression.py",
    "check_flourish.py",
)


def main() -> int:
    failed = []
    for name in CHECKS:
        path = HERE / name
        print(f"== {name} ==", flush=True)
        proc = subprocess.run([sys.executable, "-u", str(path)], cwd=HERE.parents[1])
        if proc.returncode != 0:
            failed.append(name)
    if failed:
        print("QA-03 baseline failed: " + ", ".join(failed))
        return 1
    print("QA-03 baseline checks passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
