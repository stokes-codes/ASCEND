"""Offline validator for ASCEND's multi-place Rojo targets (default + Lobby / Campaign / Limitless).

Builds all 4 targets via `rojo build`, verifies mode-specific Bootstrap scripts, enforces zero
server-source leakage into ReplicatedStorage/StarterPlayer, proves the Lobby place contains NO
combat-arena modules, and verifies safe unconfigured defaults + ShouldReserveServer=true.
"""
from pathlib import Path
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]

TARGETS = [
    ("default.project.json", None),
    ("places/lobby.project.json", "Lobby"),
    ("places/campaign.project.json", "Campaign"),
    ("places/limitless.project.json", "Limitless"),
]

LOBBY_FORBIDDEN_SERVER = {
    "TowerWiring",
    "EncounterWiring",
    "SessionWiring",
    "ReviveWiring",
    "SkipAheadWiring",
    "Enemies",
    "Limitless",
    "Admins",
}

ALLOWED_REPLICATED = {
    ("ReplicatedStorage", "ASCEND", name)
    for name in (
        "Bastion", "Boons", "Config", "Crates", "FirstRun", "Gear", "Lifecycle",
        "Modes", "Moves", "Places", "PracticeGround", "PracticeHits", "Skills",
        "Store", "Trials", "Types",
    )
}

server_sources = {
    file.read_text(encoding="utf-8").strip(): file.relative_to(root)
    for file in (root / "src/server").rglob("*.luau")
}


def find_node(tree, path):
    node = tree
    for name in path.split("/"):
        matches = [
            child for child in node.findall("Item")
            if child.findtext("Properties/string[@name='Name']") == name
        ]
        if len(matches) != 1:
            raise ValueError(f"{path}: expected 1 match for {name}, found {len(matches)}")
        node = matches[0]
    return node


def iter_scripts(node, path=()):
    for child in node.findall("Item"):
        current = (*path, child.findtext("Properties/string[@name='Name']"))
        if child.get("class") in {"ModuleScript", "Script", "LocalScript"}:
            yield current, child
        yield from iter_scripts(child, current)


with tempfile.TemporaryDirectory() as tmp:
    for project_rel, role in TARGETS:
        project_file = root / project_rel
        assert project_file.is_file(), f"Missing Rojo target: {project_rel}"
        out = Path(tmp) / f"{role or 'default'}.rbxlx"
        subprocess.run(["rojo", "build", str(project_file), "-o", str(out)], cwd=root, check=True)
        tree = ET.parse(out).getroot()

        boot = find_node(tree, "ServerScriptService/ASCEND/Bootstrap")
        assert boot.get("class") == "Script", f"{project_rel}: Bootstrap must be Script"
        boot_src = boot.findtext("Properties/*[@name='Source']") or ""
        if role is not None:
            assert f"boot{role}" in boot_src, f"{project_rel}: expected boot{role} in Bootstrap"
            assert "enabled = false" in boot_src, f"{project_rel}: draft bootstrap must stay enabled = false"

        client_boot = find_node(tree, "StarterPlayer/StarterPlayerScripts/ASCEND/Bootstrap")
        assert client_boot.get("class") == "LocalScript", f"{project_rel}: client Bootstrap must be LocalScript"

        for path, script_node in iter_scripts(tree):
            if path[0] == "ReplicatedStorage" and path not in ALLOWED_REPLICATED:
                raise ValueError(f"{project_rel}: unexpected replicated script {'/'.join(path)}")
            if path[-1] == "ServiceTypes" and path != ("ServerScriptService", "ASCEND", "ServiceTypes"):
                raise ValueError(f"{project_rel}: ServiceTypes leaked to {'/'.join(path)}")
            if path[:2] != ("ServerScriptService", "ASCEND"):
                source = script_node.findtext("Properties/*[@name='Source']") or ""
                dup = server_sources.get(source.strip())
                if dup is not None:
                    raise ValueError(f"{project_rel}: server source {dup} copied to {'/'.join(path)}")

        if role == "Lobby":
            sss = find_node(tree, "ServerScriptService/ASCEND")
            top_names = {
                child.findtext("Properties/string[@name='Name']")
                for child in sss.findall("Item")
            }
            leaked = sorted(top_names & LOBBY_FORBIDDEN_SERVER)
            assert not leaked, f"Lobby place contains combat-arena modules: {leaked}"
            tower_folder = find_node(tree, "ServerScriptService/ASCEND/Tower")
            tower_children = {
                child.findtext("Properties/string[@name='Name']")
                for child in tower_folder.findall("Item")
            }
            assert tower_children == {"Gathering", "WaitMarks"}, (
                f"Lobby Tower folder should only have Gathering/WaitMarks, got {sorted(tower_children)}"
            )
            print(f"PASS {project_rel}: clean Lobby build (zero combat arenas, {out.stat().st_size:,} bytes)")
        else:
            print(f"PASS {project_rel}: clean build ({out.stat().st_size:,} bytes)")

# Verify safe unconfigured defaults and TeleportAsync ShouldReserveServer contract.
places_src = (root / "src/shared/Places.luau").read_text(encoding="utf-8")
assert "Lobby = 0, Tower = 0, Limitless = 0" in places_src, "Places.ids must default to zeros"
assert "validateDestination" in places_src

travel_src = (root / "src/server/Places/Roblox/Travel.luau").read_text(encoding="utf-8")
assert "ShouldReserveServer = true" in travel_src, "Travel must use ShouldReserveServer = true"
assert "ReservedServerAccessCode" in travel_src, "Travel must reuse ReservedServerAccessCode on retries"
assert "HttpService:GenerateGUID" not in travel_src, "Travel must not fabricate ReservedServerId via GUID"
assert "isValidPlaceId" in travel_src, "Travel must validate placeId before TeleportAsync"

bridge_src = (root / "src/server/Places/PersistenceBridge.luau").read_text(encoding="utf-8")
bridge_code = "\n".join(line for line in bridge_src.splitlines() if not line.lstrip().startswith("--"))
assert "LIVE_WRITES_ENABLED = false" in bridge_code, "PersistenceBridge must keep live writes disabled"
assert "DataStoreService" not in bridge_code, "PersistenceBridge must not call DataStoreService directly"
assert "sanitizeTicket" in bridge_code

# Verify zero cross-boundary string require() calls across src/ and places/.
src_root = (root / "src").resolve()
for scan_dir in (root / "src", root / "places"):
    for p in sorted(scan_dir.rglob("*.luau")):
        top = p.relative_to(src_root).parts[0] if scan_dir == root / "src" else "server"
        for i, line in enumerate(p.read_text(encoding="utf-8").splitlines(), 1):
            for m in re.finditer(r'require\(\s*"([^"]+)"\s*\)', line):
                resolved = (p.parent / m.group(1)).resolve()
                try:
                    res_top = resolved.relative_to(src_root).parts[0]
                except ValueError:
                    res_top = "OUTSIDE"
                assert res_top == top, f"Cross-boundary require: {p}:{i} -> {m.group(1)} ({res_top})"

print("Multi-place architecture checks passed (4 targets)")
