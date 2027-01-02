--!strict
-- Pre-Lobby Prologue banner & Skip Tutorial button (strictly unlocked AFTER rolling powers).
-- Matches Slice0UITheme dark-ink palette (obsidian / charcoal / slate / ivory / ember).
-- Zero deprecated gold/yellow hex literals. DisplayOrder 38 stays below CutsceneOverlay (40).

export type Handle = {
    show: (stepText: string, canSkip: boolean) -> (),
    hide: () -> (),
    isOpen: () -> boolean,
    destroy: () -> (),
}

local OBSIDIAN = Color3.fromRGB(12, 10, 16)
local CHARCOAL = Color3.fromRGB(23, 20, 29)
local SLATE = Color3.fromRGB(46, 41, 56)
local LIFTED = Color3.fromRGB(68, 61, 82)
local IVORY = Color3.fromRGB(240, 234, 220)
local MUTED = Color3.fromRGB(164, 158, 172)
local EMBER = Color3.fromRGB(240, 110, 46)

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
    tag.AnchorPoint = Vector2.new(0.5, 0)
    tag.Position = UDim2.new(0.5, 0, 0, 14)
    tag.Size = UDim2.fromOffset(390, 34)
    tag.BackgroundColor3 = OBSIDIAN
    tag.BackgroundTransparency = 0.14
    tag.BorderSizePixel = 0
    corner(tag, 6)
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
    corner(skip, 6)
    local stroke = Instance.new("UIStroke")
    stroke.Color = SLATE
    stroke.Thickness = 1.5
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

    return {
        show = function(stepText: string, canSkip: boolean)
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
        destroy = function()
            gui:Destroy()
        end,
    }
end

return table.freeze({ new = new })
