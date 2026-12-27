--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local shared = ReplicatedStorage:WaitForChild("ASCEND")
local Config = require(shared:WaitForChild("Config") :: ModuleScript)
print(("[ASCEND] Client ready: %s"):format(Config.GameName))
