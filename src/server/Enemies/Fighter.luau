--!strict
-- One behavior for every enemy that is only data: hunt, warn, strike, perhaps strike again, recover, wait. Decides only,
-- like HollowStalker. An attack keeps the direction or the spot it had when its warning started.
local Depths = require("./DepthsTuning")
local FloorScaling = require("./FloorScaling")
local HitShape = require("../Combat/HitShape")
local Moves = require("./Moves")
local Reach = require("./Reach")
local Tuning = require("./Tuning")

export type Pose = { position: vector, facing: vector }
type Stage = "Waiting" | "Hunting" | "Warning" | "Dashing" | "Between" | "Recover" | "Staggered" | "Breaking" | "Rising" | "Down"
export type Fighter = {
    id: string, info: Depths.Info, floor: number, stage: Stage, stageEndsAt: number, aim: vector, hunting: boolean,
    move: Depths.Move?, readyAt: { [string]: number },
    -- Where the ring lies, where the dash was a step ago, and which way the shield points.
    spot: vector?, dashFrom: vector?, dashMet: { [any]: boolean }, shield: vector, steppedAt: number,
    side: number, spacingUntil: number?,
    -- The way around the player on its way in, looked up again after `routeUntil`, and how far off it walks around them.
    route: vector?, routeUntil: number, orbit: number?,
    -- It walks around the player in the pause after an attack.
    restless: boolean,
    -- How often it has healed.
    mends: number,
    -- Somebody hit it while it held up its guard.
    struck: boolean,
    -- The floor it broke, and since when its bond holds.
    crack: { center: vector, radius: number, endsAt: number, nextAt: number, every: number, damage: number }?,
    bondEndsAt: number?,
    wounded: boolean,
    -- The phase of a boss, and the one its health calls for. They are reached one at a time.
    phase: number, duePhase: number,
    -- What goes on by itself after its blow, each until it has hit: rings that grow, rays that turn, thirds that strike.
    waves: { { met: { [any]: boolean }, center: vector, gap: vector, from: number, move: Depths.Move, color: number?, landsAt: number? } },
    -- The order of the thirds, and the Blink whose images stand around the player.
    order: { number }, masked: Depths.Move?, unmasked: boolean,
    -- How near a boss is to the floor, in parries, what share of its health it had at the last hit, and the next time a parry
    -- counts.
    poise: number, share: number, poiseAt: number, poiseShown: number,
    -- The trial it is in, which of its attacks comes next, when it ends at the latest, and when it began.
    trial: Moves.Trial?, act: number, trialEndsAt: number, trialFrom: number,
}

local AGGRO_RANGE = 40
-- Longest walk to make room before it attacks anyway.
local SPACING_SECONDS = 1.2
-- How far ahead it looks for a wall or the end of the floor when it walks off.
local BACK_LOOK = 4
-- From one blow to the warning of the second, as in Tuning.chainGap: long enough to see the first.
local BETWEEN_SECONDS = 0.25
local PROWL_STEP = math.rad(40)
-- One that waits walks around the player with this share of its speed, so that it can still be caught.
local ORBIT_STEP, ORBIT_SPEED = math.rad(20), 0.6
-- Nearer than this it stands still: there is no way around somebody it touches.
local ORBIT_NEAR = 3
-- In the pause after an attack only when the player is this near.
local ORBIT_FAR = 18
local ROUTE_SECONDS = 0.25
-- Seconds a ring is placed ahead of somebody who runs, before the floor's own share.
local RING_LEAD = 0.45
-- Studs a second. A decree calls less than the first standing and more than the second walking.
local STANDS, WALKS = 4, 6
-- These help the others or move itself, so they never wait for the blows of the others.
local NO_BLOW = { Mend = true, Guard = true, Bond = true, Rally = true, Blink = true }
-- What lies on the floor, and an order, cannot be parried.
local NO_PARRY = { Ring = true, Decree = true, Wave = true, Beam = true, Echo = true, Grid = true, Rain = true, Eclipse = true, Haven = true }
-- Degrees of one third of the floor.
-- In how many directions a safe place is looked for.
local HAVEN_SIDES = 8
local THIRD = 120
-- A Blink aims at where the player will be after this part of the warning, but never further than this: a dodge is over soon.
local BLINK_LEAD, BLINK_FAR = 0.8, 9
-- While it gets up it turns only for somebody who is somewhere else entirely.
local TURNS_BELOW = 0.5
-- Nothing brings it down while it lies or breaks loose.
local STANDS_UP: { [string]: boolean } = { Waiting = true, Hunting = true, Warning = true, Dashing = true, Between = true, Recover = true }
-- A boss on the floor takes this share of a hit. Two parries count as one when they are nearer than this.
local DOWN_SHARE, PARRY_SPACE = 1.6, 0.4
-- Every tenth of its health counts like a parry.
local BLOWS = 10
-- Helpers need this long to be there at all, and no trial lasts longer than this, whatever holds it up.
local HELPERS_COME, LONGEST_TRIAL = 1.5, 40
-- Where it may come up around that place, straight behind the player first.
local SIDES = { 0, math.pi / 2, -math.pi / 2, math.pi }

