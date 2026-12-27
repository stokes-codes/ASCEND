--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local shared = assert(ReplicatedStorage:WaitForChild("ASCEND", 10), "Missing ReplicatedStorage.ASCEND")

local function waitForModule(name: string)
    local child = shared:WaitForChild(name, 10)
    assert(child and child:IsA("ModuleScript"), "Missing or invalid ASCEND." .. name)
end

-- Keep replication waits separate so Studio can resolve both require paths.
waitForModule("Config")
waitForModule("Lifecycle")
local Config = require(ReplicatedStorage.ASCEND.Config)
local Lifecycle = require(ReplicatedStorage.ASCEND.Lifecycle)

-- Add services here as their implementations land, dependencies first.
Lifecycle.boot({})
print(("[ASCEND] Server ready: %s | Prototype: %d floors"):format(Config.GameName, Config.PrototypeFloors))
