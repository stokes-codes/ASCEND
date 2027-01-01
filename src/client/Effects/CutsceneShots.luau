--!strict
-- Camera paths of the short scenes. Plain numbers, no Roblox instances: CutsceneController turns them into a camera.
-- Each scene says where its middle is: +x right, +y up, -z ahead.
export type Shot = { seconds: number, from: vector, to: vector, lookFrom: vector, lookTo: vector }
export type Scene = { Shot }

-- What somebody says, in seconds since the scene began.
export type Line = { at: number, ends: number, speaker: string, text: string }

-- From where the player stands, the way they face. Floor 1: low past the pillars to the Stalkers under the vault, then back over the player's shoulder.
local cinderLanding: Scene = {
    {
        seconds = 2.4,
        from = vector.create(-27, 0.5, -11),
        to = vector.create(-15, 3.5, -33),
        lookFrom = vector.create(4, 3, -44),
        lookTo = vector.create(12, 1, -46),
    },
    {
        seconds = 1.6,
        from = vector.create(5, 5.5, -9),
        to = vector.create(0, 3, 4.5),
        lookFrom = vector.create(0, 2, -24),
        lookTo = vector.create(0, 1.5, -20),
    },
}

-- By floor, from the boss's feet, the way it faces. Every scene ends when the server lets its boss fight. `from` is the age of
-- the boss when the scene begins. The lines are proposals.
export type Boss = { kind: string, title: string, line: string, rises: string, from: number, shots: Scene }
local bosses: { [number]: Boss } = {
    -- Its chest lights up close by, then it rises over the camera.
    [5] = {
        kind = "HollowSentinel", title = "Hollow Sentinel", line = "None shall pass untested.", rises = "SentinelRise", from = 2,
        shots = {
            {
                seconds = 1.35,
                from = vector.create(3.6, 2, -9.4),
                to = vector.create(2.6, 2.6, -8),
                lookFrom = vector.create(0, 4.2, 0),
                lookTo = vector.create(0, 5, 0),
            },
            {
                seconds = 1.65,
                from = vector.create(-5, 1.6, -12.5),
                to = vector.create(-3.4, 2, -16),
                lookFrom = vector.create(0, 5, 0),
                lookTo = vector.create(0, 7.4, 0),
            },
        },
    },
    -- Low beside the hammer that is stuck, then back as it comes loose.
    [25] = {
        kind = "Cinderlock", title = "Cinderlock", line = "I forged these chains. Now they bind me.", rises = "ForgeRise", from = 2,
        shots = {
            {
                seconds = 1.5,
                from = vector.create(5.4, 1.6, -10.5),
                to = vector.create(4, 2.6, -9.6),
                lookFrom = vector.create(0, 4, -1),
                lookTo = vector.create(0, 5.4, 0),
            },
            {
                seconds = 1.5,
                from = vector.create(-7, 1.8, -14),
                to = vector.create(-4.6, 2.4, -19),
                lookFrom = vector.create(0, 6, 0),
                lookTo = vector.create(0, 9, 0),
            },
        },
    },
    -- Around her hidden face, then up at her from the floor.
    [50] = {
        kind = "Glasscrown", title = "Glasscrown", line = "Look closely. One of us is real.", rises = "MirrorRise", from = 2,
        shots = {
            {
                seconds = 1.5,
                from = vector.create(-9, 8, -9),
                to = vector.create(-4, 6.6, -12),
                lookFrom = vector.create(0, 4.5, 0),
                lookTo = vector.create(0, 6, 0),
            },
            {
                seconds = 1.5,
                from = vector.create(0.6, 2, -14),
                to = vector.create(0, 3, -19),
                lookFrom = vector.create(0, 7.4, 0),
                lookTo = vector.create(0, 9, 0),
            },
        },
    },
    -- Down from where his walls would be, and out of his way.
    [75] = {
        kind = "Riftmason", title = "Riftmason", line = "Every wall in here was mine.", rises = "RiftRise", from = 2,
        shots = {
            {
                seconds = 1.4,
                from = vector.create(1, 12, -17),
                to = vector.create(0.4, 8.6, -14),
                lookFrom = vector.create(0, 5, 0),
                lookTo = vector.create(0, 6, 0),
            },
            {
                seconds = 1.6,
                from = vector.create(8.5, 1.6, -11),
                to = vector.create(6, 2.4, -17.5),
                lookFrom = vector.create(0, 6, 0),
                lookTo = vector.create(0, 8.5, 0),
            },
        },
    },
    -- Close to the man who kneels, then far enough back for the king.
    [100] = {
        kind = "Uncrowned", title = "The Uncrowned", line = "I reached the summit. It offered me a throne.", rises = "CrownRise", from = 2,
        shots = {
            {
                seconds = 1.6,
                from = vector.create(-2.2, 3.4, -10.6),
                to = vector.create(-0.8, 4.8, -10),
                lookFrom = vector.create(0, 5, 0),
                lookTo = vector.create(0, 6.5, 0),
            },
            {
                seconds = 1.4,
                from = vector.create(5.4, 1.4, -14),
                to = vector.create(2, 2.4, -21),
                lookFrom = vector.create(0, 7, 0),
                lookTo = vector.create(0, 9, 0),
            },
        },
    },
}

