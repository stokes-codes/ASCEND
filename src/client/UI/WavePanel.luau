--!strict
-- What a player sees of Limitless: the wave, the time and the kills where a floor has its name, the announcement of the next
-- wave, and the result afterwards. Controllers/Limitless holds the state. The words are proposals.
local Panel = {}

export type Rect = { x: number, y: number, w: number, h: number }
-- What the server writes on the player. `nextAt` is when the wave comes, while it is not here yet.
export type Status = { number: number, kind: string, nextAt: number?, kills: number, startedAt: number }
export type Summary = { runId: string, cleared: number, kills: number, seconds: number }
export type Layout = { chip: Rect, banner: Rect, card: Rect, title: Rect, rows: { Rect }, again: Rect, close: Rect }
export type Handle = {
    show: (chip: string, banner: string?, isSpecial: boolean) -> (),
    hide: () -> (),
    showSummary: (summary: Summary) -> (),
    hideSummary: () -> (),
}

Panel.copy = table.freeze({ again = "Again", close = "Close", over = "Limitless" })

local GAP, EDGE, BUTTON, ROW = 8, 8, 48, 26
-- How long the name of a wave stays after it came.
local SHOWN_SECONDS = 1.6

-- `floor` and `message` are the places of the floor's name and of the short messages under the boss bar.
function Panel.measure(floor: Rect, message: Rect, width: number, height: number): Layout
    local w = math.min(width - EDGE * 2, 400)
    local pad, inner = 14, w - 28
    local rowsY = 10 + 30 + 6
    local buttonY = rowsY + 3 * ROW + 10
    local h = buttonY + BUTTON + 14
    local half = (inner - GAP) / 2
    local rows: { Rect } = {}
    for index = 1, 3 do
        rows[index] = { x = pad, y = rowsY + (index - 1) * ROW, w = inner, h = ROW }
    end
    local bannerW = math.min(width - EDGE * 2, 420)
    return {
        chip = floor,
        banner = { x = (width - bannerW) / 2, y = message.y + message.h + 4, w = bannerW, h = if height < 300 then 26 else 40 },
        card = { x = (width - w) / 2, y = (height - h) / 2, w = w, h = h },
        title = { x = pad, y = 10, w = inner, h = 30 },
        rows = rows,
        again = { x = pad, y = buttonY, w = half, h = BUTTON },
        close = { x = pad + half + GAP, y = buttonY, w = half, h = BUTTON },
    }
end

