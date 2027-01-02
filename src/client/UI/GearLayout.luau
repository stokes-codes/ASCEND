--!strict
-- Where everything on the chest screen goes. Wide screens show the chests side by side, tall phones one under another.
-- Plain numbers, so tests can check every screen size.
export type Rect = { x: number, y: number, w: number, h: number }
export type Layout = {
    panel: Rect,
    close: Rect,
    -- The three pages of the shop, the Gold beside them and the level line below.
    tabs: { Rect },
    gold: Rect,
    level: Rect,
    -- What the server said, or what the next level gives.
    message: Rect,
    -- Height of the part above the cards.
    header: number,
    cards: { Rect },
    -- The arrows that move a long shelf, and which part of it is shown.
    back: Rect,
    next: Rect,
    count: Rect,
    -- Places inside one card. All cards are the same size.
    inside: { picture: Rect, name: Rect, effects: Rect, button: Rect },
    stacked: boolean,
    small: boolean,
}

local MARGIN = 10
local GAP = 8
local BUTTON = 44

local function rect(x: number, y: number, w: number, h: number): Rect
    return { x = math.floor(x), y = math.floor(y), w = math.floor(w), h = math.floor(h) }
end

-- The button in the Sanctuary goes to the first place where it covers nothing. `hud` is Slice0UITheme.hudLayout.
local AROUND = { "sanctuary", "progress", "floor", "vitals", "menu" }
local LONG, SHORT = 168, 88
-- Opens and closes the shop, unless the player gave this key to an action.
local KEY = "B"

local function covers(a: Rect, b: Rect): boolean
    return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- `taken` is a button that is already there. The second answer says whether the place is really free.
local function entry(width: number, height: number, hud: { [string]: Rect }, taken: Rect?): (Rect, boolean)
    local progress, menu = hud.progress, hud.menu
    local edge = width - progress.x - progress.w
    local best: Rect? = nil
    for _, w in { LONG, SHORT } do
        for _, at in {
            -- Under the Gold and level, then the free corner on the left, then above the menu button.
            rect(progress.x + progress.w - w, progress.y + progress.h + 8, w, BUTTON),
            rect(progress.x + progress.w - w, progress.y + progress.h + 16 + BUTTON, w, BUTTON),
            rect(edge, progress.y, w, BUTTON),
            rect(edge, progress.y + BUTTON + 8, w, BUTTON),
            rect(progress.x + progress.w - w, menu.y - BUTTON - 8, w, BUTTON),
            rect(menu.x - w - 8, height - BUTTON - 8, w, BUTTON),
            rect(menu.x - w - 8, menu.y, w, BUTTON),
            rect((width - w) / 2, height - BUTTON - 4, w, BUTTON),
            rect(width - w - 8, hud.sanctuary.y + hud.sanctuary.h + 6, w, BUTTON),
            rect(8, hud.sanctuary.y + hud.sanctuary.h + 6, w, BUTTON),
            rect(hud.floor.x + (hud.floor.w - w) / 2, hud.floor.y + hud.floor.h + 6, w, BUTTON),
        } do
            best = best or at
            local free = at.x >= 0 and at.x + at.w <= width and at.y >= 0 and at.y + at.h <= height
            free = free and not (taken and covers(at, taken))
            for _, name in AROUND do
                free = free and not covers(at, hud[name])
            end
            if free then
                return at, true
            end
        end
    end
    return best :: Rect, false
end

-- The places of the shop button and the settings button. Prefers one compact horizontal utility strip
-- directly beneath the top-right Gold/Level/XP cluster, falling back to non-overlapping slots on tight screens.
local function entries(width: number, height: number, hud: { [string]: Rect }): (Rect, Rect)
    local progress = hud.progress
    local gap = 6
    local settingsW = SHORT
    local shopW = math.floor(math.clamp(progress.w - settingsW - gap, 96, 156))
    local rightEdge = progress.x + progress.w
    local stripY = progress.y + progress.h + 6
    local stripSettings = rect(rightEdge - settingsW, stripY, settingsW, BUTTON)
    local stripShop = rect(stripSettings.x - gap - shopW, stripY, shopW, BUTTON)

    local function fitsAll(candidate: Rect): boolean
        if candidate.x < 0 or candidate.y < 0 or candidate.x + candidate.w > width or candidate.y + candidate.h > height then
            return false
        end
        for _, name in AROUND do
            if covers(candidate, hud[name]) then
                return false
            end
        end
        return true
    end

    if fitsAll(stripShop) and fitsAll(stripSettings) and not covers(stripShop, stripSettings) then
        return stripShop, stripSettings
    end

    local at = entry(width, height, hud)
    local other, fits = entry(width, height, hud, at)
    if fits then
        return at, other
    end
    local shop = 64
    return rect(at.x, at.y, shop, BUTTON), rect(at.x + shop + 4, at.y, BUTTON, BUTTON)
end

local function pad(small: boolean): number
    return if small then 8 else 14
end

local LEAST_HIGH, LEAST_WIDE = 100, 132

