--!strict
-- Works out what to show from the server's own updates. A hit is lost enemy health and nothing else, so a swing
-- that missed never looks like it landed. The caller supplies `now` from one clock.

-- A parry window that closes earlier than this was used up by a hit.
local PARRY_USED = 0.15
-- A successful parry pays back 8 mana. Regeneration never adds this much between two updates.
local PARRY_MANA = 5

export type Hit = { enemyId: string, damage: number, killed: boolean }
export type Feed = {
    runId: string?,
    enemies: { [string]: number },
    -- The most health of each. A boss gets less when a teammate falls, and nobody hit it then.
    most: { [string]: number },
    boss: string?,
    health: number?,
    mana: number,
    parryingSince: number?,
}
type Run = { runId: string, phase: string, enemies: { { enemyId: string, health: number, maxHealth: number?, isBoss: boolean? } } }
type State = { health: number, mana: number, isParrying: boolean }

local function new(): Feed
    return { runId = nil, enemies = {}, most = {}, boss = nil, health = nil, mana = 0, parryingSince = nil }
end

-- What an enemy had before, if its most health has changed since. The server rounds, so a point either way is nothing.
local function carried(before: number, after: number, most: number?, newMost: number?): number
    if not most or not newMost or most == newMost or most <= 0 then
        return before
    end
    local now = before * newMost / most
    return if math.abs(now - after) <= 1 then after else math.round(now)
end

-- `isGone` says which enemies left together with a fallen teammate.
local function run(feed: Feed, update: Run, isGone: ((enemyId: string) -> boolean)?): { Hit }
    local known: { [string]: number } = if feed.runId == update.runId then feed.enemies else {}
    local health: { [string]: number }, most: { [string]: number } = {}, {}
    local wasMost: { [string]: number } = feed.most
    local wasBoss, boss = if feed.runId == update.runId then feed.boss else nil, nil :: string?
    for _, enemy in update.enemies do
        health[enemy.enemyId] = enemy.health
        most[enemy.enemyId] = enemy.maxHealth or enemy.health
        boss = if enemy.isBoss then enemy.enemyId else boss
    end
    feed.boss = boss
    feed.runId = update.runId
    feed.enemies = health
    feed.most = most
    local hits: { Hit } = {}
    -- A defeat also empties the list.
    if update.phase == "Defeat" then
        return hits
    end
    for enemyId, had in known do
        local after = health[enemyId] or 0
        local before = if update.enemies[1] and update.enemies[1].maxHealth then carried(had, after, wasMost[enemyId], most[enemyId]) else had
        -- The helpers of a boss fall with it. Nobody hit them.
        local fellAlong = wasBoss ~= nil and (health[wasBoss] or 0) <= 0 and enemyId ~= wasBoss
        if after < before and not fellAlong and not (after <= 0 and isGone and isGone(enemyId)) then
            table.insert(hits, { enemyId = enemyId, damage = before - after, killed = after <= 0 })
        end
    end
    return hits
end

-- The kills that ended the floor, from the update that says it is cleared. Empty for every other update.
local function finalKills(update: Run, hits: { Hit }): { Hit }
    local last: { Hit } = {}
    if update.phase == "Cleared" then
        for _, hit in hits do
            if hit.killed then
                table.insert(last, hit)
            end
        end
    end
    return last
end

local function state(feed: Feed, update: State, now: number): { damage: number, parried: boolean }
    local damage = math.max(0, (feed.health or update.health) - update.health)
    local since = feed.parryingSince
    local parried = since ~= nil
        and not update.isParrying
        and damage == 0
        and (now - since < PARRY_USED or update.mana - feed.mana >= PARRY_MANA)
    feed.parryingSince = if update.isParrying then since or now else nil
    feed.health = update.health
    feed.mana = update.mana
    return { damage = damage, parried = parried }
end

-- The enemies of one player share the first part of their ID with nobody else: "run:room:1", "run:room#2:1".
local function belongs(enemyId: string, part: string): boolean
    return string.sub(enemyId, 1, #part + 1) == part .. ":" and string.find(enemyId, ":", #part + 2, true) == nil
end

return table.freeze({ new = new, run = run, carried = carried, belongs = belongs, finalKills = finalKills, state = state })
