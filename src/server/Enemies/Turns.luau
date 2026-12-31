--!strict
-- Whose turn it is to attack. In a crowd the quickest to ask would get every free moment and somebody would never attack, so
-- who was ready for long enough and got no turn has the next one. Decides only; what makes a moment free is not its matter.

-- An enemy that did not ask for this long is not ready: the player is out of its reach, or it was staggered.
local ASKS_WITHIN = 0.25

type Wait = { since: number, askedAt: number }
export type Turns = {
    -- Whether this one may attack now. Every enemy that is ready asks on every step.
    ask: (enemyId: string, isFree: boolean, now: number) -> boolean,
    -- It is dead.
    forget: (enemyId: string) -> (),
}

local function new(patience: number): Turns
    -- Who was ready and might not since its last turn. `since` moves on by the time it was not ready and stands still
    -- otherwise: two who each believed the other to be first would hold up everybody.
    local queue: { [string]: Wait } = {}

    -- Whether somebody else is ready now, and has waited for so long that the next free moment is theirs.
    local function isBehind(since: number, now: number): boolean
        for _, other in queue do
            if other.since < since and now - other.since >= patience and now - other.askedAt <= ASKS_WITHIN then
                return true
            end
        end
        return false
    end

    return {
        ask = function(enemyId: string, isFree: boolean, now: number): boolean
            local own: Wait = queue[enemyId] or { since = now, askedAt = now }
            if now - own.askedAt > ASKS_WITHIN then
                own.since += now - own.askedAt
            end
            own.askedAt = now
            queue[enemyId] = own
            if isFree and not isBehind(own.since, now) then
                queue[enemyId] = nil
                return true
            end
            return false
        end,
        forget = function(enemyId: string)
            queue[enemyId] = nil
        end,
    }
end

return table.freeze({ new = new })