-- After the first win over a boss. All times are in seconds since the scene began, and all places are studs from the boss's
-- feet where it entered the floor. Its light goes down during `fire`, it lets its weapon go at `lays`, and is gone after `ash`.
-- Without `pad` the boss stays where it fell and the player keeps their own camera. `props` is for FarewellProps. The lines
-- follow the lore bible (STORY-01): a climber reached a lock, and the Tower kept the duty. The words are the story
-- director's (issue 7, comment 8292676057), and proposals until Joshua has seen them.
export type Span = { from: number, to: number }
export type Walk = { turnsFrom: number, turnsTo: number, from: number, to: number, x: number, z: number }
export type Props = {
    drops: number?,
    -- Glasscrown's reflections, and her crown.
    bows: { number }?, bowSeconds: number?, lifts: number?, breaks: number?,
    -- The floor and the last stone of Riftmason, and the steps where he stood.
    closes: Span?, sets: Span?, steps: Span?,
    -- The Uncrowned's way to the seat, his crown, and what is behind the seat.
    walk: Walk?, seat: vector?, slips: number?, crownRests: vector?, daylight: Span?,
}
export type Farewell = {
    kind: string, clip: string, seconds: number, pad: vector?, shots: Scene, lines: { Line },
    fire: Span, lays: number?, ash: Span?, props: Props,
}
local farewells: { [number]: Farewell } = {
    -- It kneels as it did at the start, and goes out. The statue stays.
    [5] = {
        kind = "HollowSentinel", clip = "SentinelFarewell", seconds = 6.2, shots = {},
        lines = {
            { at = 0.4, ends = 2.2, speaker = "Sentinel", text = "You have learned to stand." },
            { at = 2.5, ends = 4.2, speaker = "Keeper", text = "The first seal is broken." },
            { at = 4.4, ends = 6, speaker = "You", text = "Then I keep climbing." },
        },
        fire = { from = 2.3, to = 3.4 }, props = {},
    },
    [25] = {
        kind = "Cinderlock", clip = "ForgeFarewell", seconds = 8, pad = vector.create(-1, 0, -13.5),
        shots = {
            -- Low beside him while the chains fall and the fire gets small.
            {
                seconds = 3,
                from = vector.create(-13, 2.6, -8.6),
                to = vector.create(-12, 3.2, -6.6),
                lookFrom = vector.create(0, 4.4, -1),
                lookTo = vector.create(0, 4, -1.4),
            },
            -- Over the player's shoulder: the hammer between the two, then nobody behind it.
            {
                seconds = 5,
                from = vector.create(7.4, 5.4, -17),
                to = vector.create(6.2, 6, -15.4),
                lookFrom = vector.create(0.2, 3, -2),
                lookTo = vector.create(0.2, 2.8, -2.4),
            },
        },
        lines = {
            { at = 0.8, ends = 2.6, speaker = "Cinderlock", text = "I had forgotten the sky." },
            { at = 2.9, ends = 5.8, speaker = "Keeper", text = "The Tower kept the vow. It forgot the climber." },
            { at = 6, ends = 7.6, speaker = "You", text = "You can rest now." },
        },
        fire = { from = 0.9, to = 3.5 }, lays = 3.5, ash = { from = 5.8, to = 7.5 }, props = { drops = 0.9 },
    },
    [50] = {
        kind = "Glasscrown", clip = "MirrorFarewell", seconds = 10, pad = vector.create(-1.5, 0, -13.5),
        shots = {
            -- All of her at once, until only one is left.
            {
                seconds = 2.6,
                from = vector.create(4.6, 5, -19),
                to = vector.create(3.2, 5.2, -17.4),
                lookFrom = vector.create(0, 5, 0),
                lookTo = vector.create(0, 5, 0),
            },
            -- Close, for the crown.
            {
                seconds = 7.4,
                from = vector.create(-8, 5.4, -9.4),
                to = vector.create(-6.8, 4.8, -9),
                lookFrom = vector.create(-0.4, 6.4, -1.4),
                lookTo = vector.create(-0.2, 5, -1.4),
            },
        },
        lines = {
            { at = 3.7, ends = 5.4, speaker = "Glasscrown", text = "At last, my own face." },
            { at = 5.6, ends = 8.2, speaker = "Keeper", text = "The Tower made them forget who they were." },
            { at = 8.4, ends = 9.8, speaker = "You", text = "I won't forget." },
        },
        fire = { from = 4.6, to = 7 }, lays = 3.8, ash = { from = 7.6, to = 9.4 },
        props = { bows = { 0.25, 0.6, 0.95, 1.65 }, bowSeconds = 0.7, lifts = 2.6, breaks = 3.4 },
    },
    [75] = {
        kind = "Riftmason", clip = "RiftFarewell", seconds = 9.6, pad = vector.create(1.5, 0, -13.5),
        shots = {
            -- From the side, along the floor that closes.
            {
                seconds = 3.1,
                from = vector.create(-14, 3.4, -13),
                to = vector.create(-12.4, 3.8, -11),
                lookFrom = vector.create(0, 5.4, -1.6),
                lookTo = vector.create(0, 4, -2),
            },
            -- Over the player's shoulder: the steps where he stood.
            {
                seconds = 6.5,
                from = vector.create(7, 5.6, -18),
                to = vector.create(5.8, 6, -16.4),
                lookFrom = vector.create(0, 3.4, -1),
                lookTo = vector.create(0, 2.4, 0),
            },
        },
        lines = {
            { at = 2.9, ends = 5.3, speaker = "Riftmason", text = "One last stair. Not for me. For you." },
            { at = 5.5, ends = 7.6, speaker = "Keeper", text = "Even here, someone chose to help." },
            { at = 7.8, ends = 9.4, speaker = "You", text = "I'll finish the climb." },
        },
        fire = { from = 3.6, to = 5.4 }, lays = 3.8, ash = { from = 5.5, to = 7.2 },
        props = { closes = { from = 0.1, to = 2.1 }, sets = { from = 2.3, to = 2.8 }, steps = { from = 5.5, to = 7.2 } },
    },
    [100] = {
        kind = "Uncrowned", clip = "CrownFarewell", seconds = 12, pad = vector.create(-3, 0, -10.5),
        shots = {
            -- After him.
            {
                seconds = 3.6,
                from = vector.create(4.4, 3.6, -17),
                to = vector.create(3.6, 4.4, -11),
                lookFrom = vector.create(0, 5, 0),
                lookTo = vector.create(0, 6, 9),
            },
            -- From the floor, where the crown comes to rest.
            {
                seconds = 8.4,
                from = vector.create(2.8, 1.5, -16.4),
                to = vector.create(2.4, 1.9, -15.2),
                lookFrom = vector.create(-0.3, 4.6, 6),
                lookTo = vector.create(-0.3, 5.4, 10),
            },
        },
        lines = {
            { at = 3.8, ends = 6.6, speaker = "The Uncrowned", text = "I thought the crown was freedom. I was wrong." },
            { at = 6.9, ends = 9.6, speaker = "Keeper", text = "Others stood here. No one ever walked out." },
            { at = 9.8, ends = 11.7, speaker = "You", text = "Then it's time someone did." },
        },
        fire = { from = 3.6, to = 7 }, lays = 0.35, ash = { from = 7.4, to = 9.2 },
        props = {
            walk = { turnsFrom = 0.5, turnsTo = 1.4, from = 1.2, to = 3.5, x = 0, z = 10 }, seat = vector.create(0, 0, 17),
            slips = 3.6, crownRests = vector.create(-0.8, 0, -8.6), daylight = { from = 6.6, to = 9 },
        },
    },
}

