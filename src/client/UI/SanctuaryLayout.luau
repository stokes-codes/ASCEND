--!strict
-- Coordinates within the safe area reserved by Slice0UITheme.hudLayout.
local Layout = {}

local function box(x: number, y: number, w: number, h: number)
    return { x = math.floor(x), y = math.floor(y), w = math.floor(w), h = math.floor(h) }
end

function Layout.measure(w: number, h: number)
    local wide = w >= 470
    local tall = h >= 240
    local pad = if wide and h >= 270 then 32 else 12
    local side = if wide then math.min(h - pad * 2, w * 0.36) else (if tall then 64 else 44)
    local x = if wide then pad + side + 12 else pad
    local width = w - x - pad
    local top = if wide then math.max(12, (h - 252) / 2) else 10
    local heading = if wide then x else side + pad + 6
    local buttonY = h - pad - (if tall then 54 else 48)
    local closeX = w - 54
    local titleY = if tall then top + 23 else 14
    local titleW = if titleY >= 54 then width else closeX - heading - 2
    return {
        crest = box(pad, if wide then (h - side) / 2 else top, side, side),
        close = box(closeX, 6, 48, 48),
        kicker = if tall then box(heading, top, closeX - heading, 20) else nil,
        title = box(heading, titleY, titleW, if tall then 44 else 34),
        detail = if tall then box(x, if wide then titleY + 48 else 92, width, 44) else nil,
        locked = box(x, buttonY - 30, width, 22),
        primary = box(x, buttonY, width, if tall then 54 else 48),
    }
end

-- Keep the level and XP on their own row on phones, even at 320 px.
function Layout.progress(w: number, h: number)
    if h <= 54 then
        local levelW = math.min(62, math.floor(w * 0.43))
        local button = math.min(30, h - 16)
        return {
            level = box(4, h - 16, levelW, 14),
            xp = box(levelW + 6, h - 16, w - levelW - 10, 14),
            shop = box(w - button - 4, 0, button, button),
        }
    end
    return {
        level = box(8, 34, w - 16, 18),
        xp = box(8, h - 20, w - 16, 16),
        shop = box(w - 34, 6, 28, 28),
    }
end

-- How long the panel shows a power that has just come.
Layout.BOUND_SECONDS = 2.6

-- What the entry panel is there for: the first power, then a moment to show it. `sinceBound` is nil for a power that was
-- there before. `isKnown`: the server has said which power it is, if any.
function Layout.entry(isKnown: boolean, hasPower: boolean, sinceBound: number?, isBehind: boolean): "Choose" | "Bound" | nil
    if not isKnown or isBehind then
        return nil
    elseif not hasPower then
        return "Choose"
    end
    return if sinceBound and sinceBound < Layout.BOUND_SECONDS then "Bound" else nil
end

return table.freeze(Layout)
