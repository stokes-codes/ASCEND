"""Every test in this folder is run by somebody: by a line in the README, or by one of the Python checks."""
import pathlib, re, sys

here = pathlib.Path(__file__).parent
readme = set(re.findall(r"^(?:luau|python3) (?:--codegen )?tests/(\S+)", (here / "README.md").read_text(), re.M))
checks = {path.name: path.read_text() for path in here.glob("*.py")}

forgotten = []
for path in sorted([*here.glob("*.luau"), *here.glob("c13/waves.luau")]):
    used = any(path.name in text for name, text in checks.items() if name != pathlib.Path(__file__).name)
    if path.relative_to(here).as_posix() not in readme and not used:
        forgotten.append(path.name)
for name in sorted(checks):
    if name not in readme:
        forgotten.append(name)
if forgotten:
    sys.exit("Not run by anything, add them to tests/README.md: " + ", ".join(forgotten))
print("Every test is listed")