-- From the middle of the Sanctuary's floor, -z towards the gate. The player is on the pad at z 10.
local opening = {
    pad = vector.create(0, 0, 10),
    shots = {
        -- Beside the player, in the dark, until a light comes in from the left.
        {
            seconds = 4.6,
            from = vector.create(6.8, 1.6, 12),
            to = vector.create(5.4, 2, 11.2),
            lookFrom = vector.create(-0.4, 1.8, 9.6),
            lookTo = vector.create(-0.8, 2.2, 8.8),
        },
        -- Over their shoulder to the Keeper.
        {
            seconds = 6.4,
            from = vector.create(-3.7, 3, 14.4),
            to = vector.create(-3.4, 4.2, 13.6),
            lookFrom = vector.create(-0.9, 3.4, 4.5),
            lookTo = vector.create(-1, 3.9, 4.5),
        },
        -- Their face.
        {
            seconds = 2.1,
            from = vector.create(1.7, 4.4, 4.8),
            to = vector.create(1.3, 4.5, 5.6),
            lookFrom = vector.create(-0.2, 4.7, 10),
            lookTo = vector.create(-0.2, 4.8, 10),
        },
        -- Up over both of them to the only way out. Ends close to where the normal camera is.
        {
            seconds = 3.4,
            from = vector.create(1.6, 7.2, 17.4),
            to = vector.create(0.6, 9.6, 16),
            lookFrom = vector.create(0, 4.6, -19),
            lookTo = vector.create(0, 5.4, -19),
        },
    } :: Scene,
    -- The narrative director's proposal. Joshua has not approved the words yet.
    lines = {
        { at = 5, ends = 6.9, speaker = "Keeper", text = "Another one has fallen." },
        { at = 7.2, ends = 8.7, speaker = "You", text = "Where am I?" },
        { at = 8.9, ends = 10.95, speaker = "Keeper", text = "Far from the world you knew." },
        { at = 11.1, ends = 12.95, speaker = "You", text = "How do I get back?" },
        { at = 13.2, ends = 16.1, speaker = "Keeper", text = "There is only one way out. Ascend." },
    } :: { Line },
}

