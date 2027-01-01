#!/usr/bin/env python3
"""Runs the real ModelLibrary: one shape can be worn in two looks, whichever was loaded first.

The stone practice targets and the living Hollow Stalkers share their shapes. Run from the repository root.
"""
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent.parent
source = (ROOT / "src/client/Art/ModelLibrary.luau").read_text()
lines = [line for line in source.splitlines() if not line.startswith("--!")]
body = "\n".join(line for line in lines if "game:GetService" not in line and "require(" not in line and "WaitForChild" not in line)
STAND_INS = """
local function instance(class): any
    local self: any = { ClassName = class, children = {} }
    function self:Clone()
        local twin: any = instance(class)
        for key, value in self do
            if key ~= "children" and type(value) ~= "function" and key ~= "Parent" then twin[key] = value end
        end
        for _, child in self.children do table.insert(twin.children, child) end
        return twin
    end
    return setmetatable({}, {
        __index = self,
        __iter = function() return next, self end,
        __newindex = function(_, key, value)
            if key == "Parent" and value then table.insert(value.children, self) end
            self[key] = value
        end,
    })
end
local Color3 = { fromRGB = function(r, g, b) return `{r},{g},{b}` end, new = function(r, g, b) return `{r * 255},{g * 255},{b * 255}` end }
local Enum: any = setmetatable({}, { __index = function(_, kind) return setmetatable({}, { __index = function(_, name) return name end }) end })
local Content = { fromUri = function(uri) return uri end }
local made = 0
local AssetService = { CreateMeshPartAsync = function(_, uri) made += 1 return instance("MeshPart") end }
local ContentProvider = { PreloadAsync = function() end }
local Surfaces = { FindFirstChild = function(_, name) return instance("SurfaceAppearance") end }
local ModelLayout = { meshes = { Stalker_Head = 1 } }
local function fresh(): any
"""
STEPS = """
end
for _, order in { { "Stalker", "Effigy" }, { "Effigy", "Stalker" } } do
    made = 0
    local library = fresh()
    for _, look in order do
        assert(library.load("Stalker_Head", look))
        assert(library.load("Stalker_Head", look))
    end
    assert(made == 2, `{made} downloads`)
    local stone, living = library.copy("Stalker_Head", "Effigy"), library.copy("Stalker_Head", "Stalker")
    assert(stone.Material == "Slate" and #stone.children == 0, `{order[1]} first: the stone target wears {stone.Material}`)
    assert(living.Material == "SmoothPlastic" and #living.children == 1, `{order[1]} first: the Stalker wears {living.Material}`)
    assert(stone.Name == "Model_Stalker_Head" and living.Name == stone.Name)
end
print("one shape, two looks: passed")
"""
with tempfile.TemporaryDirectory() as folder:
    path = Path(folder) / "looks.luau"
    path.write_text(STAND_INS + body + STEPS)
    result = subprocess.run(["luau", str(path)], capture_output=True, text=True)
print((result.stdout + result.stderr).strip())
sys.exit(result.returncode)
