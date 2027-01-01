"""Every texture the uploaded models ask for is in KitSurfaces.model.json, and none is left over."""
import json
import re
from pathlib import Path

art = Path(__file__).resolve().parent.parent / "src/client/Art"
wanted = {name for file in (art / "Kits").glob("*.luau") for name in re.findall(r'surface = "([^"]+)"', file.read_text(encoding="utf-8"))}
surfaces = json.loads((art / "KitSurfaces.model.json").read_text(encoding="utf-8"))["children"]
there = [child["name"] for child in surfaces]
assert len(there) == len(set(there)), "a texture is listed twice"
assert wanted == set(there), f"missing {sorted(wanted - set(there))}, left over {sorted(set(there) - wanted)}"
for child in surfaces:
    for key, value in child["properties"].items():
        assert re.fullmatch(r"rbxassetid://\d+", value), f"{child['name']}: {key} is {value}"
print(f"Kit textures passed ({len(there)})")