-- From the middle of the Sanctuary's floor, like the opening. The player stands at the altar and rolls for a power.
-- The first shot ends when RollMotion waits for the press, the second when the wheel stops.
local roll = {
    altar = vector.create(0, 0, 0),
    pad = vector.create(0, 0, 5.4),
    shots = {
        {
            seconds = 3,
            from = vector.create(9.2, 5.4, 8.6),
            to = vector.create(7, 4.5, 6.2),
            lookFrom = vector.create(0, 3, 2),
            lookTo = vector.create(0, 3.5, 1.8),
        },
        {
            seconds = 3.4,
            from = vector.create(7, 4.5, 6.2),
            to = vector.create(5.4, 4.3, 4.2),
            lookFrom = vector.create(0, 3.5, 1.8),
            lookTo = vector.create(0, 3.9, 1.2),
        },
        -- Past the altar to the player's face.
        {
            seconds = 2.9,
            from = vector.create(-4.6, 3.6, -5.6),
            to = vector.create(-3.8, 3.8, -6.6),
            lookFrom = vector.create(0, 4.6, 1.4),
            lookTo = vector.create(0, 4.8, 1.4),
        },
    } :: Scene,
    -- Proposals, like the lines of the opening.
    lines = {
        { at = 0.25, ends = 2.95, speaker = "Keeper", text = "The altar gives one power. No one chooses it." },
        { at = 7, ends = 9.2, speaker = "Keeper", text = "Flame. Let us see if you can hold it." },
    } :: { Line },
}

