--!strict
-- What a player sees of Limitless: the wave, the time and the kills where a floor has its name, the announcement of the next
-- wave, and the result afterwards. Controllers/Limitless holds the state. The words are proposals.
local Panel = {}

export type Rect = { x: number, y: number, w: number, h: number }
-- What the server writes on the player. `nextAt` is when the wave comes, while it is not here yet.
export type Status = { number: number, kind: string, nextAt: number?, kills: number, startedAt: number, isBreak: boolean?,
    -- Before the first wave, and how many attacks of the power are open: 0 before it is picked.
    isChoosing: boolean?, skills: number?, power: string?,
}
-- `key` is empty on a touch screen.
export type Attack = { name: string, line: string, key: string }
export type Summary = { runId: string, cleared: number, kills: number, seconds: number }
export type Layout = { chip: Rect, banner: Rect, hint: Rect, card: Rect, title: Rect, rows: { Rect }, again: Rect, close: Rect, shop: Rect, goOn: Rect }
export type Handle = {
    show: (chip: string, banner: string?, isSpecial: boolean) -> (),
    -- The two buttons between waves. `isReady`: the player wants to go on already.
    showBreak: (isReady: boolean) -> (),
    hideBreak: () -> (),
    hide: () -> (),
    -- About the attacks, below the announcement.
    showHint: (text: string?) -> (),
    showSummary: (summary: Summary) -> (),
    hideSummary: () -> (),
}

Panel.copy = table.freeze({ again = "Again", close = "Close", over = "Limitless", shop = "Shop", goOn = "Next wave", ready = "Ready" })

local GAP, EDGE, BUTTON, ROW, REST = 8, 8, 48, 26, 44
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
    local banner = { x = (width - bannerW) / 2, y = message.y + message.h + 4, w = bannerW, h = if height < 300 then 20 else 40 }
    local restW = math.min(width - EDGE * 2, 320)
    local restX, restY, one = (width - restW) / 2, math.max(EDGE, banner.y - 4 - REST), (restW - GAP) / 2
    return {
        chip = floor,
        banner = banner,
        hint = { x = banner.x, y = banner.y + banner.h + 1, w = bannerW, h = if height < 300 then 14 else 40 },
        shop = { x = restX, y = restY, w = one, h = REST },
        goOn = { x = restX + one + GAP, y = restY, w = one, h = REST },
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
    if status.isChoosing then
        return `Wave {status.number}`
    end
    return `Wave {status.number} · {Panel.clock(now - status.startedAt)} · {status.kills}`
end

-- Counts down to a wave, then names it for a moment. `cameAt` is when it was first seen in the arena.
function Panel.bannerText(status: Status, now: number, cameAt: number?): string?
    if status.isChoosing then
        -- Nothing is announced over the screen with the powers.
        return if (status.skills or 0) > 0 then "Waiting for your team" else nil
    end
    local name = if status.kind == "Boss" then `Boss wave {status.number}`
        elseif status.kind == "Elite" then `Elite wave {status.number}`
        else `Wave {status.number}`
    if status.isBreak and status.nextAt then
        local left = math.ceil(status.nextAt - now)
        return if left > 0 then `Shop open. {name} in {left}` else "Shop open. Waiting for your team"
    elseif status.nextAt then
        return `{name} in {math.max(1, math.ceil(status.nextAt - now))}`
    end
    return if cameAt and now - cameAt < SHOWN_SECONDS then name else nil
end

-- A new attack and how to use it, or between two waves the one that comes next. `every` is how many waves open one more.
function Panel.hintText(status: Status, attacks: { Attack }, every: number, isFresh: boolean): string?
    local open = status.skills or 0
    local attack = attacks[open]
    if not attack then
        return nil
    elseif isFresh then
        local key = if attack.key == "" then "" else ` [{attack.key}]`
        return `{if open == 1 then "Your attack" else "New attack"}: {attack.name}{key}\n{attack.line}`
    end
    local after = attacks[open + 1]
    return if after and status.nextAt then `Next attack after wave {open * every}: {after.name}` else nil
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

function Panel.new(playerGui: Instance, actions: { again: () -> (), close: () -> (), shop: () -> (), goOn: () -> () }): Handle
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
    local hint = label(hud, "Hint", 15, "ivory", false)
    hint.TextXAlignment, hint.TextYAlignment = Enum.TextXAlignment.Center, Enum.TextYAlignment.Top
    hint.TextWrapped, hint.Visible = true, false
    Theme.liftLabel(hint)

    local shop = button(hud, "Shop", Panel.copy.shop, "violet", actions.shop)
    local goOn = button(hud, "NextWave", Panel.copy.goOn, nil, actions.goOn)
    shop.Visible, goOn.Visible = false, false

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

    local hintNow: string? = nil
    local function drawHint()
        -- A very low screen has room for the first line.
        local isLow = hint.Size.Y.Offset < 40
        hint.Visible = hintNow ~= nil
        hint.Text = if not hintNow then "" elseif isLow then string.split(hintNow, "\n")[1] else hintNow
    end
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
        Theme.resizeLabel(banner, if layout.banner.h < 40 then 18 else 28, true)
        put(hint, layout.hint)
        Theme.resizeLabel(hint, if layout.hint.h < 40 then 11 else 15, false)
        drawHint()
        put(card, layout.card)
        put(title, layout.title)
        for index, row in rows do
            put(row, layout.rows[index])
        end
        put(shop, layout.shop)
        put(goOn, layout.goOn)
        put(again, layout.again)
        put(close, layout.close)
    end
    place()
    hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)

    local function focus(inputName: string)
        local selected = GuiService.SelectedObject
        if not string.find(inputName, "Gamepad", 1, true) then
            if selected == again or selected == close or selected == shop or selected == goOn then
                GuiService.SelectedObject = nil
            end
        elseif card.Visible then
            if selected ~= close then GuiService.SelectedObject = again end
        elseif shop.Visible and selected ~= goOn then
            GuiService.SelectedObject = shop
        end
    end
    UserInputService.LastInputTypeChanged:Connect(function(input)
        focus(input.Name)
    end)
    UserInputService.InputBegan:Connect(function(input, processed)
        if not processed and card.Visible and input.KeyCode == Enum.KeyCode.ButtonB then
            actions.close()
        end
    end)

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
        showBreak = function(isReady)
            local opening = not shop.Visible
            shop.Visible, goOn.Visible = true, true
            if opening then focus(UserInputService:GetLastInputType().Name) end
            goOn.Text = if isReady then Panel.copy.ready else Panel.copy.goOn
        end,
        hideBreak = function()
            local selected = GuiService.SelectedObject
            if selected == shop or selected == goOn then
                GuiService.SelectedObject = nil
            end
            shop.Visible, goOn.Visible = false, false
        end,
        hide = function()
            chip.Visible, banner.Visible = false, false
            hintNow = nil
            drawHint()
        end,
        showHint = function(text)
            if hintNow ~= text then
                hintNow = text
                drawHint()
            end
        end,
        showSummary = function(summary)
            place()
            for index, text in Panel.summaryRows(summary) do
                rows[index].Text = text
            end
            card.Visible = true
            focus(UserInputService:GetLastInputType().Name)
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
