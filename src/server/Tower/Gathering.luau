--!strict
-- Who waits for a team. No Roblox. The tower, Limitless and the lobby each have one; they give it their ways to play and
-- start a team when it is complete.
local Gathering = {}

type Player = any
export type Result = { ok: true } | { ok: false, reason: any }
export type Waiting = { mode: string, count: number, size: number }
export type Hooks = {
    -- How many players a way to play takes.
    sizes: { [string]: number },
    -- The player may start: a profile and a power are there.
    isReady: (player: Player) -> boolean,
    -- The player has a living character now.
    hasBody: (player: Player) -> boolean,
    -- nil when the player does not wait any more.
    onWaiting: (player: Player, waiting: Waiting?) -> (),
    start: (team: { Player }, mode: string) -> Result,
}
export type Gathering = {
    Join: (player: Player, mode: string) -> Result,
    -- False when the player did not wait.
    Leave: (player: Player) -> boolean,
    Step: () -> (),
}

function Gathering.new(hooks: Hooks): Gathering
    local sizes = hooks.sizes
    local lines: { [string]: { Player } } = {}
    local service = {}

    -- Tells everybody who waits for the same team how many they are.
    local function tell(mode: string)
        for _, player in lines[mode] do
            hooks.onWaiting(player, { mode = mode, count = math.min(#lines[mode], sizes[mode]), size = sizes[mode] })
        end
    end

    -- Starts the first players who can come in, once they are enough. A new body takes a moment to load, and until then
    -- the whole team waits. Whoever is left over waits for the next team.
    local function gather(mode: string): Result
        local line, size = lines[mode], sizes[mode]
        local team: { Player } = {}
        for _, player in line do
            if #team < size and hooks.hasBody(player) then
                table.insert(team, player)
            end
        end
        if #team < size then
            return { ok = true }
        end
        for _, player in team do
            table.remove(line, table.find(line, player))
            hooks.onWaiting(player, nil)
        end
        tell(mode)
        return hooks.start(team, mode)
    end

    function service.Leave(player: Player): boolean
        for mode, players in lines do
            local index = table.find(players, player)
            if index then
                table.remove(players, index)
                hooks.onWaiting(player, nil)
                tell(mode)
                return true
            end
        end
        return false
    end

    function service.Join(player: Player, mode: string): Result
        if sizes[mode] == 1 then
            service.Leave(player)
            return hooks.start({ player }, mode)
        end
        local line: { Player } = lines[mode] or {}
        lines[mode] = line
        if table.find(line, player) then
            return { ok = false, reason = "Duplicate" }
        end
        service.Leave(player)
        table.insert(line, player)
        for index = #line, 1, -1 do
            -- A profile or a character can be gone by now.
            if not hooks.isReady(line[index]) then
                service.Leave(line[index])
            end
        end
        tell(mode)
        return gather(mode)
    end

    function service.Step()
        for mode, line in lines do
            if #line >= sizes[mode] then
                gather(mode)
            end
        end
    end

    return service
end

return table.freeze(Gathering)
