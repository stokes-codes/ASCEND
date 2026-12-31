--!strict
-- An enemy gives an order: Stand still or Keep moving. The words, a sign and a bar that runs out, over the middle of the
-- screen, because the floor shows nothing. The two differ in word, sign and color, so color alone never decides.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local DISPLAY_ORDER = 3
local LEAVES = 0.45
type Look = { word: string, sign: string, color: Color3 }
local LOOKS: { [string]: Look } = {
    Still = { word = "Stand still", sign = "■", color = Color3.fromRGB(255, 96, 96) },
    Move = { word = "Keep moving", sign = "▶▶", color = Color3.fromRGB(110, 240, 200) },
}
table.freeze(LOOKS)

type Shown = { gui: ScreenGui, bar: Frame, word: TextLabel, link: RBXScriptConnection }
local shown: Shown? = nil

local function addLabel(parent: Instance, text: string, color: Color3, size: UDim2, position: UDim2): TextLabel
    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Size = size
    label.Position = position
    label.Font = Enum.Font.BuilderSansExtraBold
    label.Text = text
    label.TextColor3 = color
    label.TextScaled = true
    label.TextStrokeColor3 = Color3.fromRGB(12, 8, 20)
    label.TextStrokeTransparency = 0.1
    label.Parent = parent
    return label
end

local function hide()
    local last = shown
    if last then
        shown = nil
        last.link:Disconnect()
        last.gui:Destroy()
    end
end

-- `rule` is "Still" or "Move", `endsAt` a time of `clock` at which it counts.
local function show(rule: string, seconds: number, endsAt: number, clock: () -> number)
    local look = LOOKS[rule]
    local player = Players.LocalPlayer
    local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
    if not look or not playerGui then
        return
    end
    hide()
    local gui = Instance.new("ScreenGui")
    gui.Name = "ASCENDDecree"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = DISPLAY_ORDER
    local box = Instance.new("Frame")
    box.AnchorPoint = Vector2.new(0.5, 0.5)
    box.Position = UDim2.fromScale(0.5, 0.27)
    box.Size = UDim2.fromScale(0.44, 0.13)
    box.BackgroundTransparency = 1
    box.Parent = gui
    local limit = Instance.new("UISizeConstraint")
    limit.MaxSize = Vector2.new(620, 120)
    limit.Parent = box
    addLabel(box, look.sign, look.color, UDim2.fromScale(0.16, 0.7), UDim2.fromScale(0, 0))
    local word = addLabel(box, look.word, look.color, UDim2.fromScale(0.68, 0.7), UDim2.fromScale(0.16, 0))
    addLabel(box, look.sign, look.color, UDim2.fromScale(0.16, 0.7), UDim2.fromScale(0.84, 0))
    local track = Instance.new("Frame")
    track.AnchorPoint = Vector2.new(0.5, 0)
    track.Position = UDim2.fromScale(0.5, 0.8)
    track.Size = UDim2.new(1, 0, 0, 8)
    track.BorderSizePixel = 0
    track.BackgroundColor3 = Color3.fromRGB(12, 8, 20)
    track.BackgroundTransparency = 0.35
    track.Parent = box
    -- Shrinks towards the middle, where the eyes are.
    local bar = Instance.new("Frame")
    bar.AnchorPoint = Vector2.new(0.5, 0)
    bar.Position = UDim2.fromScale(0.5, 0)
    bar.Size = UDim2.fromScale(1, 1)
    bar.BorderSizePixel = 0
    bar.BackgroundColor3 = look.color
    bar.Parent = track
    gui.Parent = playerGui
    if not GuiService.ReducedMotionEnabled then
        local scale = Instance.new("UIScale")
        scale.Scale = 1.35
        scale.Parent = box
        TweenService:Create(scale, TweenInfo.new(0.16, Enum.EasingStyle.Back), { Scale = 1 }):Play()
    end
    local link = RunService.PreRender:Connect(function()
        local left = endsAt - clock()
        bar.Size = UDim2.fromScale(math.clamp(left / seconds, 0, 1), 1)
        if left < -LEAVES then
            hide()
        end
    end)
    shown = { gui = gui, bar = bar, word = word, link = link }
end

return table.freeze({ show = show, hide = hide })
