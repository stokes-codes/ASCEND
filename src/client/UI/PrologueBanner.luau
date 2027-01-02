--!strict
-- Pre-Lobby Prologue banner & Skip Tutorial button (strictly unlocked AFTER rolling powers).
-- Matches Slice0UITheme dark-ink palette (obsidian / charcoal / slate / ivory / ember).
-- Zero deprecated gold/yellow hex literals. DisplayOrder 38 stays below CutsceneOverlay (40).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

export type Handle = {
    show: (stepText: string, canSkip: boolean) -> (),
    hide: () -> (),
    isOpen: () -> boolean,
    playTransition: (onMidpoint: () -> (), onComplete: (() -> ())?) -> (),
    destroy: () -> (),
}

local OBSIDIAN = Color3.fromRGB(14, 11, 22)
local CHARCOAL = Color3.fromRGB(20, 16, 30)
local SLATE = Color3.fromRGB(92, 82, 120)
local LIFTED = Color3.fromRGB(38, 32, 56)
local IVORY = Color3.fromRGB(240, 234, 220)
local MUTED = Color3.fromRGB(164, 158, 172)
local EMBER = Color3.fromRGB(240, 110, 46)
local VEIL_TOP = Color3.fromRGB(10, 6, 20)
local VEIL_BOTTOM = Color3.fromRGB(28, 16, 48)
local LILAC = Color3.fromRGB(196, 178, 224)

local function corner(parent: GuiObject, radius: number)
    local ui = Instance.new("UICorner")
    ui.CornerRadius = UDim.new(0, radius)
    ui.Parent = parent
end

