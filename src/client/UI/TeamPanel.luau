--!strict
-- Everything a team sees outside the mode screen: who still has to come while that is closed, the health of the others, and the
-- card after a fall. TeamController holds the state. The words are proposals.
local UIState = require("./Slice0UIState")

local Panel = {}

export type Rect = { x: number, y: number, w: number, h: number }
export type Card = { panel: Rect, title: Rect, line: Rect, up: Rect, leave: Rect }
export type Offer = { credits: number, isFree: boolean, price: number? }
export type Mate = { name: string, health: number, maxHealth: number, fallen: boolean }
export type Run = { runId: string, floor: number, phase: string, returnsAt: number? }
-- What the server wrote on the player (WaitMarks), with names. `owner` and `asks` are nil when they left just now.
export type Waiting = {
    mode: string, count: number, size: number, isLocked: boolean, isOwner: boolean, owner: string?,
    door: string?, asks: { id: number, name: string }?,
}
-- `act` is what the server is asked for.
export type Choice = { act: string, label: string }
export type Handle = {
    -- The row in the Sanctuary while the player waits and has the mode screen closed.
    -- In the campaign's hall it says what to do there instead.
    showLobby: (waiting: Waiting) -> (),
    -- `checkpoint` is the floor they can go on from, if there is one, and `isFresh` whether they begin at the bottom instead.
    showHall: (reason: string?, checkpoint: number?, isFresh: boolean?) -> (),
    hideLobby: () -> (),
    showMates: (mates: { Mate }) -> (),
    -- `offer` is nil when nothing can be bought here.
    showCard: (offer: Offer?, line: string, isBusy: boolean) -> (),
    hideCard: () -> (),
}

Panel.copy = table.freeze({
    fallen = "You fell",
    rising = "Getting up...",
    leave = "End the run",
    cancel = "Cancel",
    toLobby = "Lobby",
    startOver = "Start over",
    resume = "Checkpoint",
})

local GAP, EDGE = 8, 8
local ROW_HEIGHT = 48
local MATE_HEIGHT, MATE_GAP = 22, 4
local CARD_ORDER = 52

-- A line over the buttons.
local WORDS_HEIGHT = 34

local function isTall(width: number, height: number): boolean
    return height > width or width < 560
end

-- Where the attack buttons are in a fight. In the Sanctuary that place is empty.
function Panel.lobby(hud: { [string]: Rect }, width: number, height: number): Rect
    if isTall(width, height) then
        local top = math.max(hud.vitals.y + hud.vitals.h, hud.menu.y + hud.menu.h) + 2
        return { x = EDGE, y = math.max(top, height - EDGE - ROW_HEIGHT), w = width - EDGE * 2, h = math.min(ROW_HEIGHT, height - top) }
    end
    local left, right = hud.vitals.x + hud.vitals.w + GAP, hud.menu.x - GAP
    local w = math.min(right - left, 360)
    return { x = math.clamp((width - w) / 2, left, right - w), y = height - EDGE - ROW_HEIGHT, w = w, h = ROW_HEIGHT }
end

-- Over the own health bar, on narrow screens over the skills too.
function Panel.list(rows: { vitals: Rect, skills: Rect }, width: number, height: number, count: number): Rect
    local h = count * MATE_HEIGHT + (count - 1) * MATE_GAP
    local bottom = rows.vitals.y
    if isTall(width, height) or rows.skills.x < rows.vitals.x + rows.vitals.w then
        bottom = math.min(bottom, rows.skills.y)
    end
    return { x = rows.vitals.x, y = bottom - GAP - h, w = math.min(rows.vitals.w, 190), h = h }
end

function Panel.card(width: number, height: number): Card
    local w = math.min(width - EDGE * 2, 440)
    local pad, inner = 14, w - 28
    local lineH = if inner < 380 then 40 else 22
    local half = (inner - GAP) / 2
    local buttonY = 10 + 28 + 4 + lineH + 10
    local h = buttonY + ROW_HEIGHT + 14
    return {
        panel = { x = (width - w) / 2, y = height - EDGE - h, w = w, h = h },
        title = { x = pad, y = 6, w = inner, h = 34 },
        line = { x = pad, y = 42, w = inner, h = lineH },
        up = { x = pad, y = buttonY, w = half, h = ROW_HEIGHT },
        leave = { x = pad + half + GAP, y = buttonY, w = half, h = ROW_HEIGHT },
    }
end

function Panel.upText(offer: Offer): string
    if offer.credits > 0 then
        return "Get up (paid)"
    elseif offer.isFree then
        return "Get up (free test)"
    end
    return if offer.price then `Get up · {offer.price} Robux` else "Get up"
