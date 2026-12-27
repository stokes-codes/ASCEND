--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local shared = assert(ReplicatedStorage:WaitForChild("ASCEND", 10), "Missing ReplicatedStorage.ASCEND")

local function getModule(name: string): ModuleScript
    local child = shared:WaitForChild(name, 10)
    assert(child and child:IsA("ModuleScript"), "Missing or invalid ASCEND." .. name)
    return child
end

local Config = require(getModule("Config"))
local Lifecycle = require(getModule("Lifecycle"))

-- Register input and UI controllers here when available.
Lifecycle.boot({})
print(("[ASCEND] Client ready: %s"):format(Config.GameName))
