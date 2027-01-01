--!strict
-- The glow on somebody who just got up again. It fades with the seconds in which nothing hurts them (`SafeUntil`).
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GLOW = Color3.fromRGB(255, 214, 110)

local function show(player: Player)
    local endsAt, character = player:GetAttribute("SafeUntil"), player.Character
    local left = if type(endsAt) == "number" then endsAt - Workspace:GetServerTimeNow() else 0
    if left <= 0 or not character then
        return
    end
    local glow = Instance.new("Highlight")
    glow.Name = "ASCENDSafe"
    glow.FillColor = GLOW
    glow.FillTransparency = 0.45
    glow.OutlineColor = GLOW
    glow.DepthMode = Enum.HighlightDepthMode.Occluded
    glow.Parent = character
    TweenService:Create(glow, TweenInfo.new(left, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
        FillTransparency = 1, OutlineTransparency = 1,
    }):Play()
    -- Also when the body is gone by then.
    task.delay(left, function()
        glow:Destroy()
    end)
end

local function start()
    local function watch(player: Player)
        player:GetAttributeChangedSignal("SafeUntil"):Connect(function()
            show(player)
        end)
    end
    Players.PlayerAdded:Connect(watch)
    for _, player in Players:GetPlayers() do
        watch(player)
    end
end

return table.freeze({ start = start })
