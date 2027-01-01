--!strict
-- The Sanctuary, the first room of the campaign. No Roblox. A team comes in from the lobby, whoever has no power yet gets one
-- at the altar, and the gate takes them up together. After a run they are back here, so another try is a walk to the gate.
type Player = any
type Result = { ok: true } | { ok: false, reason: any }
export type Room = "Lobby" | "Sanctuary"
export type World = {
    now: () -> number,
    hasPower: (player: Player) -> boolean,
    -- False while the character is missing. `place` is the player's number in the team.
    enter: (player: Player, place: number) -> boolean,
    isAtGate: (player: Player) -> boolean,
    isInRun: (player: Player) -> boolean,
    -- Gives the player a new body in the room that `onRoom` named last.
    spawn: (player: Player) -> (),
    -- Begins a run on the first floor.
    start: (team: { Player }) -> Result,
    onRoom: (player: Player, room: Room) -> (),
    -- Back to the lobby because they wanted to.
    onLeft: (player: Player) -> (),
    -- Why the gate does not take somebody who stands in it: a teammate has no power yet, or is not there. nil when it does.
    onWait: (player: Player, reason: ("Power" | "Team")?) -> (),
    -- The gate takes the player now. Their screen shows it, and the floor begins after `seconds`.
    cross: (player: Player, seconds: number) -> (),
}
-- `calledAt` is when the first one stepped into the gate, `crossesAt` when those who go in are through. `key` is the run that a team came back from.
type Group = { key: string?, members: { Player }, calledAt: number?, crossesAt: number?, retryAt: number }

-- How long the gate waits for the others, and before a floor that did not open is tried again. Provisional.
local CALL_SECONDS, RETRY_SECONDS = 8, 1
-- From the moment the gate takes the team to the first floor: the walk through the passage into the light.
local CROSS_SECONDS = 1.6

local Hall = { CALL_SECONDS = CALL_SECONDS, CROSS_SECONDS = CROSS_SECONDS }

function Hall.new(world: World)
    local groups: { Group } = {}
    local waits: { [Player]: ("Power" | "Team")? } = {}
    local service = {}

    local function setWait(player: Player, reason: ("Power" | "Team")?)
        if waits[player] ~= reason then
            waits[player] = reason
            world.onWait(player, reason)
        end
    end

    local function groupOf(player: Player): (Group?, number?)
        for _, group in groups do
            local index = table.find(group.members, player)
            if index then
                return group, index
            end
        end
        return nil, nil
    end

    local function take(player: Player): boolean
        local group, index = groupOf(player)
        if not group or not index then
            return false
        end
        setWait(player, nil)
        table.remove(group.members, index)
        if #group.members == 0 then
            table.remove(groups, table.find(groups, group))
        end
        return true
    end

    local function add(group: Group, player: Player)
        take(player)
        if not table.find(groups, group) then
            table.insert(groups, group)
        end
        table.insert(group.members, player)
        world.onRoom(player, "Sanctuary")
    end

    function service.IsIn(player: Player): boolean
        return groupOf(player) ~= nil
    end

    -- From the lobby. Whoever cannot come in stays there.
    function service.Enter(team: { Player }): Result
        local group: Group = { key = nil, members = {}, calledAt = nil, crossesAt = nil, retryAt = 0 }
        for place, player in team do
            if world.enter(player, place) then
                add(group, player)
            end
        end
        return if #group.members > 0 then { ok = true } else { ok = false, reason = "Unavailable" }
    end

    -- After a run. The players of one run are a team again.
    function service.Return(player: Player, key: string)
        local group: Group? = nil
        for _, other in groups do
            group = if other.key == key then other else group
        end
        add(group or { key = key, members = {}, calledAt = nil, crossesAt = nil, retryAt = 0 }, player)
    end

    -- Back to the lobby. False when the player is not here.
    function service.Leave(player: Player): boolean
        if not take(player) then
            return false
        end
        world.onRoom(player, "Lobby")
        world.spawn(player)
        world.onLeft(player)
        return true
    end

    function service.HandlePlayerLeaving(player: Player)
        take(player)
    end

    local function step(group: Group)
        local now = world.now()
        local team: { Player } = {}
        local isMissingPower = false
        for _, player in group.members do
            isMissingPower = isMissingPower or not world.hasPower(player)
            if world.isAtGate(player) then
                table.insert(team, player)
            end
        end
        for _, player in group.members do
            -- Whoever has no power sees the altar and needs no word about it.
            local isStuck = table.find(team, player) ~= nil and world.hasPower(player) and (isMissingPower or #team < #group.members)
            setWait(player, if not isStuck then nil elseif isMissingPower then "Power" else "Team")
        end
        if isMissingPower or #team == 0 then
            group.calledAt, group.crossesAt = nil, nil
            return
        end
        local calledAt = group.calledAt or now
        group.calledAt = calledAt
        local crossesAt = group.crossesAt
        if not crossesAt then
            if now < group.retryAt or (#team < #group.members and now < calledAt + CALL_SECONDS) then
                return
            end
            group.crossesAt = now + CROSS_SECONDS
            for _, player in team do
                world.cross(player, CROSS_SECONDS)
            end
            return
        elseif now < crossesAt then
            return
        end
        group.crossesAt = nil
        if not world.start(team).ok then
            group.retryAt = now + RETRY_SECONDS
            return
        end
        group.calledAt = nil
        for _, player in team do
            if world.isInRun(player) then
                take(player)
            end
        end
    end

    function service.Step()
        for _, group in table.clone(groups) do
            step(group)
        end
    end

    return service
end

return table.freeze(Hall)
