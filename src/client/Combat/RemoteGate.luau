--!strict
-- Combat keys cannot send until CombatAction loads. Warn once, then stay quiet while the wait retries.
export type Gate = {
    warnedPress: boolean,
    warnedLoad: { [string]: boolean },
}

local function new(): Gate
    return { warnedPress = false, warnedLoad = {} }
end

-- True the first time a press finds no remote.
local function missing(gate: Gate): boolean
    if gate.warnedPress then
        return false
    end
    gate.warnedPress = true
    return true
end

-- True the first time this remote fails to load.
local function loadFailed(gate: Gate, name: string): boolean
    if gate.warnedLoad[name] then
        return false
    end
    gate.warnedLoad[name] = true
    return true
end

return table.freeze({ new = new, missing = missing, loadFailed = loadFailed })
