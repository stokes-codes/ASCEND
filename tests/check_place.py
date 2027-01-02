"""Check the actual Rojo artifact without launching Studio."""
import json
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as temp:
    place = Path(temp) / "test.rbxlx"
    subprocess.run(["rojo", "build", "-o", str(place)], cwd=root, check=True)
    tree = ET.parse(place).getroot()


def check(path, expected):
    node = tree
    for name in path.split("/"):
        matches = [child for child in node.findall("Item")
                   if child.findtext("Properties/string[@name='Name']") == name]
        if len(matches) != 1:
            raise ValueError(f"{path}: found {len(matches)} matches for {name}")
        node = matches[0]
    if node.get("class") != expected:
        raise ValueError(f"{path}: expected {expected}, got {node.get('class')}")


for module in ("Config", "Lifecycle", "Types"):
    check("ReplicatedStorage/ASCEND/" + module, "ModuleScript")
check("ServerScriptService/ASCEND/ServiceTypes", "ModuleScript")
check("ServerScriptService/ASCEND/Network/SkipReturnAdapter", "ModuleScript")
check("ServerScriptService/ASCEND/Network/EndingAdapter", "ModuleScript")
check("ServerScriptService/ASCEND/Network/BlockRelease", "ModuleScript")
check("ServerScriptService/ASCEND/Network/CombatActionAdapter", "ModuleScript")
check("ServerScriptService/ASCEND/PlayerSpawn", "ModuleScript")
check("ServerScriptService/ASCEND/TowerWiring", "ModuleScript")
check("ServerScriptService/ASCEND/EncounterWiring", "ModuleScript")
check("ServerScriptService/ASCEND/CombatWiring", "ModuleScript")
check("ServerScriptService/ASCEND/Bootstrap", "Script")
check("StarterPlayer/StarterPlayerScripts/ASCEND/Bootstrap", "LocalScript")


def scripts(node, path=()):
    for child in node.findall("Item"):
        current = (*path, child.findtext("Properties/string[@name='Name']"))
        if child.get("class") in {"ModuleScript", "Script", "LocalScript"}:
            yield current, child
        yield from scripts(child, current)


# Inspect every descendant, including copies that did not come from src/server.
allowed = {("ReplicatedStorage", "ASCEND", name) for name in ("Bastion", "Boons", "Config", "Crates", "FirstRun", "Gear", "Lifecycle", "Modes", "Moves", "Places", "PracticeGround", "PracticeHits", "Skills", "Store", "Trials", "Types")}
# Names alone miss a server file copied over a permitted shared module.
server_sources = {
    file.read_text(encoding="utf-8").strip(): file.relative_to(root)
    for file in (root / "src/server").rglob("*.luau")
}
for path, script in scripts(tree):
    if path[0] == "ReplicatedStorage" and path not in allowed:
        raise ValueError(f"Unexpected replicated script: {'/'.join(path)}")
    if path[-1] == "ServiceTypes" and path != ("ServerScriptService", "ASCEND", "ServiceTypes"):
        raise ValueError(f"Unexpected ServiceTypes copy: {'/'.join(path)}")
    if path[:2] != ("ServerScriptService", "ASCEND"):
        source = script.findtext("Properties/*[@name='Source']")
        if source is None:
            raise ValueError(f"Cannot inspect source at {'/'.join(path)}")
        duplicate = server_sources.get(source.strip())
        if duplicate is not None:
            raise ValueError(f"Server source copied from {duplicate} to {'/'.join(path)}")
print("Rojo place checks passed")

# A valid server mapping alone does not rule out a second, replicated copy.
mapping = json.loads(subprocess.check_output(["rojo", "sourcemap"], cwd=root))


def check_boundary(node, path=()):
    path = (*path, node["name"])
    for source in node.get("filePaths", []):
        if Path(source).parts[:2] == ("src", "server") and path[1:3] != ("ServerScriptService", "ASCEND"):
            raise ValueError(f"Server source {source} mapped to {'/'.join(path)}")
    for child in node.get("children", []):
        check_boundary(child, path)


check_boundary(mapping)
print("Server source boundary passed")