function Panel.clock(seconds: number): string
    local whole = math.max(0, math.floor(seconds))
    return string.format("%d:%02d", whole // 60, whole % 60)
end

function Panel.chipText(status: Status, now: number): string
    return `Wave {status.number} · {Panel.clock(now - status.startedAt)} · {status.kills}`
end

-- Counts down to a wave, then names it for a moment. `cameAt` is when it was first seen in the arena.
function Panel.bannerText(status: Status, now: number, cameAt: number?): string?
    local name = if status.kind == "Boss" then `Boss wave {status.number}`
        elseif status.kind == "Elite" then `Elite wave {status.number}`
        else `Wave {status.number}`
    if status.nextAt then
        return `{name} in {math.max(1, math.ceil(status.nextAt - now))}`
    end
    return if cameAt and now - cameAt < SHOWN_SECONDS then name else nil
end

-- The server writes "run|waves cleared|kills|seconds".
function Panel.parse(text: any): Summary?
    if type(text) ~= "string" then
        return nil
    end
    local runId, cleared, kills, seconds = string.match(text, "^([^|]+)|(%d+)|(%d+)|(%d+)$")
    if not runId then
        return nil
    end
    return { runId = runId, cleared = tonumber(cleared) or 0, kills = tonumber(kills) or 0, seconds = tonumber(seconds) or 0 }
end

function Panel.summaryRows(summary: Summary): { string }
    return {
        `Waves cleared: {summary.cleared}`,
        `Enemies defeated: {summary.kills}`,
        `Time survived: {Panel.clock(summary.seconds)}`,
    }
end

function Panel.new(playerGui: Instance, actions: { again: () -> (), close: () -> () }): Handle
    local GuiService = game:GetService("GuiService")
    local UserInputService = game:GetService("UserInputService")
    local Settings = require(script.Parent.Settings)
    local Theme = require(script.Parent.Slice0UITheme)

    local function screen(name: string, order: number): ScreenGui
        local gui = Instance.new("ScreenGui")
        gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = name, false, order
        gui.Parent = playerGui
        return gui
    end
    local hud = screen("ASCENDWaves", -1)
    local over = screen("ASCENDWaveResult", 40)
    local function put(item: GuiObject, rect: Rect)
        item.Position, item.Size = UDim2.fromOffset(rect.x, rect.y), UDim2.fromOffset(rect.w, rect.h)
    end
    local function label(parent: Instance, name: string, size: number, color: string, title: boolean): TextLabel
        local made = Instance.new("TextLabel")
        made.Name, made.Text = name, ""
        Theme.styleLabel(made, size, color, title)
        made.Parent = parent
        return made
    end
    local function button(parent: Instance, name: string, copy: string, accent: string?, onPress: () -> ()): TextButton
        local made = Instance.new("TextButton")
        made.Name, made.Text, made.Selectable = name, copy, true
        Theme.styleButton(made, accent)
        made.Parent = parent
        made.Activated:Connect(function()
            onPress()
        end)
        return made
    end

    local chip = Instance.new("Frame")
    chip.Name, chip.Visible = "Wave", false
    chip.Parent = hud
    Theme.styleGlassPill(chip)
    local chipText = label(chip, "Text", 18, "ivory", true)
    Theme.liftLabel(chipText)
    chipText.Size, chipText.TextXAlignment = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center
    local banner = label(hud, "Banner", 28, "ivory", true)
    banner.TextXAlignment, banner.Visible = Enum.TextXAlignment.Center, false
    Theme.liftLabel(banner)

    local card = Instance.new("Frame")
    card.Name, card.Visible, card.SelectionGroup = "Card", false, true
    card.Parent = over
    Theme.stylePanel(card)
    local title = label(card, "Title", 26, "ivory", true)
    title.Text, title.TextXAlignment = Panel.copy.over, Enum.TextXAlignment.Center
    local rows: { TextLabel } = {}
    for index = 1, 3 do
        rows[index] = label(card, "Row" .. index, 16, "ivory", false)
        rows[index].TextXAlignment = Enum.TextXAlignment.Center
    end
    local again = button(card, "Again", Panel.copy.again, "violet", actions.again)
    local close = button(card, "Close", Panel.copy.close, nil, actions.close)

    local function place()
        local width, height = hud.AbsoluteSize.X, hud.AbsoluteSize.Y
        if width <= 1 or height <= 1 then
            return
        end
        local layout = Panel.measure(
            Theme.sanctuaryHud(width, height, Settings.scale()).floor, Theme.bossRows(width, height).message, width, height
        )
        put(chip, layout.chip)
        put(banner, layout.banner)
        put(card, layout.card)
        put(title, layout.title)
        for index, row in rows do
            put(row, layout.rows[index])
        end
        put(again, layout.again)
        put(close, layout.close)
    end
    place()
    hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)

    return {
        show = function(text, announced, isSpecial)
            chipText.Text = text
            chip.Visible = true
            banner.Visible = announced ~= nil
            if announced then
                banner.Text = announced
                banner.TextColor3 = assert(Theme.color(if isSpecial then "ember" else "ivory"), "banner")
            end
        end,
        hide = function()
            chip.Visible, banner.Visible = false, false
        end,
        showSummary = function(summary)
            place()
            for index, text in Panel.summaryRows(summary) do
                rows[index].Text = text
            end
            card.Visible = true
            if string.find(UserInputService:GetLastInputType().Name, "Gamepad", 1, true) then
                GuiService.SelectedObject = again
            end
        end,
        hideSummary = function()
            local selected = GuiService.SelectedObject
            if selected and selected:IsDescendantOf(card) then
                GuiService.SelectedObject = nil
            end
            card.Visible = false
        end,
    }
end

return table.freeze(Panel)
