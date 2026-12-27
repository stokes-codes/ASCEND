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
check("ServerScriptService/ASCEND/Bootstrap", "Script")
check("StarterPlayer/StarterPlayerScripts/ASCEND/Bootstrap", "LocalScript")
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