end

-- `reason` is why the gate of the hall waits (server/Tower/Hall).
function Panel.hallText(reason: string?, checkpoint: number?, isFresh: boolean?): string
    if not reason and checkpoint then
        return if isFresh then "You start at Floor 1." else `Your checkpoint is Floor {checkpoint}.`
    end
    return if reason == "Power" then "A teammate still has no power."
        elseif reason == "Team" then "Waiting for your team at the gate."
        else "Walk through the gate to climb."
end

-- `left` is how long the offer lasts, when nobody of the team stands any more. In Limitless nobody wins; a wave ends.
function Panel.lineText(standing: number, left: number?, isLimitless: boolean?): string
    local back = if isLimitless then "When the arena is clear, you are back." else "If they win, you are back."
    if left then
        return `The run ends in {math.max(0, math.ceil(left))}.`
    elseif standing == 1 then
        return `A teammate is still fighting. {back}`
    elseif standing > 1 then
        return `{standing} teammates are still fighting. {back}`
    end
    return "A teammate is getting up."
end

-- Alone it is there only while there is something to decide. With a team it stays until the player stands or leaves.
-- What the server says about the run. Nothing when it is broken or older than what is known, as in Slice0UI.
function Panel.readRun(revisions: { [string]: number }, update: any): Run?
    if type(update) ~= "table" or type(update.runId) ~= "string" or type(update.phase) ~= "string" or not UIState.isCurrent(revisions, "run", update) then
        return nil
    end
    return {
        runId = update.runId, floor = tonumber(update.floor) or 0, phase = update.phase,
        returnsAt = if type(update.returnsAt) == "number" then update.returnsAt else nil,
    }
end

function Panel.showsCard(isHeld: boolean, mates: number, left: number?, isBusy: boolean): boolean
    return isHeld and (mates > 0 or left ~= nil or isBusy)
end

-- What is going on, and what can be done about it. The last choice is always the way out or a no.
function Panel.lobbyText(now: Waiting): string
    local owner = now.owner or "Somebody"
    if now.asks then
        return `{now.asks.name} wants to join.`
    elseif now.door == "Locked" then
        return `{now.mode}: {owner}'s team is private.`
    elseif now.door == "Asked" then
        return `You asked {owner}. Waiting for an answer.`
    elseif now.door == "Refused" then
        return `{owner} said no.`
    end
    return `{now.mode}: {now.count} of {now.size} are here. {if now.isLocked then "Private" else "Open to all"}.`
end

function Panel.choices(now: Waiting): { Choice }
    if now.asks then
        return { { act = `Yes:{now.asks.id}`, label = "Let in" }, { act = `No:{now.asks.id}`, label = "No" } }
    end
    local list: { Choice } = {}
    if now.door == "Locked" then
        table.insert(list, { act = "Ask", label = "Ask to join" })
    end
    if now.door then
        table.insert(list, { act = "Own", label = "Other team" })
    elseif now.isOwner then
        table.insert(list, { act = if now.isLocked then "Unlock" else "Lock", label = if now.isLocked then "Unlock" else "Make private" })
    elseif not now.isLocked then
        table.insert(list, { act = "Own", label = "Private team" })
    end
    table.insert(list, { act = "Cancel", label = Panel.copy.cancel })
    return list
end

