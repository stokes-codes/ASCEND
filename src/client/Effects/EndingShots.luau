--!strict
-- The two closing scenes after Floor 100, from the story director's script (issue 7, comment 8292676057). Home: the crown stays,
-- steps of light lead out, the tower from outside at dawn. Stay: back from the light, and a light goes down the tower.
-- EndingStage builds the place. Everything is measured from the middle of Floor 100, and what is outside lies OUTSIDE
-- studs further along x. -z is towards the light and, outside, towards the tower. No Roblox instances.
local CutsceneShots = require("./CutsceneShots")

type Span = { from: number, to: number }
-- From `at` to `goes`, turning from `yaw` to `turns` degrees. 0 looks along -z. Between two legs the hero stands.
export type Leg = { from: number, to: number, at: vector, goes: vector, yaw: number, turns: number }
export type Ending = {
    shots: CutsceneShots.Scene, lines: { CutsceneShots.Line }, hero: { Leg },
    -- When the place changes from Floor 100 to the outside. A sheet hides it.
    leaves: number,
    cover: Span, card: Span, isLight: boolean, words: { string },
    -- The steps come one after another, and the light in the tower goes down.
    steps: Span?, lamp: Span?,
}
export type Hero = { at: vector, yaw: number, speed: number }

local OUTSIDE = 1500
local DIP_SECONDS = 0.7
local CARD_FADE = 0.6
-- The steps of light, from the floor up through the empty seat.
local TREADS, TREAD_UP, TREAD_DEEP, FOOT = 26, 0.9, 1.25, -11
local TREAD_FADE = 0.35
-- Where the sun comes up, seen from the tower's side. EndingStage turns the whole place for it.
local SUN = -115

local function out(x: number, y: number, z: number): vector
    return vector.create(OUTSIDE + x, y, z)
end

local endings: { [string]: Ending } = {
    Home = {
        shots = {
            -- The crown lies there, and the hero walks away from it.
            { seconds = 4.4, from = vector.create(3.6, 1.5, 17), to = vector.create(2.9, 1.9, 16), lookFrom = vector.create(0.6, 3.6, 0), lookTo = vector.create(0, 4.6, -6) },
            -- Up, while the camera goes back.
            { seconds = 4.8, from = vector.create(4.4, 4.4, -4), to = vector.create(5.6, 3, 6), lookFrom = vector.create(0, 4.4, -14), lookTo = vector.create(0, 13, -24) },
            -- Out of the light, under the whole tower.
            { seconds = 4, from = out(12, 4.4, 20), to = out(14, 6, 26), lookFrom = out(-3, 12, -16), lookTo = out(-3, 16, -16) },
            -- A look back.
            { seconds = 3.4, from = out(6.5, 4.6, 10.5), to = out(5.6, 4.6, 9.8), lookFrom = out(-2, 6.4, -4), lookTo = out(-2, 6.6, -4) },
            -- And ahead, into the morning.
            { seconds = 3.4, from = out(-9, 3.6, 0.2), to = out(-17, 7, -0.6), lookFrom = out(6, 6.4, 6.4), lookTo = out(8, 8.6, 6.4) },
        },
        lines = {
            { at = 0.9, ends = 3.6, speaker = "Keeper", text = "The sky is yours again." },
            { at = 14.4, ends = 16.6, speaker = "You", text = "I'm finally free." },
        },
        hero = {
            { from = 1.2, to = 4.2, at = vector.create(0, 0, 8), goes = vector.create(0, 0, -11.4), yaw = 0, turns = 0 },
            { from = 4.2, to = 9.2, at = vector.create(0, 0, -11.4), goes = vector.create(0, 17, -35), yaw = 0, turns = 0 },
            { from = 9.2, to = 12, at = out(0, 0, -14), goes = out(0, 0, 3), yaw = 180, turns = 180 },
            { from = 13, to = 14.2, at = out(0, 0, 3), goes = out(0, 0, 3), yaw = 180, turns = 0 },
            { from = 15.4, to = 16.4, at = out(0, 0, 3), goes = out(0, 0, 3), yaw = 0, turns = SUN },
        },
        leaves = 9.2, cover = { from = 19.3, to = 20 }, card = { from = 16.7, to = 19.6 }, isLight = true,
        words = { "ASCENDED", "The Tower is behind you." },
        steps = { from = 1.6, to = 7.4 },
    },
    Stay = {
        shots = {
            -- The light on the face of somebody who could go.
            { seconds = 4, from = vector.create(4.4, 3.6, -15), to = vector.create(3.2, 4.2, -14.6), lookFrom = vector.create(0, 4.4, -8), lookTo = vector.create(0, 4.6, -8) },
            -- Turns from it.
            { seconds = 2.8, from = vector.create(5, 4.6, 3), to = vector.create(5.6, 4.4, 5.5), lookFrom = vector.create(0, 4.8, -9), lookTo = vector.create(0, 4.6, -5) },
            -- Back to where the stairs lead down.
            { seconds = 2.8, from = vector.create(-3.4, 5.6, -7), to = vector.create(-3, 5.4, -3), lookFrom = vector.create(0, 4.4, 10), lookTo = vector.create(0, 4.4, 20) },
            { seconds = 5.6, from = out(26, 4, 26), to = out(22, 9, 20), lookFrom = out(-5, 42, -80), lookTo = out(-5, 36, -80) },
        },
        lines = {
            { at = 0.9, ends = 3.6, speaker = "Keeper", text = "Then no one climbs alone." },
            { at = 5.6, ends = 8, speaker = "You", text = "Let's bring them home." },
        },
        hero = {
            { from = 4.2, to = 5.4, at = vector.create(0, 0, -8), goes = vector.create(0, 0, -8), yaw = 0, turns = 180 },
            { from = 5.4, to = 9.6, at = vector.create(0, 0, -8), goes = vector.create(0, 0, 18), yaw = 180, turns = 180 },
            -- Nobody is outside. This only takes them out of the picture.
            { from = 9.6, to = 9.7, at = out(0, 0, 200), goes = out(0, 0, 200), yaw = 180, turns = 180 },
        },
        leaves = 9.6, cover = { from = 14.5, to = 15.2 }, card = { from = 11, to = 14.8 }, isLight = false,
        words = { "ASCENDED", "A new purpose." },
        lamp = { from = 10, to = 14.6 },
    },
}

