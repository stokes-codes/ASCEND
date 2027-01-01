--!strict
-- Covers the screen while Roblox takes a player from one place of the game to another, and there until the run begins.
-- In a file that is not published there is one place and this never shows.
local Theme = require("./Slice0UITheme")

local Screen = {}

export type State = {
    -- Which place this is, the room the player stands in, and where they are being taken.
    place: string?, room: string?, crossing: string?,
    -- `isOver`: the waves are over, and the way home begins in a moment.
    isPlaying: boolean?, isOver: boolean?, hasFailed: boolean?,
    -- While a team gathers.
    count: number?, size: number?,
}
export type Words = { title: string, line: string }
export type Handle = { show: (words: Words?) -> () }

local NAMES: { [string]: string } = { Lobby = "Lobby", Tower = "The Forsaken Tower", Limitless = "Limitless" }
-- Under the curtain of somebody who just joined, over everything else.
local ORDER = 119
local FADE = 0.3

function Screen.words(state: State): Words?
    local place, crossing = state.place, state.crossing
    if crossing and NAMES[crossing] then
        return { title = NAMES[crossing], line = if crossing == "Lobby" then "On your way back" else "On your way" }
    elseif state.hasFailed then
        return { title = NAMES.Lobby, line = "Roblox could not open the way. Try again." }
    elseif (place == "Tower" or place == "Limitless") and state.room == "Lobby" and not state.isPlaying then
        if state.isOver then
            return { title = NAMES.Lobby, line = "On your way back" }
        end
        local count, size = state.count, state.size
        return { title = NAMES[place], line = if count and size and size > 1 then `{count} of {size} players here` else "Getting ready" }
    end
    return nil
end

function Screen.new(playerGui: Instance): Handle
    local TweenService = game:GetService("TweenService")
    local gui = Instance.new("ScreenGui")
    gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "ASCENDTravel", true, false, ORDER, false
    local sheet = Instance.new("CanvasGroup")
    sheet.Name, sheet.Size, sheet.BorderSizePixel = "Sheet", UDim2.fromScale(1, 1), 0
    sheet.BackgroundColor3, sheet.GroupTransparency = Color3.fromRGB(14, 9, 24), 1
    -- Nothing behind it can be pressed.
    sheet.Active = true
    sheet.Parent = gui
    local function word(name: string, size: number, color: string, isTitle: boolean, y: number, height: number): TextLabel
        local label = Instance.new("TextLabel")
        label.Name, label.BackgroundTransparency, label.Text = name, 1, ""
        Theme.styleLabel(label, size, color, isTitle)
        label.TextXAlignment, label.TextWrapped = Enum.TextXAlignment.Center, true
        label.AnchorPoint, label.Position, label.Size = Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, y), UDim2.new(1, -32, 0, height)
        label.Parent = sheet
        return label
    end
    local title, line = word("Title", 44, "ivory", true, -22, 104), word("Line", 18, "silver", false, 52, 44)
    gui.Parent = playerGui
    local isShown = false
    return {
        show = function(words)
            if words then
                title.Text, line.Text = words.title, words.line
            end
            if (words ~= nil) == isShown then
                return
            end
            isShown = words ~= nil
            gui.Enabled = true
            local fade = TweenService:Create(sheet, TweenInfo.new(FADE), { GroupTransparency = if isShown then 0 else 1 })
            fade.Completed:Once(function()
                gui.Enabled = isShown
            end)
            fade:Play()
        end,
    }
end

return table.freeze(Screen)