-- After Floor 100, from the middle of the Sanctuary's floor. The player stands at `pad`, walks between two times by
-- `pace` (a share of their speed, -z is towards the gate), and a sheet of light or dark covers the last shot for the card.
export type Ending = {
    pad: vector, shots: Scene, lines: { Line }, walk: { from: number, to: number, pace: number },
    cover: { from: number, to: number }, card: { from: number, to: number }, isLight: boolean, words: { string },
}
local endings: { [string]: Ending } = {
    -- Out through the gate, into the daylight.
    Home = {
        pad = vector.create(0, 0, -5),
        shots = {
            {
                seconds = 5.2,
                from = vector.create(3.2, 4.4, -11.4),
                to = vector.create(2.4, 4.6, -10.4),
                lookFrom = vector.create(0, 4.6, -5),
                lookTo = vector.create(0, 4.8, -5),
            },
            {
                seconds = 5.4,
                from = vector.create(1.6, 5, 5.6),
                to = vector.create(0.6, 5.4, 0.6),
                lookFrom = vector.create(0, 4.4, -8),
                lookTo = vector.create(0, 5, -19),
            },
            {
                seconds = 5.4,
                from = vector.create(0.6, 5.4, 0.6),
                to = vector.create(0.6, 5.4, 0.6),
                lookFrom = vector.create(0, 5, -19),
                lookTo = vector.create(0, 5, -19),
            },
        },
        lines = {
            { at = 0.8, ends = 3.2, speaker = "Keeper", text = "The sky is yours again." },
            { at = 5.4, ends = 7.6, speaker = "You", text = "I'm finally free." },
        },
        walk = { from = 5.6, to = 8.8, pace = -0.2 },
        cover = { from = 7.8, to = 10.2 },
        card = { from = 10.6, to = 15.6 },
        isLight = true,
        words = { "ASCEND", "You climbed all one hundred floors.", "Thank you for playing." },
    },
    -- At the open gate, and back to the others.
    Stay = {
        pad = vector.create(0, 0, -12),
        shots = {
            {
                seconds = 5.2,
                from = vector.create(2.8, 5.4, -3.4),
                to = vector.create(2.2, 5, -5),
                lookFrom = vector.create(0, 4.6, -14),
                lookTo = vector.create(0, 5, -19),
            },
            {
                seconds = 4.8,
                from = vector.create(2.8, 4.8, 3.2),
                to = vector.create(2.4, 4.9, 2.4),
                lookFrom = vector.create(0, 4.6, -12),
                lookTo = vector.create(0, 4.7, -5.6),
            },
            {
                seconds = 5.6,
                from = vector.create(2.4, 4.9, 2.4),
                to = vector.create(2.4, 4.9, 2.4),
                lookFrom = vector.create(0, 4.7, -5.6),
                lookTo = vector.create(0, 4.7, -5.6),
            },
        },
        lines = {
            { at = 0.8, ends = 3.2, speaker = "Keeper", text = "Then no one climbs alone." },
            { at = 5.6, ends = 7.8, speaker = "You", text = "Let's bring them home." },
        },
        walk = { from = 5.6, to = 7.6, pace = 0.2 },
        cover = { from = 8, to = 10 },
        card = { from = 10.4, to = 15.4 },
        isLight = false,
        words = { "ASCEND", "You reached the top, and turned back for the others.", "Thank you for playing." },
    },
}

