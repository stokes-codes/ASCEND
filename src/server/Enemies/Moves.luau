--!strict
-- What an attack of an enemy that Fighter plays is made of. Times are seconds, distances are studs, arcs are full angles in
-- degrees, health and damage are those of Floor 1.

-- Fan and Circle go off around the enemy, Line is a dash, Ring lies on the floor where the player was going. Mend hurts
-- nobody: it gives hurt enemies within `radius` a `share` of their full health back, `most` times in a fight.
-- Guard hurts nobody either: hit it from the front while it lasts, and only `share` gets through and `follow` comes at once.
-- Halo goes off around the enemy and leaves out everything nearer than `inner`. Cross is four strips of `width` from the
-- enemy outwards. Blink puts the enemy `behind` studs behind the player. Decree is an order for the whole room: whoever
-- walks as it ends (Still), or stands (Move), is hit. Bond lets only `share` of a hit through to one of the others for
-- `seconds`, until somebody hits the binder. Rally makes the others `speed` times as fast and `force` times as strong.
-- Wave is a ring that grows out of the enemy to `radius` in `seconds`, with a safe `gap` in degrees, `turn` degrees from its aim.
-- Beam is a ray from the enemy that starts `turn` degrees from its aim and turns `arcDegrees` further in `seconds`. Echo splits
-- the floor into thirds that strike one after the other, `seconds` apart, in the order in which the warning showed them.
-- Grid makes the floor a chessboard with squares of `tile`. One color strikes, and `seconds` later the other.
-- Rain lets `beats` blades go, one every `seconds`, each at where the player stands then, and it lands `fall` seconds later.
-- Eclipse strikes everything further away than `inner`, then everything nearer, in turn, `beats` times and `seconds` apart.
-- Haven strikes the whole floor but for a circle of `radius` that lies `behind` studs from the player.
export type Shape = "Fan" | "Circle" | "Line" | "Ring" | "Mend" | "Guard" | "Halo" | "Cross" | "Blink" | "Decree" | "Bond" | "Rally" | "Wave" | "Beam" | "Echo" | "Grid" | "Rain" | "Eclipse" | "Haven"
export type Move = {
    id: string, shape: Shape, windup: number, damage: number,
    -- How far away the player may be for it to begin.
    minRange: number, maxRange: number,
    reach: number?, arcDegrees: number?, radius: number?, distance: number?, duration: number?, hitRadius: number?,
    cooldown: number?, recover: number?,
    -- The attack that always comes after it. That one has `follows` and is never chosen on its own.
    follow: string?, follows: boolean?,
    share: number?, most: number?,
    inner: number?, width: number?, turn: number?, behind: number?, rule: ("Still" | "Move")?, seconds: number?, speed: number?, force: number?,
    -- Keeps the direction of the attack before it.
    keepsAim: boolean?,
    -- A ring that goes where the player goes, up to so many seconds before it drops.
    tracks: number?,
    -- What a ring leaves on the floor: `damage` every so many seconds for whoever stands in it.
    lingers: { seconds: number, every: number, damage: number }?,
    -- A ring that pulls whoever is near it.
    pulls: { radius: number, speed: number }?,
    gap: number?, tile: number?, beats: number?, fall: number?,
    -- The phase of a boss that brings it, and the share of a hit that gets through while it recovers from this one.
    from: number?, opens: number?,
    -- So many of a Blink stand around the player, and all but one are images. Hitting the real one ends the attack.
    shades: number?,
    -- Seconds from its blow to what follows, when that is more than a moment.
    holds: number?,
}
export type Info = {
    -- What the names of its attacks and poses begin with.
    prefix: string,
    maxHealth: number, moveSpeed: number, idle: { min: number, max: number }, recover: number, staggers: boolean, moves: { Move },
    -- Runs around the player this far away while it waits.
    prowl: number?,
    -- Walks off when the player is nearer than this.
    keep: number?,
    -- The share of a hit that gets through from the front, and how fast it turns with the player, in degrees a second.
    shield: { share: number, arcDegrees: number, turn: number }?,
    -- Only a boss has the rest. Below each share of its health a new phase begins with `breaks` seconds in which nothing
    -- hurts it. `armor` is the share of a hit that gets through, and every phase waits `pace` times as long as the last.
    phases: { number }?, breaks: number?, armor: number?, pace: number?,
    -- It takes `rise` seconds to get up as the fight begins, and nothing hurts it until then. So many parries bring it down
    -- (`poise`, one of them for every tenth of its health as well), where it lies for `down` seconds.
    rise: number?, poise: number?, down: number?,
    -- What each break asks of the player.
    trials: { Trial }?,
}
-- Nothing hurts the boss until its trial is over. Endure: it goes through `moves` once, and whoever still stands has it on
-- the floor. Find: the same, but only a hit on the real one among its images brings it down. Helpers: it goes on with `moves`
-- until its helpers are beaten, which brings it down, or until `seconds` have passed.
export type Trial = { word: "Endure" | "Find" | "Helpers", moves: { string }, helpers: { kind: string, count: number }?, seconds: number? }

