--!strict
-- Draws the player's own character towards a place on the floor, slower than it walks. Only this screen moves it, like the
-- dodge. The server asks nothing but where the player stands when the attack lands.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

-- Nearer than this it lets go, and it never pulls anybody closer than this to a wall.
local MIDDLE, WALL = 0.6, 1.6
-- A stall must not throw the player.
local LONGEST = 0.1

local function pull(center: Vector3, radius: number, speed: number, seconds: number)
    local character = Players.LocalPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not character or not root or not humanoid or humanoid.Health <= 0 or root.Anchored then
        return
    end
    local way = (center - root.Position) * Vector3.new(1, 0, 1)
    local far = way.Magnitude
    if far < MIDDLE or far > radius then
        return
    end
    local step = math.min(speed * math.min(seconds, LONGEST), far)
    local ignore = RaycastParams.new()
    ignore.FilterType = Enum.RaycastFilterType.Exclude
    ignore.FilterDescendantsInstances = { character, Workspace:FindFirstChild("Enemies") :: Instance }
    ignore.RespectCanCollide = true
    if not Workspace:Raycast(root.Position, way.Unit * (step + WALL), ignore) then
        root.CFrame += way.Unit * step
    end
end

return table.freeze({ pull = pull })
