"""Exercise the actual boot scripts in Luau with simulated Roblox instance arrival."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
harness = """
local function boot(game, print)
    -- BOOTSTRAP
end

for _, missing in {"none", "ASCEND", "Config", "Lifecycle", "invalid Config", "invalid Lifecycle"} do
    local storage, folder, logs, waits = {}, {}, {}, {}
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
    local game = {GetService = function(_, name)
        assert(name == "ReplicatedStorage")
        return storage
    end}
    local ok, err = pcall(boot, game, function(msg) table.insert(logs, msg) end)
    if missing == "none" then
        assert(ok, tostring(err))
        assert(table.concat(waits, ",") == "ASCEND,Config,Lifecycle")
        assert(#logs == 1 and string.find(logs[1], "[ASCEND] SIDE ready", 1, true))
    else
        local expected = string.gsub(missing, "^invalid ", "")
        assert(not ok and string.find(tostring(err), expected, 1, true), tostring(err))
        assert(#logs == 0, "failed boot printed ready")
    end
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
        local shared = game:GetService("ReplicatedStorage").ASCEND
        assert(module, "missing module")
        if module == shared.Config then return Config end
        if module == shared.Lifecycle then return Lifecycle end
        error("unexpected module")
    end
"""
        script = Path(temp) / "boot.luau"
        script.write_text("\n".join(modules) + "\n" + harness.replace(
            "-- BOOTSTRAP", bindings + source).replace("SIDE", side.title()))
        subprocess.run(["luau", str(script)], check=True)
        print(side, "simulated boot checks passed")
