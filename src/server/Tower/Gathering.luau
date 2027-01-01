--!strict
-- Who waits for a team. No Roblox. The tower, Limitless and the lobby each have one; they give it their ways to play and
-- start a team when it is complete.
-- A team is open to anybody until it is full. Its owner, who was there first, can lock it: then the others stand at its door
-- and have to ask (Joshua, 2027-01-01). A locked team keeps nobody from starting another one for the same way to play.
local Gathering = {}

type Player = any
export type Result = { ok: true } | { ok: false, reason: any }
-- "Locked": may ask. "Asked": waits for the answer. "Refused": this team said no.
export type Door = "Locked" | "Asked" | "Refused"
export type Waiting = {
    mode: string, count: number, size: number,
    owner: Player, isOwner: boolean, isLocked: boolean,
    -- Set for somebody outside. `count` is then that of the team inside.
    door: Door?,
    -- Who wants to come in, for the owner only.
    asks: Player?,
}
export type Hooks = {
    -- How many players a way to play takes.
    sizes: { [string]: number },
    -- The player may start: a profile and a power are there.
    isReady: (player: Player) -> boolean,
    -- The player has a living character now.
    hasBody: (player: Player) -> boolean,
    -- What an answer calls the player. Without it the UserId.
    idOf: ((player: Player) -> any)?,
    -- nil when the player does not wait any more.
    onWaiting: (player: Player, waiting: Waiting?) -> (),
    start: (team: { Player }, mode: string) -> Result,
}
export type Gathering = {
    Join: (player: Player, mode: string) -> Result,
    -- False when the player did not wait.
    Leave: (player: Player) -> boolean,
    -- "Lock", "Unlock", "Ask", "Own", "Yes:<id>" or "No:<id>", see isAct.
    Act: (player: Player, act: string) -> Result,
    Step: () -> (),
}
type Guest = { player: Player, state: Door }
-- members[1] owns it.
type Team = { mode: string, members: { Player }, isLocked: boolean, guests: { Guest }, refused: { [Player]: boolean } }

local PLAIN: { [string]: boolean } = { Lock = true, Unlock = true, Ask = true, Own = true }

-- The player's words come in the same field as a way to play.
function Gathering.isAct(word: any): boolean
    return type(word) == "string" and (PLAIN[word] == true or string.match(word, "^Yes:.") ~= nil or string.match(word, "^No:.") ~= nil)
end