local function fan(id: string, windup: number, reach: number, arc: number, damage: number, more: any?): Move
    local move: any = { id = id, shape = "Fan", windup = windup, minRange = 0, maxRange = reach - 1, reach = reach, arcDegrees = arc, damage = damage }
    for key, value in more or {} do
        move[key] = value
    end
    return move
end
local function circle(id: string, windup: number, radius: number, damage: number, cooldown: number, more: any?): Move
    local move: any = { id = id, shape = "Circle", windup = windup, minRange = 0, maxRange = radius - 2, radius = radius, damage = damage, cooldown = cooldown }
    for key, value in more or {} do
        move[key] = value
    end
    return move
end
local function line(id: string, windup: number, minRange: number, distance: number, duration: number, damage: number, cooldown: number, more: any?): Move
    local move: any = {
        id = id, shape = "Line", windup = windup, minRange = minRange, maxRange = distance, distance = distance, duration = duration,
        hitRadius = 2.5, damage = damage, cooldown = cooldown,
    }
    for key, value in more or {} do
        move[key] = value
    end
    return move
end
local function ring(id: string, windup: number, radius: number, damage: number, more: any?): Move
    local move: any = { id = id, shape = "Ring", windup = windup, minRange = 0, maxRange = 30, radius = radius, damage = damage }
    for key, value in more or {} do
        move[key] = value
    end
    return move
end

local function special(id: string, shape: Shape, windup: number, maxRange: number, damage: number, cooldown: number, own: any, more: any?): Move
    local move: any = { id = id, shape = shape, windup = windup, minRange = 0, maxRange = maxRange, damage = damage, cooldown = cooldown }
    for _, values in { own, more or {} } do
        for key, value in values do
            move[key] = value
        end
    end
    return move
end
local function halo(id: string, windup: number, inner: number, radius: number, damage: number, cooldown: number, more: any?): Move
    return special(id, "Halo", windup, radius - 1, damage, cooldown, { inner = inner, radius = radius }, more)
end
local function cross(id: string, windup: number, reach: number, width: number, turn: number, damage: number, cooldown: number, more: any?): Move
    return special(id, "Cross", windup, reach - 2, damage, cooldown, { reach = reach, width = width, turn = turn, keepsAim = turn ~= 0 }, more)
end
local function blink(id: string, windup: number, maxRange: number, behind: number, follow: string, cooldown: number): Move
    return special(id, "Blink", windup, maxRange, 0, cooldown, { minRange = 4, behind = behind, radius = 3, follow = follow })
end
local function decree(id: string, rule: "Still" | "Move", windup: number, damage: number, cooldown: number, more: any?): Move
    return special(id, "Decree", windup, 32, damage, cooldown, { rule = rule }, more)
end
local function support(id: string, shape: "Bond" | "Rally", windup: number, radius: number, cooldown: number, own: any): Move
    return special(id, shape, windup, 40, 0, cooldown, own, { radius = radius })
end
local function wave(id: string, windup: number, radius: number, seconds: number, gap: number, turn: number, damage: number, cooldown: number, more: any?): Move
    return special(id, "Wave", windup, radius - 4, damage, cooldown, { radius = radius, seconds = seconds, gap = gap, turn = turn }, more)
end
local function beam(id: string, windup: number, reach: number, width: number, turn: number, arc: number, seconds: number, damage: number, cooldown: number, more: any?): Move
    return special(id, "Beam", windup, reach - 4, damage, cooldown, {
        reach = reach, width = width, turn = turn, arcDegrees = arc, seconds = seconds, holds = seconds, recover = seconds + 0.4,
    }, more)
end
local function echo(id: string, windup: number, radius: number, every: number, damage: number, cooldown: number, more: any?): Move
    return special(id, "Echo", windup, radius - 4, damage, cooldown, { radius = radius, seconds = every, recover = every * 2 + 0.5 }, more)
end
local function grid(id: string, windup: number, tile: number, reach: number, seconds: number, damage: number, cooldown: number, more: any?): Move
    return special(id, "Grid", windup, reach - 4, damage, cooldown, {
        radius = reach, tile = tile, seconds = seconds, holds = seconds + 0.2, recover = seconds + 0.5,
    }, more)
end
local function rain(id: string, windup: number, beats: number, seconds: number, fall: number, radius: number, damage: number, cooldown: number, more: any?): Move
    return special(id, "Rain", windup, 40, damage, cooldown, { beats = beats, seconds = seconds, fall = fall, radius = radius }, more)
end
local function eclipse(id: string, windup: number, inner: number, radius: number, beats: number, seconds: number, damage: number, cooldown: number, more: any?): Move
    local whole = (beats - 1) * seconds
    return special(id, "Eclipse", windup, radius - 4, damage, cooldown, {
        inner = inner, radius = radius, beats = beats, seconds = seconds, holds = whole + 0.2, recover = whole + 0.7,
    }, more)
end
local function haven(id: string, windup: number, radius: number, behind: number, damage: number, cooldown: number, more: any?): Move
    return special(id, "Haven", windup, 60, damage, cooldown, { radius = radius, behind = behind }, more)
end

return table.freeze({
    fan = fan, circle = circle, line = line, ring = ring, halo = halo, cross = cross, blink = blink, decree = decree, support = support,
    wave = wave, beam = beam, echo = echo, grid = grid, rain = rain, eclipse = eclipse, haven = haven,
})
