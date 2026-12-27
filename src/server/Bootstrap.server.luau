--!strict
local shared = game:GetService("ReplicatedStorage").ASCEND
local Config = require(shared.Config)
local Lifecycle = require(shared.Lifecycle)

-- Add services here as their implementations land, dependencies first.
Lifecycle.boot({})
print(("[ASCEND] Server ready: %s | Prototype: %d floors"):format(Config.GameName, Config.PrototypeFloors))
