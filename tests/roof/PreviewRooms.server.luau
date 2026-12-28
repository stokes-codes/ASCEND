-- Isolated Studio place only. No gameplay or production remotes.
if not game:GetService("RunService"):IsStudio() then return end
local players = game:GetService("Players")
local rooms = require(script.Parent.ServerArt.WorldBuilder)
local tower = Instance.new("Folder")
tower.Name = "Tower"
local pad = rooms.createSanctuary(Vector3.new(0, 100, 0), tower)
local origin = Vector3.new(0, 100, -150)
local arena = rooms.createArena(origin, tower)
tower.Parent = workspace

local function enter(player: Player)
    player.RespawnLocation = pad
    local function spawnAtPad(character: Model)
        if character:WaitForChild("HumanoidRootPart", 10) then
            character:PivotTo(CFrame.new(0, 104, 10))
        end
    end
    player.CharacterAdded:Connect(spawnAtPad)
    player.CharacterRemoving:Connect(function()
        arena.model:Destroy()
        arena = rooms.createArena(origin, tower)
    end)
    if player.Character then task.spawn(spawnAtPad, player.Character) end
end
players.PlayerAdded:Connect(enter)
for _, player in players:GetPlayers() do enter(player) end
