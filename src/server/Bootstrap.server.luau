--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local shared = ReplicatedStorage:WaitForChild("ASCEND")
local Config = require(shared:WaitForChild("Config") :: ModuleScript)
print(("[ASCEND] Server ready: %s | Prototype: %d floors"):format(Config.GameName, Config.PrototypeFloors))