local function turned(direction: vector, angle: number): vector
    local cos, sin = math.cos(angle), math.sin(angle)
    return vector.create(direction.x * cos - direction.z * sin, 0, direction.x * sin + direction.z * cos)
end

local function enter(fighter: Fighter, stage: Stage, endsAt: number)
    fighter.stage, fighter.stageEndsAt = stage, endsAt
end

-- How well this one works together with the others. A boss stands alone, and one that prowls has its own way.
local function craftOf(fighter: Fighter, senses: any): number
    local craft = if senses.pressure then senses.pressure.craft else nil
    return if craft and not fighter.info.phases and not fighter.info.prowl then craft else 0
end

local function wait(fighter: Fighter, senses: any, now: number)
    local idle = (senses.pressure and senses.pressure.idle) or fighter.info.idle
    if fighter.info.phases then
        local pace = (fighter.info.pace or 1) ^ (fighter.phase - 1)
        idle = { min = fighter.info.idle.min * pace, max = fighter.info.idle.max * pace }
    end
    -- One that runs around needs the time for it.
    if fighter.info.prowl then
        idle = fighter.info.idle
        fighter.side = if senses.random(0, 1) < 0.5 then -1 else 1
    end
    fighter.orbit = nil
    local craft = craftOf(fighter, senses)
    fighter.restless = craft > 0 and senses.random(0, 1) < craft
    enter(fighter, "Waiting", now + senses.random(idle.min, idle.max))
    fighter.move = nil
    senses.body.pose(fighter.id, "Idle")
end

-- Whether somebody can get from `from` to `spot` and the whole body of this fighter fits there.
local function isOpen(fighter: Fighter, senses: any, from: vector, spot: vector): boolean
    local body = senses.body
    return body.isPathClear(from, spot) and body.hasRoom(fighter.id, from, spot)
end

-- Behind the player, or beside them when there is a wall or no floor. Nil when there is no room on any side.
local function wayBehind(fighter: Fighter, senses: any, behind: number, seconds: number): vector?
    local target = senses.target
    if not target then
        return nil
    end
    if senses.velocity then
        local way = vector.create(senses.velocity.x, 0, senses.velocity.z) * (seconds * BLINK_LEAD)
        local going = target + vector.normalize(way) * math.min(vector.magnitude(way), BLINK_FAR)
        if vector.magnitude(way) > 0.1 and senses.body.isPathClear(target, going) and senses.body.hasFloor(target, going) then
            target = going
        end
    end
    for _, side in SIDES do
        local spot = target + turned(fighter.aim, side) * behind
        if isOpen(fighter, senses, target, spot) then
            return spot
        end
    end
    return nil
end

-- One of three places around the player, picked blindly so that nobody can guess which of them is real.
local function wayAround(fighter: Fighter, senses: any, move: Depths.Move): vector?
    local target, count = senses.target, move.shades :: number
    if not target then
        return nil
    end
    local first = math.min(math.floor(senses.random(0, 1) * count), count - 1)
    for step = first, first + count - 1 do
        local spot = target + turned(fighter.aim, 2 * math.pi * step / count) * move.behind :: number
        if isOpen(fighter, senses, target, spot) then
            return spot
        end
    end
    return nil
end

-- The one safe place: a walk away from the player, nearer when there is no room, and at the worst right where they stand.
local function wayOut(fighter: Fighter, senses: any, far: number): vector
    local target = senses.target
    local first = math.floor(senses.random(0, 1) * HAVEN_SIDES)
    for _, share in { 1, 0.6 } do
        for step = first, first + HAVEN_SIDES - 1 do
            local spot = target + turned(fighter.aim, 2 * math.pi * step / HAVEN_SIDES) * far * share
            if isOpen(fighter, senses, target, spot) then
                return spot
            end
        end
    end
    return target
end

local function shuffled(senses: any): { number }
    local order = { 1, 2, 3 }
    for index = 3, 2, -1 do
        local other = math.min(math.floor(senses.random(0, 1) * index) + 1, index)
        order[index], order[other] = order[other], order[index]
    end
    return order
end

-- When the blow falls.
local function landsIn(move: Depths.Move): number?
    if NO_BLOW[move.shape] then
        return nil
    end
    return move.windup + (if move.shape == "Line" then (move.duration :: number) / 2 else 0)
end

