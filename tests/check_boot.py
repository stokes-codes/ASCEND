"""Exercise the actual boot scripts in Luau with simulated Roblox instance arrival."""
from pathlib import Path
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parents[1]
harness = """
local function boot(game, print, script)
    -- BOOTSTRAP
end

for _, missing in {"none", "ASCEND", "Config", "Lifecycle", "invalid Config", "invalid Lifecycle"} do
    local storage, folder, controllers, ui, clientRoot, logs, waits = {}, {}, {}, {}, nil, {}, {}
    controllers.WaitForChild = function(parent, name, timeout)
        assert(timeout == 10, "unexpected timeout")
        table.insert(waits, name)
        if name == missing then return nil end
        local child = {
            Name = name,
            IsA = function(_, class)
                return class == "ModuleScript"
            end,
        }
        parent[name] = child
        return child
    end
    ui.WaitForChild = controllers.WaitForChild
    clientRoot = {
        WaitForChild = function(parent, name, timeout)
            assert(timeout == 10, "unexpected timeout")
            table.insert(waits, name)
            if name == missing then return nil end
            local child
            if name == "Controllers" then
                child = controllers
                child.Name = name
                child.IsA = function(_, class) return class == "Folder" end
            elseif name == "UI" then
                child = ui
                child.Name = name
                child.IsA = function(_, class) return class == "Folder" end
            else
                child = {
                    Name = name,
                    IsA = function(_, class) return class == "ModuleScript" end,
                }
            end
            parent[name] = child
            return child
        end,
    }
    local script = {Parent = clientRoot}
    local function wait(parent, name, timeout)
        assert(timeout == 10, "unexpected timeout")
        table.insert(waits, name)
        if name == missing then return nil end
        -- Instances appear only when waited for.
        local child = if name == "ASCEND" then folder else {
            IsA = function(_, class)
                return class == "ModuleScript" and missing ~= "invalid " .. name
            end,
        }
        parent[name] = child
        return child
    end
    storage.WaitForChild = wait
    folder.WaitForChild = wait
    local game = {
        GetService = function(_, name)
            assert(name == "ReplicatedStorage")
            return storage
        end,
        IsLoaded = function()
            return true
        end,
        Loaded = {
            Wait = function()
                error("Loaded:Wait should not run after the game is loaded")
            end,
        },
    }
    local ok, err = pcall(boot, game, function(msg) table.insert(logs, msg) end, script)
    if missing == "none" then
        assert(ok, tostring(err))
        local expected = "ASCEND,Config,Lifecycle"
        if IS_CLIENT then
            expected = "ASCEND,Config,Lifecycle,Controllers,UI,Slice0UIState,Slice0UI,CombatController,AudioController,CutsceneController,FloorController,GateController,GearController,TutorialController,DrillController,EndingController,TeamController"
        end
        assert(table.concat(waits, ",") == expected, table.concat(waits, ","))
        assert(#logs == 1 and string.find(logs[1], "[ASCEND] SIDE ready", 1, true))
    else
        local expected = string.gsub(missing, "^invalid ", "")
        assert(not ok and string.find(tostring(err), expected, 1, true), tostring(err))
        assert(#logs == 0, "failed boot printed ready")
    end
end
"""

client_late_load = """
do
    local storage, folder, logs, waits = {}, {}, {}, {}
    local loaded = false
    local controllers, ui = {}, {}
    controllers.WaitForChild = function(parent, name, timeout)
        assert(timeout == 10, "unexpected timeout")
        table.insert(waits, name)
        local child = {Name = name, IsA = function(_, class) return class == "ModuleScript" end}
        parent[name] = child
        return child
    end
    ui.WaitForChild = controllers.WaitForChild
    local clientRoot = {
        WaitForChild = function(parent, name, timeout)
            assert(loaded, "client waited for a client module before game.Loaded")
            assert(timeout == 10, "unexpected timeout")
            table.insert(waits, name)
            local child
            if name == "Controllers" then
                child = controllers
                child.Name = name
                child.IsA = function(_, class) return class == "Folder" end
            elseif name == "UI" then
                child = ui
                child.Name = name
                child.IsA = function(_, class) return class == "Folder" end
            else
                child = {Name = name, IsA = function(_, class) return class == "ModuleScript" end}
            end
            parent[name] = child
            return child
        end,
    }
    local script = {Parent = clientRoot}
    local function wait(parent, name, timeout)
        assert(loaded, "client waited for a module before game.Loaded")
        assert(timeout == 10, "unexpected timeout")
        table.insert(waits, name)
        local child = if name == "ASCEND" then folder else {
            IsA = function(_, class)
                return class == "ModuleScript"
            end,
        }
        parent[name] = child
        return child
    end
    storage.WaitForChild = wait
    folder.WaitForChild = wait
    local game = {
        GetService = function(_, name)
            assert(name == "ReplicatedStorage")
            return storage
        end,
        IsLoaded = function()
            return loaded
        end,
        Loaded = {
            Wait = function()
                loaded = true
            end,
        },
    }
    local ok, err = pcall(boot, game, function(msg) table.insert(logs, msg) end, script)
    assert(ok, tostring(err))
    assert(loaded, "client skipped game.Loaded")
    assert(table.concat(waits, ",") == "ASCEND,Config,Lifecycle,Controllers,UI,Slice0UIState,Slice0UI,CombatController,AudioController,CutsceneController,FloorController,GateController,GearController,TutorialController,DrillController,EndingController,TeamController",
        table.concat(waits, ","))
    assert(#logs == 1 and string.find(logs[1], "[ASCEND] Client ready", 1, true))
end
"""

with tempfile.TemporaryDirectory() as temp:
    for side in ("server", "client"):
        source = (root / f"src/{side}/Bootstrap.{side}.luau").read_text()
        # Bind real module bodies to the mock instances, without a Roblox runtime.
        modules = []
        for name in ("Config", "Lifecycle"):
            body = (root / f"src/shared/{name}.luau").read_text()
            modules.append(f"local {name} = (function()\n{body}\nend)()")
        bindings = """
    local function require(module)
        local ascend = game:GetService("ReplicatedStorage").ASCEND
        assert(module, "missing module")
        if module == ascend.Config then return Config end
        if module == ascend.Lifecycle then return Lifecycle end
        if type(module) == "table" and (module.Name == "Slice0UI" or module.Name == "CombatController" or module.Name == "AudioController" or module.Name == "CutsceneController" or module.Name == "FloorController" or module.Name == "GateController" or module.Name == "GearController" or module.Name == "TutorialController" or module.Name == "DrillController" or module.Name == "EndingController" or module.Name == "TeamController") then
            return {
                new = function()
                    return {
                        init = function() end,
                        start = function() end,
                        setOnAction = function() end,
                    }
                end,
            }
        end
        error("unexpected module")
    end
"""
        script_text = "\n".join(modules) + "\n" + harness.replace(
            "-- BOOTSTRAP", bindings + source).replace("SIDE", side.title()).replace(
            "IS_CLIENT", "true" if side == "client" else "false")
        if side == "client":
            script_text += client_late_load
        script = Path(temp) / "boot.luau"
        script.write_text(script_text)
        subprocess.run(["luau", str(script)], check=True)
        print(side, "simulated boot checks passed")

# Exercise the staged server composition separately while live boot is gated.
subprocess.run([sys.executable, str(root / "tests/check_wiring.py")], check=True)