function Gathering.new(hooks: Hooks): Gathering
    local sizes = hooks.sizes
    local teams: { Team } = {}
    local service = {}

    local function fail(reason: string): Result
        return { ok = false, reason = reason }
    end

    -- The team they are in, or at whose door they stand.
    local function find(player: Player): (Team?, Guest?)
        for _, team in teams do
            if table.find(team.members, player) then
                return team, nil
            end
            for _, guest in team.guests do
                if guest.player == player then
                    return team, guest
                end
            end
        end
        return nil, nil
    end

    local function hasRoom(team: Team): boolean
        return #team.members < sizes[team.mode]
    end

    local function tell(mode: string)
        for _, team in teams do
            if team.mode ~= mode then
                continue
            end
            local owner = team.members[1]
            local asks: Player? = nil
            for _, guest in team.guests do
                if guest.state == "Asked" and asks == nil then
                    asks = guest.player
                end
            end
            local function how(player: Player, door: Door?): Waiting
                return {
                    mode = mode, count = #team.members, size = sizes[mode], owner = owner, isOwner = player == owner, isLocked = team.isLocked,
                    door = door, asks = if player == owner then asks else nil,
                }
            end
            for _, player in team.members do
                hooks.onWaiting(player, how(player, nil))
            end
            for _, guest in team.guests do
                hooks.onWaiting(guest.player, how(guest.player, guest.state))
            end
        end
    end

    local function make(player: Player, mode: string, isLocked: boolean)
        local team: Team = { mode = mode, members = { player }, isLocked = isLocked, guests = {}, refused = {} }
        table.insert(teams, team)
    end

    -- Into an open team, else to the door of a locked one, else a team of their own.
    local function place(player: Player, mode: string, skipsDoors: boolean)
        for _, team in teams do
            if team.mode == mode and not team.isLocked and hasRoom(team) then
                table.insert(team.members, player)
                return
            end
        end
        for _, team in teams do
            if not skipsDoors and team.mode == mode and team.isLocked and hasRoom(team) and not team.refused[player] then
                local guest: Guest = { player = player, state = "Locked" }
                table.insert(team.guests, guest)
                return
            end
        end
        make(player, mode, false)
    end

    local function takeOut(player: Player): string?
        local team, guest = find(player)
        if not team then
            return nil
        elseif guest then
            table.remove(team.guests, table.find(team.guests, guest))
        else
            table.remove(team.members, table.find(team.members, player))
        end
        return team.mode
    end

    -- After any change: nobody stands at the door of a team that is open, full or gone, and open teams become one.
    local function settle(mode: string)
        local homeless: { Player } = {}
        for index = #teams, 1, -1 do
            local team = teams[index]
            if team.mode ~= mode then
                continue
            end
            if #team.members == 0 or not team.isLocked or not hasRoom(team) then
                for place, guest in team.guests do
                    table.insert(homeless, place, guest.player)
                end
                team.guests = {}
            end
            if #team.members == 0 then
                table.remove(teams, index)
            end
        end
        for index, team in teams do
            for other = #teams, index + 1, -1 do
                local later = teams[other]
                if team.mode ~= mode or later.mode ~= mode or team.isLocked or later.isLocked then
                    continue
                end
                while hasRoom(team) and #later.members > 0 do
                    table.insert(team.members, table.remove(later.members, 1))
                end
                if #later.members == 0 then
                    table.remove(teams, other)
                end
            end
        end
        for _, player in homeless do
            place(player, mode, false)
        end
    end

    -- Somebody from another open team takes the place of a body that does not come.
    local function swap(team: Team)
        for place, missing in team.members do
            if hooks.hasBody(missing) then
                continue
            end
            for _, other in teams do
                if other == team or other.mode ~= team.mode or other.isLocked then
                    continue
                end
                for index, player in other.members do
                    if hooks.hasBody(player) then
                        team.members[place], other.members[index] = player, missing
                        break
                    end
                end
                if team.members[place] ~= missing then
                    break
                end
            end
        end
    end

    -- Starts a full team. A new body takes a moment to load, and until then the whole team waits.
    local function begin(team: Team): Result?
        if hasRoom(team) then
            return nil
        elseif not team.isLocked then
            swap(team)
        end
        for _, player in team.members do
            if not hooks.hasBody(player) then
                return nil
            end
        end
        table.remove(teams, table.find(teams, team))
        for _, player in team.members do
            hooks.onWaiting(player, nil)
        end
        tell(team.mode)
        return hooks.start(team.members, team.mode)
    end

    -- `player` gets the answer of the team they are in.
    local function finish(mode: string, player: Player): Result
        settle(mode)
        tell(mode)
        local answer: Result = { ok = true }
        for _, team in table.clone(teams) do
            if team.mode == mode then
                local result = begin(team)
                if result and table.find(team.members, player) then
                    answer = result
                end
            end
        end
        return answer
    end

    function service.Leave(player: Player): boolean
        local mode = takeOut(player)
        if mode then
            hooks.onWaiting(player, nil)
            finish(mode, player)
        end
        return mode ~= nil
    end

    function service.Join(player: Player, mode: string): Result
        if sizes[mode] == 1 then
            service.Leave(player)
            return hooks.start({ player }, mode)
        end
        local team = find(player)
        if team and team.mode == mode then
            return fail("Duplicate")
        end
        service.Leave(player)
        -- A profile or a character can be gone by now.
        for _, one in table.clone(teams) do
            for _, member in table.clone(one.members) do
                if one.mode == mode and not hooks.isReady(member) then
                    service.Leave(member)
                end
            end
        end
        place(player, mode, false)
        return finish(mode, player)
    end

    function service.Act(player: Player, act: string): Result
        local team, guest = find(player)
        if not team or not Gathering.isAct(act) then
            return fail("WrongPhase")
        end
        local mode = team.mode
        local isOwner = team.members[1] == player
        if act == "Ask" then
            if not guest or guest.state ~= "Locked" then
                return fail("WrongPhase")
            end
            guest.state = "Asked"
        elseif act == "Own" then
            -- From the door to anybody else who plays this. Out of a team it is to be among friends, so it is locked.
            if isOwner then
                return fail("WrongPhase")
            end
            takeOut(player)
            if guest then
                place(player, mode, true)
            else
                make(player, mode, true)
            end
        elseif not isOwner then
            return fail("WrongPhase")
        elseif act == "Lock" or act == "Unlock" then
            team.isLocked = act == "Lock"
            if not team.isLocked then
                -- Before open teams are put together, so who stood here first comes in first.
                while hasRoom(team) and #team.guests > 0 do
                    table.insert(team.members, (table.remove(team.guests, 1) :: Guest).player)
                end
            end
        else
            local word, id = string.match(act, "^(%a+):(.+)$")
            local asker: Guest? = nil
            local idOf = hooks.idOf
            for _, one in team.guests do
                local name = if idOf then idOf(one.player) else one.player.UserId
                if one.state == "Asked" and tostring(name) == id then
                    asker = one
                end
            end
            if not asker then
                return fail("WrongPhase")
            elseif word == "Yes" then
                table.remove(team.guests, table.find(team.guests, asker))
                table.insert(team.members, asker.player)
            else
                asker.state = "Refused"
                team.refused[asker.player] = true
            end
        end
        return finish(mode, player)
    end

    function service.Step()
        for _, team in table.clone(teams) do
            begin(team)
        end
    end

    return service
end

return table.freeze(Gathering)