local function measure(width: number, height: number, count: number): Layout
    local stacked = height > width and width < 700
    local small = width < 900 or height < 560
    local w = math.min(width - MARGIN * 2, if stacked then 520 else 1040)
    local h = math.min(height - MARGIN * 2, if stacked then 860 else 580)
    -- On a narrow phone three tabs need the whole line, so the Gold moves down.
    local narrow = w < 560
    local header = if narrow then 94 elseif small then 70 else 92
    local top = if small then 2 else 10
    local goldWidth = if narrow then 110 else 130
    local goldAt = if narrow then w - 10 - goldWidth else w - 56 - goldWidth
    local tab = math.min(150, ((if narrow then w - 56 else goldAt) - 16 - pad(small)) / 3)
    local pad = pad(small)
    local cards: { Rect } = {}
    -- Beside the cards on a wide screen, under them on a tall one.
    local side, below = if stacked then 0 else BUTTON + 4, if stacked then BUTTON + 6 else 0
    local across, down = w - pad * 2 - side * 2, h - header - pad - below
    -- A tiny window shows one card less instead of three that nobody can read.
    local room = if stacked then down else across
    if count > 1 and (room - GAP * (count - 1)) / count < (if stacked then LEAST_HIGH else LEAST_WIDE) then
        count -= 1
    end
    for index = 0, count - 1 do
        if stacked then
            local each = (down - GAP * (count - 1)) / count
            table.insert(cards, rect(pad, header + (each + GAP) * index, across, each))
        else
            local each = (across - GAP * (count - 1)) / count
            table.insert(cards, rect(pad + side + (each + GAP) * index, header, each, down))
        end
    end

    local card = cards[1]
    local edge = if small then 6 else 12
    local name, lines = if small then 20 else 28, if small then 34 else 46
    local inside
    if stacked and card.h < edge * 2 + name + lines + BUTTON then
        -- Too low for a button under the text, so it goes beside it.
        local left, last = card.w * 0.34, card.w * 0.3
        local middle = card.w - left - last - edge * 3
        inside = {
            picture = rect(edge, edge, left - edge, card.h - edge * 2),
            name = rect(left + edge, edge, middle, name),
            effects = rect(left + edge, edge + name, middle, card.h - edge * 2 - name),
            button = rect(card.w - edge - last, (card.h - BUTTON) / 2, last, BUTTON),
        }
    elseif stacked then
        local left = card.w * 0.4
        local right = card.w - left - edge * 2
        inside = {
            picture = rect(edge, edge, left - edge, card.h - edge * 2),
            name = rect(left + edge, edge, right, name),
            effects = rect(left + edge, edge + name, right, lines),
            button = rect(left + edge, card.h - edge - BUTTON, right, BUTTON),
        }
    else
        local button = card.h - edge - BUTTON
        local effects = button - 4 - lines
        inside = {
            picture = rect(edge, edge, card.w - edge * 2, effects - name - edge * 2),
            name = rect(edge, effects - name, card.w - edge * 2, name),
            effects = rect(edge, effects, card.w - edge * 2, lines),
            button = rect(edge, button, card.w - edge * 2, BUTTON),
        }
    end
    return {
        panel = rect((width - w) / 2, (height - h) / 2, w, h),
        close = rect(w - 52, if small then top else 6, if small then BUTTON else 46, if small then BUTTON else 46),
        tabs = { rect(pad, top, tab, BUTTON), rect(pad + tab + 6, top, tab, BUTTON), rect(pad + (tab + 6) * 2, top, tab, BUTTON) },
        gold = if narrow then rect(goldAt, top + BUTTON + 2, goldWidth, 20) else rect(goldAt, top, goldWidth, BUTTON),
        level = rect(pad, top + BUTTON + 2, if narrow then goldAt - pad else (w - pad * 2) * 0.52, 20),
        message = if narrow then rect(pad, top + BUTTON + 24, w - pad * 2, 20)
            else rect(pad + (w - pad * 2) * 0.52, top + BUTTON + 2, (w - pad * 2) * 0.48, 20),
        header = header,
        cards = cards,
        back = if stacked then rect(pad, h - pad - BUTTON, across * 0.32, BUTTON) else rect(pad, header + down / 2 - 44, BUTTON, 88),
        next = if stacked then rect(w - pad - across * 0.32, h - pad - BUTTON, across * 0.32, BUTTON)
            else rect(w - pad - BUTTON, header + down / 2 - 44, BUTTON, 88),
        count = if stacked then rect(pad + across * 0.34, h - pad - BUTTON, across * 0.32, BUTTON)
            else rect(w - pad - BUTTON, header + down / 2 + 48, BUTTON, 34),
        inside = inside,
        stacked = stacked,
        small = small,
    }
end

-- Skip stays centered. Use the space to its right on the victory screen.
local function gateEntry(width: number, skip: Rect): Rect
    local x = skip.x + skip.w + 12
    local w = math.clamp(width - x - 8, 44, 152)
    return rect(math.min(x, width - w), skip.y, w, skip.h)
end

return table.freeze({ gateEntry = gateEntry, measure = measure, entry = entry, entries = entries, LONG = LONG, KEY = KEY })