local function ease(part: number): number
    return part * part * (3 - 2 * part)
end

local function heroAt(ending: Ending, time: number): Hero
    local legs = ending.hero
    local now = legs[1]
    for _, leg in legs do
        if time >= leg.from then
            now = leg
        end
    end
    local part = math.clamp((time - now.from) / (now.to - now.from), 0, 1)
    local way = now.goes - now.at
    local isOn = time >= now.from and time < now.to
    return {
        at = now.at + way * part, yaw = now.yaw + (now.turns - now.yaw) * ease(part),
        speed = if isOn then vector.magnitude(way * vector.create(1, 0, 1)) / (now.to - now.from) else 0,
    }
end

-- The middle of a step's top.
local function treadAt(index: number): vector
    return vector.create(0, TREAD_UP * (index - 1), FOOT - TREAD_DEEP * (index - 0.5))
end

-- How much of a step is there.
local function litAt(ending: Ending, index: number, time: number): number
    local steps = ending.steps
    if not steps then
        return 0
    end
    local from = steps.from + (steps.to - steps.from) * (index - 1) / (TREADS - 1)
    return math.clamp((time - from) / TREAD_FADE, 0, 1)
end

-- From the top of the tower, 0, to its foot, 1.
local function lampAt(ending: Ending, time: number): number
    local lamp = ending.lamp
    return if lamp then ease(math.clamp((time - lamp.from) / (lamp.to - lamp.from), 0, 1)) else 0
end

-- How much of the picture the sheet hides, and how clearly the title stands over it.
local function coverAt(ending: Ending, time: number): number
    local atEnd = math.clamp((time - ending.cover.from) / (ending.cover.to - ending.cover.from), 0, 1)
    return ease(math.max(atEnd, 1 - math.min(math.abs(time - ending.leaves) / DIP_SECONDS, 1)))
end
local function cardAt(ending: Ending, time: number): number
    return ease(math.clamp(math.min(time - ending.card.from, ending.card.to - time) / CARD_FADE, 0, 1))
end

return table.freeze({
    Endings = endings, OUTSIDE = OUTSIDE, SUN = SUN, TREADS = TREADS, TREAD_UP = TREAD_UP, TREAD_DEEP = TREAD_DEEP,
    heroAt = heroAt, treadAt = treadAt, litAt = litAt, lampAt = lampAt, coverAt = coverAt, cardAt = cardAt,
})