local function begin(fighter: Fighter, senses: any, pose: Pose, now: number, move: Depths.Move)
    local body = senses.body
    body.halt(fighter.id)
    if senses.target and not move.keepsAim then
        fighter.aim = Reach.flatDirection(pose.position, senses.target, fighter.aim)
    end
    body.face(fighter.id, fighter.aim)
    fighter.move, fighter.spacingUntil, fighter.struck = move, nil, false
    fighter.readyAt[move.id] = now + (move.cooldown or 0)
    enter(fighter, "Warning", now + move.windup)
    if move.shape == "Ring" and senses.target then
        local lead = if senses.pressure then senses.pressure.lead else 0
        fighter.spot = Reach.ahead(senses.target, senses.velocity, RING_LEAD, lead)
        body.ring(fighter.id, { center = fighter.spot, radius = move.radius, duration = move.windup, move = move.id, pulls = move.pulls })
    elseif move.shape == "Echo" then
        local order = shuffled(senses)
        fighter.order = order
        body.order(fighter.id, order[1] * 100 + order[2] * 10 + order[3])
    elseif move.shape == "Haven" and senses.target then
        fighter.spot = wayOut(fighter, senses, move.behind :: number)
        body.ring(fighter.id, { center = fighter.spot, radius = move.radius, duration = move.windup, move = move.id })
    elseif move.shape == "Blink" and not move.shades then
        fighter.spot = wayBehind(fighter, senses, move.behind :: number, move.windup)
        if fighter.spot then
            body.ring(fighter.id, { center = fighter.spot, radius = move.radius, duration = move.windup, move = move.id })
        end
    end
    body.pose(fighter.id, move.id)
    senses.tell(fighter.id, move.id, move.windup, fighter.spot, landsIn(move))
end

local function unmask(fighter: Fighter, senses: any)
    if fighter.masked then
        fighter.masked, fighter.unmasked = nil, false
        senses.body.shades(fighter.id, nil)
    end
end

local function recover(fighter: Fighter, senses: any, now: number)
    local move = fighter.move
    enter(fighter, "Recover", now + ((move and move.recover) or fighter.info.recover))
    senses.body.pose(fighter.id, fighter.info.prefix .. (if move and move.opens then "Stuck" else "Recover"))
end

local function isGuarding(fighter: Fighter): boolean
    return fighter.stage == "Warning" and fighter.move ~= nil and fighter.move.shape == "Guard"
end

local function followOf(fighter: Fighter): Depths.Move?
    local follow = fighter.move and fighter.move.follow
    for _, move in fighter.info.moves do
        if follow and move.id == follow and (move.from or 1) <= fighter.phase then
            return move
        end
    end
    return nil
end

local function afterBlow(fighter: Fighter, senses: any, now: number)
    if followOf(fighter) then
        enter(fighter, "Between", now + ((fighter.move and fighter.move.holds) or BETWEEN_SECONDS))
        senses.body.pose(fighter.id, fighter.info.prefix .. "Recover")
    else
        recover(fighter, senses, now)
    end
end

