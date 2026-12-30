--!strict
-- Which enemy's model loads next. No Roblox instances. StalkerSkin does the loading.
type Stage = "Waiting" | "Loading" | "Ready" | "Failed"
export type Queue = {
    -- The enemies of this floor and the next ones. They go before everybody wanted earlier.
    want: (names: { string }) -> (),
    -- An enemy that stands here without its model. Cheap enough for every frame. True the first time.
    need: (name: string) -> boolean,
    take: () -> string?,
    done: (name: string, ok: boolean) -> (),
    isReady: (name: string) -> boolean,
}

local function new(): Queue
    local stages: { [string]: Stage } = {}
    local waiting: { string } = {}

    local function want(names: { string })
        local first: { string } = {}
        for _, name in names do
            local stage = stages[name]
            if stage ~= "Ready" and stage ~= "Loading" then
                stages[name] = "Waiting"
                table.insert(first, name)
            end
        end
        for _, name in waiting do
            if not table.find(first, name) then
                table.insert(first, name)
            end
        end
        waiting = first
    end

    local function need(name: string): boolean
        if stages[name] then
            return false
        end
        want({ name })
        return true
    end

    local function take(): string?
        local name = table.remove(waiting, 1)
        if name then
            stages[name] = "Loading"
        end
        return name
    end

    local function done(name: string, ok: boolean)
        stages[name] = if ok then "Ready" else "Failed"
    end

    return {
        want = want, need = need, take = take, done = done,
        isReady = function(name: string): boolean
            return stages[name] == "Ready"
        end,
    }
end

return table.freeze({ new = new })
