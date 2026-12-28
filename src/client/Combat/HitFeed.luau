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
    health: number?,
    mana: number,
    parryingSince: number?,
}
type Run = { runId: string, phase: string, enemies: { { enemyId: string, health: number } } }
type State = { health: number, mana: number, isParrying: boolean }

local function new(): Feed
    return { runId = nil, enemies = {}, health = nil, mana = 0, parryingSince = nil }
end

local function run(feed: Feed, update: Run): { Hit }
    local known: { [string]: number } = if feed.runId == update.runId then feed.enemies else {}
    local health: { [string]: number } = {}
    for _, enemy in update.enemies do
        health[enemy.enemyId] = enemy.health
    end
    feed.runId = update.runId
    feed.enemies = health
    local hits: { Hit } = {}
    -- A defeat also empties the list.
    if update.phase == "Defeat" then
        return hits
    end
    for enemyId, before in known do
        local after = health[enemyId] or 0
        if after < before then
            table.insert(hits, { enemyId = enemyId, damage = before - after, killed = after <= 0 })
        end
    end
    return hits
end

-- The kills that ended the floor, from the first update after combat. Empty for every other update.
local function finalKills(update: Run, hits: { Hit }): { Hit }
    local last: { Hit } = {}
    if update.phase == "Securing" or update.phase == "Cleared" then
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

return table.freeze({ new = new, run = run, finalKills = finalKills, state = state })