-- The Keeper's own place, and where they stop in front of the player.
local HOME_X, HOME_Z, STOP_X, STOP_Z = -9, -8, -2.5, 4.5
local WALK_FROM, WALK_SECONDS = 0.8, 4.2
-- The picture stays black for a moment and is clear long before the first cut.
local BLACK_SECONDS, FADE_SECONDS = 0.5, 2.6

local function duration(scene: Scene): number
    local total = 0
    for _, shot in scene do
        total += shot.seconds
    end
    return total
end

-- Starts and stops gently.
local function ease(progress: number): number
    return progress * progress * (3 - 2 * progress)
end

-- Where the camera is and what it looks at. Nothing once the scene is over. `still` is for reduced motion: the last
-- picture of every shot, held.
local function sample(scene: Scene, time: number, still: boolean?): (vector?, vector?)
    local left = math.max(time, 0)
    for _, shot in scene do
        if left < shot.seconds then
            local along = if still then 1 else ease(left / shot.seconds)
            return shot.from + (shot.to - shot.from) * along, shot.lookFrom + (shot.lookTo - shot.lookFrom) * along
        end
        left -= shot.seconds
    end
    return nil, nil
end

-- How far an event is, from 0 to 1.
local function during(span: Span, time: number): number
    return ease(math.clamp((time - span.from) / (span.to - span.from), 0, 1))
end

-- Where somebody who leaves is, and how many degrees they have turned.
local function walkAt(walk: Walk, time: number): (number, number, number)
    local along = during({ from = walk.from, to = walk.to }, time)
    return walk.x * along, walk.z * along, 180 * during({ from = walk.turnsFrom, to = walk.turnsTo }, time)
end

local function lineAt(lines: { Line }, time: number): Line?
    for _, line in lines do
        if time >= line.at and time < line.ends then
            return line
        end
    end
    return nil
end

-- 1 is black.
local function darkness(time: number): number
    return 1 - ease(math.clamp((time - BLACK_SECONDS) / FADE_SECONDS, 0, 1))
end

local function keeperAt(time: number): (number, number)
    local along = ease(math.clamp((time - WALK_FROM) / WALK_SECONDS, 0, 1))
    return HOME_X + (STOP_X - HOME_X) * along, HOME_Z + (STOP_Z - HOME_Z) * along
end

-- How much of the picture the sheet hides, and how clearly the card stands on it.
local function coverAt(ending: Ending, time: number): number
    return ease(math.clamp((time - ending.cover.from) / (ending.cover.to - ending.cover.from), 0, 1))
end
local CARD_FADE = 0.7
local function cardAt(ending: Ending, time: number): number
    local card = ending.card
    return ease(math.clamp(math.min(time - card.from, card.to - time) / CARD_FADE, 0, 1))
end

-- Reads the first StateChanged. There is no stored "has seen it", so somebody who left without playing sees it again.
local function isNewcomer(update: any): boolean
    return type(update) == "table" and update.powerId == nil
        and update.level == 1 and update.xp == 0 and update.gold == 0
end

return table.freeze({
    CinderLanding = cinderLanding, Bosses = bosses, Farewells = farewells, Opening = opening, Roll = roll, Endings = endings,
    coverAt = coverAt, cardAt = cardAt,
    duration = duration, sample = sample, during = during, walkAt = walkAt, lineAt = lineAt, darkness = darkness, keeperAt = keeperAt,
    isNewcomer = isNewcomer,
})