local function new(playerGui: Instance, onSkip: () -> ()): Handle
    local gui = Instance.new("ScreenGui")
    gui.Name = "ASCENDPrologue"
    gui.DisplayOrder = 38
    gui.IgnoreGuiInset = false
    gui.ResetOnSpawn = false
    gui.Enabled = false
    gui.Parent = playerGui

    local tag = Instance.new("Frame")
    tag.Name = "PrologueTag"
    tag.AnchorPoint = Vector2.new(0, 0)
    tag.Position = UDim2.fromOffset(14, 14)
    tag.Size = UDim2.fromOffset(330, 34)
    tag.BackgroundColor3 = OBSIDIAN
    tag.BackgroundTransparency = 0.14
    tag.BorderSizePixel = 0
    corner(tag, 8)
    local tagStroke = Instance.new("UIStroke")
    tagStroke.Color = SLATE
    tagStroke.Thickness = 1.2
    tagStroke.Transparency = 0.3
    tagStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    tagStroke.Parent = tag
    tag.Parent = gui

    local accent = Instance.new("Frame")
    accent.Name = "Accent"
    accent.Size = UDim2.new(0, 4, 1, -10)
    accent.Position = UDim2.fromOffset(6, 5)
    accent.BackgroundColor3 = EMBER
    accent.BorderSizePixel = 0
    corner(accent, 2)
    accent.Parent = tag

    local label = Instance.new("TextLabel")
    label.Name = "StepText"
    label.BackgroundTransparency = 1
    label.Size = UDim2.new(1, -24, 1, 0)
    label.Position = UDim2.fromOffset(18, 0)
    label.Font = Enum.Font.GothamBold
    label.TextColor3 = IVORY
    label.TextSize = 13
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextTruncate = Enum.TextTruncate.AtEnd
    label.Text = ""
    label.Parent = tag

    -- Positioned bottom-right, strictly hidden until PrologueStage == "Tutorial" (after power roll).
    local skip = Instance.new("TextButton")
    skip.Name = "SkipTutorial"
    skip.AnchorPoint = Vector2.new(1, 1)
    skip.Position = UDim2.new(1, -18, 1, -76)
    skip.Size = UDim2.fromOffset(196, 38)
    skip.BackgroundColor3 = CHARCOAL
    skip.BorderSizePixel = 0
    skip.AutoButtonColor = false
    skip.Selectable = true
    skip.Font = Enum.Font.GothamBold
    skip.Text = "Skip Tutorial → Lobby"
    skip.TextColor3 = IVORY
    skip.TextSize = 13
    skip.Visible = false
    corner(skip, 8)
    local skipAccent = Instance.new("Frame")
    skipAccent.Name = "Accent"
    skipAccent.AnchorPoint = Vector2.new(0, 0.5)
    skipAccent.Position = UDim2.new(0, 5, 0.5, 0)
    skipAccent.Size = UDim2.new(0, 3, 0.56, 0)
    skipAccent.BackgroundColor3 = EMBER
    skipAccent.BorderSizePixel = 0
    corner(skipAccent, 2)
    skipAccent.Parent = skip
    local stroke = Instance.new("UIStroke")
    stroke.Color = SLATE
    stroke.Thickness = 1.2
    stroke.Transparency = 0.28
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Parent = skip
    skip.Parent = gui

    skip.MouseEnter:Connect(function()
        skip.BackgroundColor3 = LIFTED
    end)
    skip.MouseLeave:Connect(function()
        skip.BackgroundColor3 = CHARCOAL
    end)
    skip.SelectionGained:Connect(function()
        skip.BackgroundColor3 = LIFTED
        stroke.Color = MUTED
    end)
    skip.SelectionLost:Connect(function()
        skip.BackgroundColor3 = CHARCOAL
        stroke.Color = SLATE
    end)
    skip.Activated:Connect(onSkip)

    -- Separate ScreenGui so hiding the banner never cancels the Lobby fade transition.
    local transitionGui = Instance.new("ScreenGui")
    transitionGui.Name = "ASCENDPrologueTransition"
    transitionGui.DisplayOrder = 110
    transitionGui.IgnoreGuiInset = true
    transitionGui.ResetOnSpawn = false
    transitionGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    transitionGui.Enabled = false
    transitionGui.Parent = playerGui

    local veil = Instance.new("Frame")
    veil.Name = "Veil"
    veil.Size = UDim2.fromScale(1, 1)
    veil.BackgroundColor3 = VEIL_TOP
    veil.BackgroundTransparency = 1
    veil.BorderSizePixel = 0
    veil.Active = false
    veil.ZIndex = 1
    local gradient = Instance.new("UIGradient")
    gradient.Rotation = 90
    gradient.Color = ColorSequence.new(VEIL_TOP, VEIL_BOTTOM)
    gradient.Parent = veil
    veil.Parent = transitionGui

    local tTitle = Instance.new("TextLabel")
    tTitle.Name = "Title"
    tTitle.AnchorPoint = Vector2.new(0.5, 0.5)
    tTitle.Position = UDim2.fromScale(0.5, 0.46)
    tTitle.Size = UDim2.fromOffset(480, 38)
    tTitle.BackgroundTransparency = 1
    tTitle.Font = Enum.Font.GothamBold
    tTitle.Text = "ENTERING THE LOBBY"
    tTitle.TextColor3 = IVORY
    tTitle.TextSize = 26
    tTitle.TextTransparency = 1
    tTitle.ZIndex = 2
    tTitle.Parent = veil

    local tBar = Instance.new("Frame")
    tBar.Name = "AccentBar"
    tBar.AnchorPoint = Vector2.new(0.5, 0.5)
    tBar.Position = UDim2.fromScale(0.5, 0.50)
    tBar.Size = UDim2.fromOffset(180, 2)
    tBar.BackgroundColor3 = EMBER
    tBar.BackgroundTransparency = 1
    tBar.BorderSizePixel = 0
    tBar.ZIndex = 2
    tBar.Parent = veil

    local tSub = Instance.new("TextLabel")
    tSub.Name = "Subtitle"
    tSub.AnchorPoint = Vector2.new(0.5, 0.5)
    tSub.Position = UDim2.fromScale(0.5, 0.535)
    tSub.Size = UDim2.fromOffset(420, 24)
    tSub.BackgroundTransparency = 1
    tSub.Font = Enum.Font.GothamMedium
    tSub.Text = "Returning to the Cliffside Bastion"
    tSub.TextColor3 = LILAC
    tSub.TextSize = 14
    tSub.TextTransparency = 1
    tSub.ZIndex = 2
    tSub.Parent = veil

    local transitionRunning = false
    local function playTransition(onMidpoint: () -> (), onComplete: (() -> ())?)
        if transitionRunning then
            return
        end
        transitionRunning = true
        local reduced = GuiService.ReducedMotionEnabled
        local fadeIn = if reduced then 0.14 else 0.35
        local fadeOut = if reduced then 0.14 else 0.45

        veil.BackgroundTransparency = 1
        tTitle.TextTransparency = 1
        tBar.BackgroundTransparency = 1
        tSub.TextTransparency = 1
        veil.Active = true
        transitionGui.Enabled = true

        local inInfo = TweenInfo.new(fadeIn, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        TweenService:Create(veil, inInfo, { BackgroundTransparency = 0 }):Play()
        TweenService:Create(tTitle, inInfo, { TextTransparency = 0 }):Play()
        TweenService:Create(tBar, inInfo, { BackgroundTransparency = 0 }):Play()
        TweenService:Create(tSub, inInfo, { TextTransparency = 0 }):Play()

        task.spawn(function()
            task.wait(fadeIn)
            pcall(onMidpoint)
            local holdStart = os.clock()
            local player = Players.LocalPlayer
            while os.clock() - holdStart < 2.5 do
                local elapsed = os.clock() - holdStart
                local char = player.Character
                local inLobby = player:GetAttribute("Room") == "Lobby"
                local hasBody = char ~= nil and char:FindFirstChild("HumanoidRootPart") ~= nil
                if elapsed >= 0.35 and inLobby and hasBody then
                    break
                end
                task.wait(0.05)
            end
            local outInfo = TweenInfo.new(fadeOut, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            TweenService:Create(veil, outInfo, { BackgroundTransparency = 1 }):Play()
            TweenService:Create(tTitle, outInfo, { TextTransparency = 1 }):Play()
            TweenService:Create(tBar, outInfo, { BackgroundTransparency = 1 }):Play()
            TweenService:Create(tSub, outInfo, { TextTransparency = 1 }):Play()
            task.wait(fadeOut)
            veil.Active = false
            transitionGui.Enabled = false
            transitionRunning = false
            if onComplete then
                onComplete()
            end
        end)
    end

    return {
        show = function(stepText: string, canSkip: boolean)
            local yOffset = if Players.LocalPlayer:GetAttribute("BoonActive") ~= nil then 74 else 14
            tag.Position = UDim2.fromOffset(14, yOffset)
            label.Text = stepText
            skip.Visible = canSkip
            gui.Enabled = true
        end,
        hide = function()
            skip.Visible = false
            gui.Enabled = false
        end,
        isOpen = function(): boolean
            return gui.Enabled
        end,
        playTransition = playTransition,
        destroy = function()
            gui:Destroy()
            transitionGui:Destroy()
        end,
    }
end

return table.freeze({ new = new })
