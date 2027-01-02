--!strict
-- Timing, words and places of the loading screen. No Roblox instances, so it is tested from the command line.
local Look = {}

export type Vec = { number }
export type Rect = { x: number, y: number, w: number, h: number }
-- Seconds since the screen came up. `loadedAt`: the game is downloaded. `bodyAt`: the player's body stands in it.
export type State = { now: number, loadedAt: number?, bodyAt: number?, assetsReady: boolean?, skipped: boolean? }
-- How much is still there, from 1 to 0.
export type Lift = { picture: number, sky: number }
export type View = { from: Vec, to: Vec }
export type Layout = {
    title: Rect, subtitle: Rect, line: Rect, skip: Rect,
    titleSize: number, subtitleSize: number, lineSize: number, skipSize: number,
    -- Where the middle of the tower goes, as a share of the width.
    towerX: number,
}

-- The first frames of a room are dark, because its lights come in last.
Look.ROOM_SECONDS = 8.5
-- A body that has not come this long after the download will not come. LATEST is the last way out.
Look.BODY_LATEST, Look.LATEST = 14, 60
Look.LIFT_SECONDS = 1.1
Look.SKIP_LIFT_SECONDS = 0.4
Look.LINE_SECONDS = 4.2
local LINE_FADE = 0.45
-- How far the climb gets while nobody knows how long the download takes.
local DOWNLOAD_SHARE, DOWNLOAD_PACE = 0.45, 9
-- How much of the climb one window needs to light.
local WINDOW_SHARE = 0.035

Look.LINES = table.freeze({
    "A hundred floors stand between you and home.",
    "Parry as the blow lands. A late block still costs you.",
    "Gold buys chests between floors. Spend it before you climb.",
    "Every window was somebody who came this far.",
})

local function clamp(value: number, low: number, high: number): number
    return math.max(low, math.min(high, value))
end

local function smooth(share: number): number
    local part = clamp(share, 0, 1)
    return part * part * (3 - 2 * part)
end

function Look.canSkip(state: State): boolean
    return state.loadedAt ~= nil and state.bodyAt ~= nil and state.assetsReady == true
end

function Look.liftDuration(skipped: boolean?): number
    return if skipped == true then Look.SKIP_LIFT_SECONDS else Look.LIFT_SECONDS
end

function Look.isOver(state: State): boolean
    if state.skipped == true and Look.canSkip(state) then
        return true
    end
    local now, loadedAt, bodyAt = state.now, state.loadedAt, state.bodyAt
    if now >= Look.LATEST then
        return true
    elseif bodyAt then
        return now >= bodyAt + Look.ROOM_SECONDS
    end
    return loadedAt ~= nil and now >= loadedAt + Look.BODY_LATEST
end

-- 0 at the gate, 1 at the top.
function Look.share(state: State): number
    local bodyAt = state.bodyAt
    local function download(seconds: number): number
        return DOWNLOAD_SHARE * (1 - math.exp(-seconds / DOWNLOAD_PACE))
    end
    if not bodyAt then
        return download(state.now)
    end
    local start = download(bodyAt)
    return start + (1 - start) * clamp((state.now - bodyAt) / Look.ROOM_SECONDS, 0, 1)
end

-- The picture goes first, then the night behind it.
function Look.lift(age: number, duration: number?): Lift
    local span = duration or Look.LIFT_SECONDS
    local part = age / span
    return { picture = 1 - smooth(part * 2), sky = 1 - smooth(part * 2 - 1) }
end

function Look.line(now: number): string
    return Look.LINES[math.floor(now / Look.LINE_SECONDS) % #Look.LINES + 1]
end

function Look.lineFade(now: number): number
    local age = now % Look.LINE_SECONDS
    return clamp(math.min(age, Look.LINE_SECONDS - age) / LINE_FADE, 0, 1)
end

-- How bright a window is whose turn comes at `turn`.
function Look.glow(share: number, turn: number): number
    return smooth((share - turn) / WINDOW_SHARE)
end

function Look.view(share: number, reduced: boolean): View
    local climb = if reduced then 0.45 else smooth(share)
    local angle = math.rad(30 - 44 * climb)
    local away = 66 + 32 * climb
    return {
        from = { math.sin(angle) * away, 6 + 84 * climb, math.cos(angle) * away },
        to = { 0, 27 + 79 * climb, 0 },
    }
end

function Look.layout(width: number, height: number): Layout
    local isWide = width > height
    local left = math.max(20, math.floor(width * 0.07))
    local room = (if isWide then math.floor(width * 0.5) else width - 20) - left
    local titleSize = math.floor(clamp(math.min(height * 0.24, width * 0.16), 48, 100))
    local subtitleSize = math.floor(clamp(height * 0.03, 16, 26))
    local lineSize = math.floor(clamp(height * 0.021, 15, 20))
    local top = math.floor(height * (if isWide then 0.3 else 0.12))
    local lineHeight = lineSize * 3
    local skipW = math.floor(clamp(width * 0.16, 132, 168))
    local skipH = 44
    local rightPad = math.max(20, math.floor(width * 0.04))
    local bottomPad = math.max(24, math.floor(height * 0.06))
    local skipX = width - rightPad - skipW
    local skipY = height - bottomPad - skipH
    local skipSize = math.floor(clamp(height * 0.022, 16, 20))
    local lineBottom = if isWide then height - math.max(24, math.floor(height * 0.08)) else skipY - 12
    return {
        title = { x = left, y = top, w = room, h = titleSize },
        subtitle = { x = left, y = top + titleSize + 4, w = room, h = subtitleSize + 8 },
        line = { x = left, y = lineBottom - lineHeight, w = room, h = lineHeight },
        skip = { x = skipX, y = skipY, w = skipW, h = skipH },
        titleSize = titleSize, subtitleSize = subtitleSize, lineSize = lineSize, skipSize = skipSize,
        towerX = if isWide then 0.72 else 0.5,
    }
end

return table.freeze(Look)