local function choose(fighter: Fighter, senses: any, position: vector, distance: number, now: number): Depths.Move?
    local found: { Depths.Move } = {}
    for _, move in fighter.info.moves do
        if move.shape == "Mend" then
            if fighter.mends < move.most :: number and now >= (fighter.readyAt[move.id] or 0) and senses.isHurt(fighter.id, move.radius, move.share) then
                return move
            end
        elseif move.shape == "Bond" or move.shape == "Rally" then
            if now >= (fighter.readyAt[move.id] or 0) and senses.hasFriend(fighter.id, move.radius, move.shape) then
                return move
            end
        elseif not move.follows and (move.from or 1) <= fighter.phase and distance >= move.minRange and distance <= move.maxRange and now >= (fighter.readyAt[move.id] or 0)
            and (move.shape ~= "Line" or senses.body.isPathClear(position, senses.target)) then
            table.insert(found, move)
        end
    end
    return found[math.min(math.floor(senses.random(0, 1) * #found) + 1, #found)]
end

-- Walks around the player, `radius` away. Turns back at a wall or the end of the floor.
local function around(fighter: Fighter, senses: any, pose: Pose, radius: number, angle: number, speed: number)
    local target = senses.target
    local out = Reach.flatDirection(target, pose.position, -fighter.aim)
    local to = target + turned(out, angle * fighter.side) * radius
    if not senses.body.isPathClear(pose.position, to) or not senses.body.hasFloor(pose.position, to) then
        fighter.side = -fighter.side
        senses.body.halt(fighter.id)
        return
    end
    senses.body.chase(fighter.id, to, speed)
end

local function prowl(fighter: Fighter, senses: any, pose: Pose)
    local radius = fighter.info.prowl
    if radius and senses.target and fighter.hunting then
        around(fighter, senses, pose, radius, PROWL_STEP, fighter.info.moveSpeed)
    end
end

-- Away from the nearest of the others, so that they close a circle around the player instead of standing in a heap.
local function sideAway(fighter: Fighter, senses: any, position: vector): number
    local friend, target = senses.nearestFriend(fighter.id), senses.target
    if not friend then
        return if senses.laneOf(fighter.id) < 0 then -1 else 1
    end
    local own, other = position - target, friend - target
    return if own.x * other.z - own.z * other.x > 0 then -1 else 1
end

-- While it has to wait for its turn. Who carries a shield stays in front of the player and holds them there.
local function holdOn(fighter: Fighter, senses: any, pose: Pose, distance: number)
    if craftOf(fighter, senses) == 0 or fighter.info.shield or distance < ORBIT_NEAR then
        senses.body.halt(fighter.id)
        return
    end
    if not fighter.orbit then
        fighter.orbit = distance
        fighter.side = sideAway(fighter, senses, pose.position)
    end
    around(fighter, senses, pose, fighter.orbit :: number / math.cos(ORBIT_STEP), ORBIT_STEP, fighter.info.moveSpeed * ORBIT_SPEED)
end

-- The pause after an attack. It can be hit there as well, but it is no standing target.
local function rest(fighter: Fighter, senses: any, pose: Pose)
    local distance = if senses.target then vector.magnitude(senses.target - pose.position) else math.huge
    if fighter.restless and fighter.hunting and distance <= ORBIT_FAR then
        holdOn(fighter, senses, pose, distance)
    elseif fighter.orbit then
        -- The player ran off in the middle of it.
        fighter.orbit = nil
        senses.body.halt(fighter.id)
    end
end

-- Shields come straight, the others from both sides and the middle in turn.
local function wayIn(fighter: Fighter, senses: any, position: vector, distance: number, now: number): vector
    local craft, target = craftOf(fighter, senses), senses.target
    if craft == 0 or fighter.info.shield or distance <= Tuning.flankFrom then
        return target
    elseif now >= fighter.routeUntil then
        local width = math.min(distance * 0.8, Tuning.flankWidth) * craft * senses.laneOf(fighter.id)
        fighter.route = Reach.beside(senses.body, position, target, fighter.aim, width)
        fighter.routeUntil = now + ROUTE_SECONDS
    end
    return fighter.route or target
end

local function hunt(fighter: Fighter, senses: any, pose: Pose, now: number)
    local target, body = senses.target, senses.body
    local position = pose.position
    local distance = if target then vector.magnitude(target - position) else math.huge
    fighter.hunting = fighter.hunting or senses.awake == true or distance <= AGGRO_RANGE
    if not target or not fighter.hunting then
        body.halt(fighter.id)
        return
    end
    fighter.aim = Reach.flatDirection(position, target, fighter.aim)
    if fighter.info.keep and distance < fighter.info.keep then
        local back = position - fighter.aim * BACK_LOOK
        fighter.spacingUntil = fighter.spacingUntil or now + SPACING_SECONDS
        if now < fighter.spacingUntil :: number and body.isPathClear(position, back) and body.hasFloor(position, back) then
            body.chase(fighter.id, back, fighter.info.moveSpeed)
            return
        end
    end
    local move = choose(fighter, senses, position, distance, now)
    if move and senses.canTell(move.id, fighter.id, landsIn(move)) then
        begin(fighter, senses, pose, now, move)
    elseif move then
        holdOn(fighter, senses, pose, distance)
    elseif distance > 4 then
        fighter.orbit = nil
        body.chase(fighter.id, wayIn(fighter, senses, position, distance, now), fighter.info.moveSpeed)
    else
        body.halt(fighter.id)
    end
end

local function turnShield(fighter: Fighter, senses: any, position: vector, seconds: number)
    local shield = fighter.info.shield
    if not shield or not senses.target then
        return
    end
    local want = Reach.flatDirection(position, senses.target, fighter.shield)
    local now = fighter.shield
    local gap = math.atan2(now.x * want.z - now.z * want.x, vector.dot(now, want))
    local most = math.rad(shield.turn) * seconds
    fighter.shield = turned(now, math.clamp(gap, -most, most))
end

-- Whether the attack that just went off hits somebody. A dash is checked on its way instead.
local function strikes(fighter: Fighter, move: Depths.Move, target: vector, velocity: vector, position: vector): boolean
    if move.shape == "Fan" then
        return HitShape.inArc(position, fighter.aim, target, move.reach :: number, move.arcDegrees :: number)
    elseif move.shape == "Circle" then
        return vector.magnitude(target - position) <= move.radius :: number
    elseif move.shape == "Ring" and fighter.spot then
        return vector.magnitude(target - fighter.spot) <= move.radius :: number
    elseif move.shape == "Halo" then
        local far = vector.magnitude(target - position)
        return far >= move.inner :: number and far <= move.radius :: number
    elseif move.shape == "Haven" and fighter.spot then
        return vector.magnitude((target - fighter.spot) * vector.create(1, 0, 1)) > move.radius :: number
    elseif move.shape == "Cross" then
        return Reach.inCross(position, fighter.aim, target, move.reach :: number, move.width :: number, move.turn :: number)
    elseif move.shape == "Decree" then
        local speed = vector.magnitude(velocity)
        return if move.rule == "Still" then speed > STANDS else speed < WALKS
    end
    return false
end

-- What happens as a warning ends, apart from the blow itself.
local function goOff(fighter: Fighter, senses: any, move: Depths.Move, position: vector, now: number)
    local body, spot = senses.body, fighter.spot
    if spot then
        body.ring(fighter.id, nil)
    end
    if move.shape == "Mend" then
        fighter.mends += 1
        senses.mend(fighter.id, move.radius, move.share)
    elseif move.shape == "Bond" then
        senses.bond(fighter.id, move.radius, move.share, move.seconds)
        fighter.bondEndsAt, fighter.wounded = now + move.seconds :: number, false
    elseif move.shape == "Rally" then
        senses.rally(fighter.id, move.radius, move.seconds, move.speed, move.force)
    elseif move.shape == "Blink" and move.shades then
        local place = wayAround(fighter, senses, move)
        if place then
            body.warp(fighter.id, place)
            body.shades(fighter.id, { center = senses.target, count = move.shades })
            fighter.masked, fighter.unmasked = move, false
        end
    elseif move.shape == "Beam" then
        table.insert(fighter.waves, { met = {}, center = position, gap = fighter.aim, from = now, move = move })
    elseif move.shape == "Echo" then
        for index, third in fighter.order do
            local gap = turned(fighter.aim, math.rad((third - 1) * THIRD))
            table.insert(fighter.waves, { met = {}, center = position, gap = gap, from = now + (index - 1) * move.seconds :: number, move = move })
        end
    elseif move.shape == "Grid" then
        for color = 0, 1 do
            table.insert(fighter.waves, { met = {}, center = position, gap = fighter.aim, from = now + color * move.seconds :: number, move = move, color = color })
        end
    elseif move.shape == "Rain" or move.shape == "Eclipse" then
        for beat = 0, move.beats :: number - 1 do
            table.insert(fighter.waves, { met = {}, center = position, gap = fighter.aim, from = now + beat * move.seconds :: number, move = move, color = beat % 2 })
        end
    elseif move.shape == "Blink" then
        if spot then
            body.warp(fighter.id, spot)
        end
    elseif move.shape == "Wave" then
        local gap = turned(fighter.aim, math.rad(move.turn :: number))
        table.insert(fighter.waves, { met = {}, center = position, gap = gap, from = now, move = move })
    elseif move.radius and move.shape ~= "Haven" then
        body.burst(fighter.id, spot or position, move.radius)
    end
    local open = move.lingers
    if open and spot then
        fighter.crack = {
            center = spot, radius = move.radius :: number, endsAt = now + open.seconds, nextAt = now + open.every, every = open.every, damage = open.damage,
        }
        body.scar(fighter.id, { center = spot, radius = move.radius, duration = open.seconds })
    end
    fighter.spot = nil
end

-- Whether the floor it broke burns whoever stands on it now. Goes on whatever the enemy itself does.
local function burns(fighter: Fighter, senses: any, now: number): boolean
    local crack = fighter.crack
    if not crack or now < crack.nextAt then
        return false
    elseif now >= crack.endsAt then
        fighter.crack = nil
        senses.body.scar(fighter.id, nil)
        return false
    end
    crack.nextAt += crack.every
    return true
end

-- Whether a ray that turns passes the player between two steps, and whether it has gone all the way.
local function turns(wave: any, target: vector?, now: number, before: number): (boolean, boolean)
    local move = wave.move
    local whole = math.abs(move.arcDegrees)
    local from, to = math.max(before - wave.from, 0) / move.seconds * whole, (now - wave.from) / move.seconds * whole
    if not target then
        return false, to >= whole
    end
    local way = (target - wave.center) * vector.create(1, 0, 1)
    local far, aim = vector.magnitude(way), wave.gap
    if far > move.reach then
        return false, to >= whole
    end
    local angle = math.deg(math.atan2(aim.x * way.z - aim.z * way.x, vector.dot(aim, way)))
    local half = if far > move.width / 2 then math.deg(math.asin(move.width / 2 / far)) else 180
    -- How far the ray has to turn to reach the player, a little before its start counting as less than nothing.
    local turn = (angle - move.turn) * math.sign(move.arcDegrees) % 360
    turn = if turn > 360 - half then turn - 360 else turn
    return turn <= math.min(to, whole) + half and turn >= from - half, to >= whole
end

-- Whether something that goes on by itself has come to `target` by now, and whether it does harm there.
local function meets(wave: any, target: vector, now: number, before: number): (boolean, boolean)
    local move = wave.move
    if move.shape == "Beam" then
        local passes = turns(wave, target, now, before)
        return passes, passes
    end
    local far = vector.magnitude((target - wave.center) * vector.create(1, 0, 1))
    if move.shape == "Echo" then
        return now >= wave.from, HitShape.inArc(wave.center, wave.gap, target, move.radius, THIRD)
    elseif move.shape == "Grid" then
        return now >= wave.from, Reach.tileAt(wave.center, wave.gap, target, move.tile, move.radius) == wave.color
    elseif move.shape == "Eclipse" then
        return now >= wave.from, if wave.color == 0 then far >= move.inner and far <= move.radius else far < move.inner
    elseif move.shape == "Rain" then
        return true, far <= move.radius
    end
    local front = (now - wave.from) / move.seconds * move.radius
    local passes = far <= math.min(front, move.radius) and far > (before - wave.from) / move.seconds * move.radius
    return passes, not HitShape.inArc(wave.center, wave.gap, target, math.huge, move.gap)
end

-- The damage of what passes somebody now. It all goes on whatever the boss does, and each hits everybody once.
local function sweeps(fighter: Fighter, senses: any, now: number, before: number): { [any]: number }
    local damage: { [any]: number } = {}
    local people = Reach.everybody(senses)
    for index = #fighter.waves, 1, -1 do
        local wave = fighter.waves[index]
        local move = wave.move
        if move.shape == "Rain" and not wave.landsAt then
            local target = senses.target
            if now >= wave.from and target then
                wave.center, wave.landsAt = target, now + move.fall :: number
                senses.body.drop(fighter.id, { center = target, radius = move.radius :: number, duration = move.fall :: number, move = move.id })
            end
            continue
        elseif move.shape == "Rain" and now < wave.landsAt :: number then
            continue
        end
        local isOver = if move.shape == "Beam" or move.shape == "Wave" then now - wave.from >= move.seconds :: number else now >= wave.from
        local left = 0
        for _, one in people do
            if not wave.met[one.who] then
                local passes, harms = meets(wave, one.position, now, before)
                if passes then
                    wave.met[one.who] = true
                    damage[one.who] = (damage[one.who] or 0) + (if harms then move.damage else 0)
                else
                    left += 1
                end
            end
        end
        if isOver or (left == 0 and #people > 0) then
            table.remove(fighter.waves, index)
        end
    end
    return damage
end

-- What only the screen of the player needs of a boss.
local function show(fighter: Fighter, body: any, name: string, value: any)
    local tell = body.show :: ((string, string, any) -> ())?
    if tell then
        tell(fighter.id, name, value)
    end
end

local function poiseNeeded(fighter: Fighter, senses: any): number
    local strengthOf = senses.strengthOf :: ((string) -> number)?
    return (fighter.info.poise or math.huge) * (if strengthOf then strengthOf(fighter.id) else 1)
end

-- On the floor, and open. What already goes over the floor by itself goes on.
local function fall(fighter: Fighter, senses: any, now: number)
    senses.body.halt(fighter.id)
    if fighter.spot then
        senses.body.ring(fighter.id, nil)
    end
    unmask(fighter, senses)
    fighter.move, fighter.spot, fighter.dashFrom, fighter.spacingUntil = nil, nil, nil, nil
    fighter.poise = 0
    show(fighter, senses.body, "Poise", 0)
    enter(fighter, "Down", now + (fighter.info.down or 0))
    senses.body.pose(fighter.id, fighter.info.prefix .. "Down")
end

local function endTrial(fighter: Fighter, senses: any, now: number, isWon: boolean)
    fighter.trial = nil
    show(fighter, senses.body, "Trial", nil)
    if isWon then
        fall(fighter, senses, now)
    else
        unmask(fighter, senses)
        wait(fighter, senses, now)
    end
end

-- The next attack of a trial, or its end.
local function goOn(fighter: Fighter, senses: any, pose: Pose, trial: Moves.Trial, now: number)
    if now >= fighter.trialEndsAt then
        endTrial(fighter, senses, now, false)
        return
    elseif trial.helpers then
        if now >= fighter.trialFrom + HELPERS_COME and senses.helpersOf(fighter.id) == 0 then
            endTrial(fighter, senses, now, true)
            return
        end
    elseif fighter.act >= #trial.moves then
        endTrial(fighter, senses, now, trial.word == "Endure")
        return
    end
    local id = trial.moves[fighter.act % #trial.moves + 1]
    for _, move in fighter.info.moves do
        if move.id == id and senses.target and senses.canTell(id, fighter.id, landsIn(move)) then
            fighter.act += 1
            fighter.aim = Reach.flatDirection(pose.position, senses.target, fighter.aim)
            begin(fighter, senses, pose, now, move)
            return
        end
    end
end

-- A boss gets its next phase: it stops whatever it did, and nothing it began goes off any more.
local function breakLoose(fighter: Fighter, senses: any, now: number)
    local body = senses.body
    body.halt(fighter.id)
    if fighter.spot then
        body.ring(fighter.id, nil)
    end
    fighter.phase += 1
    fighter.move, fighter.spot, fighter.dashFrom, fighter.spacingUntil = nil, nil, nil, nil
    for _, wave in fighter.waves do
        if wave.move.shape == "Rain" then
            body.drop(fighter.id, nil)
            break
        end
    end
    table.clear(fighter.waves)
    unmask(fighter, senses)
    enter(fighter, "Breaking", now + (fighter.info.breaks or 0))
    body.pose(fighter.id, fighter.info.prefix .. "Break")
    local trial = if fighter.info.trials then fighter.info.trials[fighter.phase - 1] else nil
    fighter.trial, fighter.act, fighter.trialFrom, fighter.trialEndsAt = trial, 0, now, now + (if trial and trial.seconds then trial.seconds else LONGEST_TRIAL)
    show(fighter, body, "Trial", if trial then trial.word else nil)
    if trial and trial.helpers then
        senses.summon(fighter.id, trial.helpers.kind, trial.helpers.count)
    end
end

-- One phase after the other, however hard the hit was.
local function isFreeToBreak(fighter: Fighter, now: number): boolean
    return fighter.stage ~= "Breaking" or now >= fighter.stageEndsAt
end

-- Moves through at most one stage per step, so a stall can never skip a warning.
local function step(fighter: Fighter, senses: any, pose: Pose, now: number)
    local body, move, target = senses.body, fighter.move, senses.target
    turnShield(fighter, senses, pose.position, math.max(now - fighter.steppedAt, 0))
    local before = fighter.steppedAt
    fighter.steppedAt = now
    if fighter.duePhase > fighter.phase and isFreeToBreak(fighter, now) then
        breakLoose(fighter, senses, now)
        return
    elseif fighter.stage == "Rising" and now < fighter.stageEndsAt then
        if senses.target then
            fighter.aim = Reach.flatDirection(pose.position, senses.target, fighter.aim)
            if vector.dot(fighter.aim, pose.facing) < TURNS_BELOW then
                body.face(fighter.id, fighter.aim)
            end
        end
        return
    elseif fighter.poise >= poiseNeeded(fighter, senses) and not fighter.trial and STANDS_UP[fighter.stage] then
        fall(fighter, senses, now)
        return
    end
    if fighter.info.poise and fighter.poise ~= fighter.poiseShown then
        fighter.poiseShown = fighter.poise
        show(fighter, body, "Poise", math.min(fighter.poise / poiseNeeded(fighter, senses), 1))
    end
    local swept = if #fighter.waves > 0 then sweeps(fighter, senses, now, before) else nil
    local crack = fighter.crack
    local burned = burns(fighter, senses, now)
    local people = Reach.everybody(senses)
    if fighter.bondEndsAt and (fighter.wounded or now >= fighter.bondEndsAt) then
        fighter.bondEndsAt = nil
        senses.unbind(fighter.id)
    end
    local hits: { [any]: boolean } = {}
    if fighter.stage == "Dashing" and move and fighter.dashFrom then
        for _, one in people do
            if not fighter.dashMet[one.who] and Reach.passes(fighter.dashFrom, pose.position, one.position, move.hitRadius :: number) then
                hits[one.who], fighter.dashMet[one.who] = true, true
            end
        end
        fighter.dashFrom = if target then pose.position else fighter.dashFrom
    end
    local answer = if fighter.struck and isGuarding(fighter) and target then followOf(fighter) else nil
    if fighter.masked and fighter.unmasked then
        -- Somebody saw through the trick: nothing comes of it, and it stands there open.
        local trial = fighter.trial
        if trial and trial.word == "Find" then
            endTrial(fighter, senses, now, true)
            return
        end
        fighter.move = fighter.masked
        unmask(fighter, senses)
        body.halt(fighter.id)
        recover(fighter, senses, now)
    elseif answer then
        begin(fighter, senses, pose, now, answer)
    elseif now < fighter.stageEndsAt then
        if fighter.stage == "Waiting" then
            prowl(fighter, senses, pose)
            rest(fighter, senses, pose)
        elseif fighter.stage == "Warning" and move and move.tracks and target and now < fighter.stageEndsAt - move.tracks then
            fighter.spot = target
            body.moveRing(fighter.id, target)
        end
    elseif fighter.stage == "Warning" and move then
        for _, one in people do
            hits[one.who] = strikes(fighter, move, one.position, one.velocity or vector.zero, pose.position)
        end
        if move.shape == "Line" then
            enter(fighter, "Dashing", now + move.duration :: number)
            fighter.dashFrom, fighter.dashMet = pose.position, {}
            body.pose(fighter.id, fighter.info.prefix .. "Recover")
            body.lunge(fighter.id, fighter.aim, move.distance, move.duration)
        elseif move.shape == "Guard" then
            -- Nobody hit it. It lowers its guard and is open.
            recover(fighter, senses, now)
        else
            unmask(fighter, senses)
            goOff(fighter, senses, move, pose.position, now)
            afterBlow(fighter, senses, now)
        end
    elseif fighter.stage == "Dashing" then
        body.halt(fighter.id)
        fighter.dashFrom = nil
        afterBlow(fighter, senses, now)
    elseif fighter.stage == "Between" then
        local follow = followOf(fighter)
        if follow and target then
            begin(fighter, senses, pose, now, follow)
        else
            recover(fighter, senses, now)
        end
    elseif fighter.trial then
        goOn(fighter, senses, pose, fighter.trial, now)
    elseif fighter.stage == "Recover" or fighter.stage == "Staggered" or fighter.stage == "Breaking" or fighter.stage == "Down" or fighter.stage == "Rising" then
        wait(fighter, senses, now)
    else
        fighter.stage = "Hunting"
        hunt(fighter, senses, pose, now)
    end
    -- Last, because a hit can end the encounter and remove it.
    for _, one in people do
        local who = one.who
        if hits[who] and move then
            senses.hit(fighter.id, FloorScaling.damage(move.damage, fighter.floor), not NO_PARRY[move.shape], who)
        end
        if swept and (swept[who] or 0) > 0 then
            senses.hit(fighter.id, FloorScaling.damage(swept[who], fighter.floor), false, who)
        end
        if burned and crack and vector.magnitude(one.position - crack.center) <= crack.radius then
            senses.hit(fighter.id, FloorScaling.damage(crack.damage, fighter.floor), false, who)
        end
    end
end

local function stagger(fighter: Fighter, body: any, seconds: number, now: number): boolean
    if not fighter.info.staggers then
        -- A parry does not stop it, but so many bring it down.
        if fighter.info.poise and now >= fighter.poiseAt and not fighter.trial and STANDS_UP[fighter.stage] then
            fighter.poise += 1
            fighter.poiseAt = now + PARRY_SPACE
        end
        return false
    end
    body.halt(fighter.id)
    if fighter.spot then
        body.ring(fighter.id, nil)
    end
    fighter.move, fighter.spot, fighter.dashFrom, fighter.spacingUntil = nil, nil, nil, nil
    enter(fighter, "Staggered", now + seconds)
    body.pose(fighter.id, "Stagger")
    return true
end

-- A shield is up only while it hunts and waits.
local function damageTaken(fighter: Fighter, position: vector, from: vector?): number
    if isGuarding(fighter) and from and fighter.move then
        return if HitShape.inArc(position, fighter.aim, from, math.huge, 180) then fighter.move.share :: number else 1
    end
    if fighter.info.phases then
        if fighter.stage == "Breaking" or fighter.stage == "Rising" or fighter.trial or fighter.duePhase > fighter.phase then
            return 0
        elseif fighter.stage == "Down" then
            return DOWN_SHARE
        end
        local opens = if fighter.stage == "Recover" and fighter.move then fighter.move.opens else nil
        return opens or fighter.info.armor or 1
    end
    local shield = fighter.info.shield
    if not shield or not from or (fighter.stage ~= "Hunting" and fighter.stage ~= "Waiting") then
        return 1
    end
    return if HitShape.inArc(position, fighter.shield, from, math.huge, shield.arcDegrees) then shield.share else 1
end

local function damaged(fighter: Fighter, health: number)
    fighter.struck, fighter.wounded = isGuarding(fighter), true
    fighter.unmasked = fighter.masked ~= nil
    local phases: { number } = fighter.info.phases or {}
    for index, share in phases do
        if health <= FloorScaling.health(fighter.info.maxHealth, fighter.floor) * share then
            fighter.duePhase = math.max(fighter.duePhase, index + 1)
        end
    end
    if fighter.info.poise then
        local share = health / FloorScaling.health(fighter.info.maxHealth, fighter.floor)
        if fighter.stage == "Rising" and share < 1 then
            -- It was here before and comes back with its player.
            fighter.stageEndsAt = fighter.steppedAt
        elseif STANDS_UP[fighter.stage] and not fighter.trial and fighter.duePhase <= fighter.phase then
            -- One blow never counts for more than a parry.
            fighter.poise += math.clamp((fighter.share - share) * BLOWS, 0, 1)
        end
        fighter.share = share
    end
end

local function phaseOf(fighter: Fighter): number
    return fighter.phase
end

-- What EnemyService needs of an enemy (Kinds.Kind).
local function from(info: Depths.Info)
    return table.freeze({
        isBoss = info.phases ~= nil,
        maxHealth = function(floor: number): number
            return FloorScaling.health(info.maxHealth, floor)
        end,
        new = function(id: string, senses: any, now: number, floor: number): Fighter
            local ahead = vector.create(0, 0, -1)
            local fighter: Fighter = {
                id = id, info = info, floor = floor, stage = "Waiting", stageEndsAt = now, aim = ahead, hunting = false, move = nil,
                readyAt = {}, spot = nil, dashFrom = nil, dashMet = {}, shield = ahead, steppedAt = now, side = 1, spacingUntil = nil,
                route = nil, routeUntil = now, orbit = nil, restless = false,
                mends = 0, struck = false, crack = nil, bondEndsAt = nil, wounded = false,
                phase = 1, duePhase = 1, waves = {}, order = { 1, 2, 3 }, masked = nil, unmasked = false,
                poise = 0, share = 1, poiseAt = now, poiseShown = -1, trial = nil, act = 0, trialEndsAt = now, trialFrom = now,
            }
            if info.rise then
                enter(fighter, "Rising", now + info.rise)
                senses.body.pose(id, info.prefix .. "Rise")
            else
                wait(fighter, senses, now)
            end
            return fighter
        end,
        step = step, stagger = stagger, damageTaken = damageTaken, damaged = damaged, phase = phaseOf,
    })
end

local function kind(name: string)
    return from(Depths[name])
end

return table.freeze({ kind = kind, from = from, begin = begin })