-- The same button can mean Unlock now and Let in a moment later. Somebody already pressing it must not answer a question they
-- have not read, so a button with a new meaning takes no press for a moment.
local SETTLE_SECONDS = 0.6
export type PressGuard = { set: (choices: { Choice }, now: number) -> (), press: (index: number, now: number) -> string? }
function Panel.pressGuard(): PressGuard
    local acts: { [number]: string } = {}
    local since: { [number]: number } = {}
    return {
        set = function(choices, now)
            for index = 1, math.max(#acts, #choices) do
                local choice = choices[index]
                local act = if choice then choice.act else nil
                if acts[index] ~= act then
                    acts[index], since[index] = act :: any, now
                end
            end
        end,
        press = function(index, now)
            local act = acts[index]
            return if act and now - since[index] >= SETTLE_SECONDS then act else nil
        end,
    }
end

-- The row grows upwards: words over as many buttons as there are.
function Panel.lobbyRow(rect: Rect, count: number): { panel: Rect, words: Rect, buttons: { Rect } }
    local wide = (rect.w - (count - 1) * GAP) / count
    local buttons: { Rect } = {}
    for index = 1, count do
        table.insert(buttons, { x = (index - 1) * (wide + GAP), y = WORDS_HEIGHT + 4, w = wide, h = rect.h })
    end
    return {
        panel = { x = rect.x, y = rect.y - WORDS_HEIGHT - 4, w = rect.w, h = rect.h + WORDS_HEIGHT + 4 },
        words = { x = 0, y = 0, w = rect.w, h = WORDS_HEIGHT }, buttons = buttons,
    }
end

export type Actions = {
    -- One of Panel.choices.
    act: (act: string) -> (),
    cancel: () -> (),
    getUp: () -> (),
    leave: () -> (),
    startFresh: (isFresh: boolean) -> (),
}

function Panel.new(playerGui: Instance, actions: Actions): Handle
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
    -- Under the HUD, so the shop and the settings cover it.
    local hud = screen("ASCENDTeam", -1)
    local over = screen("ASCENDFallen", CARD_ORDER)

    local function put(item: GuiObject, rect: Rect)
        item.Position, item.Size = UDim2.fromOffset(rect.x, rect.y), UDim2.fromOffset(rect.w, rect.h)
    end
    local function label(parent: Instance, name: string, size: number, color: string, title: boolean): TextLabel
        local made = Instance.new("TextLabel")
        made.Name, made.Text, made.TextWrapped = name, "", true
        Theme.styleLabel(made, size, color, title)
        made.Parent = parent
        return made
    end
    local function button(parent: Instance, name: string, copy: string, accent: string?, onPress: () -> ()): TextButton
        local made = Instance.new("TextButton")
        made.Name, made.Text, made.Selectable = name, copy, true
        Theme.styleButton(made, accent)
        made.TextWrapped = true
        made.Parent = parent
        made.Activated:Connect(function()
            onPress()
        end)
        return made
    end

    local row = Instance.new("Frame")
    row.Name, row.BackgroundTransparency, row.Visible = "Lobby", 1, false
    row.Parent = hud
    local waitText = label(row, "Waiting", 15, "ivory", false)
    waitText.BackgroundColor3, waitText.BackgroundTransparency = assert(Theme.color("void"), "void"), 0.35
    Theme.applyCorner(waitText, 4)
    local cancel = button(row, "Cancel", Panel.copy.cancel, nil, actions.cancel)
    local isFreshNow = false
    local from = button(row, "From", Panel.copy.startOver, nil, function()
        actions.startFresh(not isFreshNow)
    end)
    from.Visible = false

    -- Waiting for a team. Three buttons are the most.
    local party = Instance.new("Frame")
    party.Name, party.BackgroundTransparency, party.Visible = "Party", 1, false
    party.Parent = hud
    local partyText = label(party, "Words", 15, "ivory", false)
    partyText.BackgroundColor3, partyText.BackgroundTransparency = assert(Theme.color("void"), "void"), 0.35
    Theme.applyCorner(partyText, 4)
    local guard = Panel.pressGuard()
    local shownChoices = 1
    local partyButtons: { TextButton } = {}
    for index = 1, 3 do
        partyButtons[index] = button(party, "Choice" .. index, "", nil, function()
            local act = guard.press(index, os.clock())
            if act then
                actions.act(act)
            end
        end)
    end

    local list = Instance.new("Frame")
    list.Name, list.BackgroundTransparency, list.Visible = "Mates", 1, false
    list.Parent = hud
    local bars: { { frame: Frame, fill: Frame, name: TextLabel } } = {}
    for index = 1, 3 do
        local frame = Instance.new("Frame")
        frame.Name = "Mate" .. index
        frame.BackgroundColor3, frame.BackgroundTransparency, frame.BorderSizePixel = assert(Theme.color("void"), "void"), 0.3, 0
        frame.Position = UDim2.fromOffset(0, (index - 1) * (MATE_HEIGHT + MATE_GAP))
        frame.Size = UDim2.new(1, 0, 0, MATE_HEIGHT)
        frame.Parent = list
        Theme.applyCorner(frame, 2)
        local fill = Instance.new("Frame")
        fill.Name, fill.BorderSizePixel = "Fill", 0
        fill.BackgroundColor3 = assert(Theme.color("crimson"), "crimson")
        fill.Parent = frame
        Theme.applyCorner(fill, 2)
        local name = label(frame, "Name", 13, "ivory", false)
        name.TextXAlignment, name.TextTruncate, name.TextWrapped = Enum.TextXAlignment.Left, Enum.TextTruncate.AtEnd, false
        name.Position, name.Size, name.ZIndex = UDim2.fromOffset(8, 0), UDim2.new(1, -16, 1, 0), 3
        bars[index] = { frame = frame, fill = fill, name = name }
    end

    local card = Instance.new("Frame")
    card.Name, card.Visible, card.SelectionGroup = "Card", false, true
    for _, way in { "SelectionBehaviorUp", "SelectionBehaviorDown", "SelectionBehaviorLeft", "SelectionBehaviorRight" } do
        (card :: any)[way] = Enum.SelectionBehavior.Stop
    end
    card.Parent = over
    Theme.stylePanel(card)
    local title = label(card, "Title", 26, "ivory", true)
    title.Text = Panel.copy.fallen
    local line = label(card, "Line", 15, "silver", false)
    local up = button(card, "GetUp", "", "violet", actions.getUp)
    local leave = button(card, "Leave", Panel.copy.leave, nil, actions.leave)

    local shownMates = 0
    local function place()
        local width, height = hud.AbsoluteSize.X, hud.AbsoluteSize.Y
        if width <= 1 or height <= 1 then
            return
        end
        local rect = Panel.lobby(Theme.sanctuaryHud(width, height, Settings.scale()) :: any, width, height)
        put(row, rect)
        local buttons = if from.Visible then 2 else 1
        put(waitText, { x = 0, y = 0, w = rect.w - buttons * (96 + GAP), h = rect.h })
        put(from, { x = rect.w - 192 - GAP, y = 0, w = 96, h = rect.h })
        put(cancel, { x = rect.w - 96, y = 0, w = 96, h = rect.h })
        local layoutNow = Panel.lobbyRow(rect, shownChoices)
        put(party, layoutNow.panel)
        put(partyText, layoutNow.words)
        for index, spot in layoutNow.buttons do
            put(partyButtons[index], spot)
        end
        put(list, Panel.list(Theme.fightRows(width, height, Settings.scale()), width, height, math.max(1, shownMates)))
        local layout = Panel.card(width, height)
        put(card, layout.panel)
        put(title, layout.title)
        put(line, layout.line)
        put(up, layout.up)
        put(leave, layout.leave)
    end
    place()
    hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)

    return {
        showLobby = function(waiting)
            row.Visible = false
            partyText.Text = Panel.lobbyText(waiting)
            local choices = Panel.choices(waiting)
            guard.set(choices, os.clock())
            shownChoices = math.max(1, #choices)
            for index, made in partyButtons do
                local choice = choices[index]
                made.Visible = choice ~= nil
                if choice then
                    made.Text = choice.label
                end
            end
            place()
            party.Visible = true
        end,
        showHall = function(reason, checkpoint, isFresh)
            isFreshNow = isFresh == true
            from.Visible = checkpoint ~= nil
            from.Text = if isFreshNow then Panel.copy.resume else Panel.copy.startOver
            place()
            party.Visible = false
            waitText.Text = Panel.hallText(reason, checkpoint, isFresh)
            cancel.Text = Panel.copy.toLobby
            row.Visible = true
        end,
        hideLobby = function()
            row.Visible, party.Visible = false, false
        end,
        showMates = function(mates)
            if shownMates ~= #mates then
                shownMates = #mates
                place()
            end
            list.Visible = #mates > 0
            for index, bar in bars do
                local mate = mates[index]
                bar.frame.Visible = mate ~= nil
                if mate then
                    bar.name.Text = if mate.fallen then mate.name .. " · down" else mate.name
                    bar.fill.Size = UDim2.fromScale(if mate.fallen then 0 else Theme.fillRatio(mate.health, mate.maxHealth), 1)
                end
            end
        end,
        showCard = function(offer, text, isBusy)
            line.Text = text
            up.Visible = offer ~= nil
            up.Active = offer ~= nil and not isBusy
            up.Selectable = up.Active
            if offer then
                up.Text = if isBusy then Panel.copy.rising else Panel.upText(offer)
            end
            local opening = not card.Visible
            if opening then
                place()
                card.Visible = true
            end
            local selected = GuiService.SelectedObject
            local controller = string.find(UserInputService:GetLastInputType().Name, "Gamepad", 1, true) ~= nil
            if controller and (opening or not selected or (selected == up and not up.Active)) then
                GuiService.SelectedObject = if up.Active then up else leave
            elseif not controller and (selected == up or selected == leave) then
                GuiService.SelectedObject = nil
            end
        end,
        hideCard = function()
            local selected = GuiService.SelectedObject
            if selected and selected:IsDescendantOf(card) then
                GuiService.SelectedObject = nil
            end
            card.Visible = false
        end,
    }
end

return table.freeze(Panel)
