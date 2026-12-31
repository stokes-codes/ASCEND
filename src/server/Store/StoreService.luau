--!strict
-- Who owns what from the Robux shop, and what they wear. No Roblox instances: the shop and the clock are passed in.
-- Roblox is the only one who says what is owned. A free trial can end, so it is asked again whenever something is put on.
type Player = any
-- The same two as in shared/Store, which this folder cannot reach.
export type Look = { slot: string, main: { number }, core: { number } }
export type Pass = { id: string, name: string, line: string, passId: number, gives: { string } }
export type World = {
    passes: { Pass },
    looks: { [string]: Look },
    -- A test place gives away what has no pass yet.
    isFree: boolean,
    -- Can take a while, and can fail.
    ownsPass: (player: Player, passId: number) -> boolean,
    prompt: (player: Player, passId: number) -> (),
    isHere: (player: Player) -> boolean,
    wait: (seconds: number) -> (),
    -- `owned` holds pass IDs in the order of the shop, `worn` a look by slot.
    onChanged: (player: Player, owned: { string }, worn: { [string]: string }) -> (),
}
export type Result = { ok: boolean, reason: string? }
type State = { owned: { [string]: boolean }, worn: { [string]: string } }

local ACTIONS = { Buy = true, Wear = true, TakeOff = true }
local LONGEST_ID = 40
-- Roblox can need a moment until a new purchase shows. After the last wait the player gets it on the next visit.
local CONFIRM_WAITS = { 0, 1, 3, 6, 10 }

local function parse(payload: any): { action: string, id: string }?
    if type(payload) ~= "table" then
        return nil
    end
    local action, id = payload.action, payload.id
    if type(action) ~= "string" or not ACTIONS[action] or type(id) ~= "string" or #id > LONGEST_ID then
        return nil
    end
    for key in payload do
        if key ~= "action" and key ~= "id" then
            return nil
        end
    end
    return { action = action, id = id }
end

local function new(world: World)
    local states: { [Player]: State } = {}
    local byId: { [string]: Pass } = {}
    for _, pass in world.passes do
        byId[pass.id] = pass
    end

    local function tell(player: Player, state: State)
        local owned: { string } = {}
        for _, pass in world.passes do
            if state.owned[pass.id] then
                table.insert(owned, pass.id)
            end
        end
        world.onChanged(player, owned, table.clone(state.worn))
    end

    local function takeOff(state: State, pass: Pass)
        for _, look in pass.gives do
            local slot = world.looks[look].slot
            if state.worn[slot] == look then
                state.worn[slot] = nil
            end
        end
    end

    local function putOn(state: State, pass: Pass)
        for _, look in pass.gives do
            state.worn[world.looks[look].slot] = look
        end
    end

    -- Asks Roblox. When it does not answer, everything stays as it was.
    local function ask(player: Player, state: State, pass: Pass)
        if pass.passId == 0 then
            return
        end
        local ran, owns = pcall(world.ownsPass, player, pass.passId)
        if ran then
            if owns == true then
                state.owned[pass.id] = true
            else
                state.owned[pass.id] = nil
                takeOff(state, pass)
            end
        end
    end

    -- Asking takes time. A player who left meanwhile must not come back into the list.
    local function isCurrent(player: Player, state: State): boolean
        return states[player] == state and world.isHere(player)
    end

    local service = {}

    function service.Load(player: Player)
        if not world.isHere(player) then
            return
        end
        local state: State = states[player] or { owned = {}, worn = {} }
        states[player] = state
        for _, pass in world.passes do
            ask(player, state, pass)
        end
        if isCurrent(player, state) then
            tell(player, state)
        end
    end

    function service.Buy(player: Player, id: string): Result
        local pass, state = byId[id], states[player]
        if not pass or not state then
            return { ok = false, reason = "Invalid" }
        elseif state.owned[id] then
            return { ok = false, reason = "Owned" }
        elseif pass.passId ~= 0 then
            world.prompt(player, pass.passId)
            return { ok = true }
        elseif not world.isFree then
            return { ok = false, reason = "NotForSale" }
        end
        state.owned[id] = true
        putOn(state, pass)
        tell(player, state)
        return { ok = true }
    end

    -- The purchase window closed. A changed client can claim that too, so only Roblox's own answer counts.
    function service.Purchased(player: Player, passId: number, wasPurchased: boolean)
        local state = states[player]
        if not state or not wasPurchased then
            return
        end
        for _, pass in world.passes do
            if pass.passId == passId and passId ~= 0 then
                for _, seconds in CONFIRM_WAITS do
                    if seconds > 0 then
                        world.wait(seconds)
                    end
                    ask(player, state, pass)
                    if not isCurrent(player, state) then
                        return
                    elseif state.owned[pass.id] then
                        putOn(state, pass)
                        tell(player, state)
                        return
                    end
                end
            end
        end
    end

    function service.Wear(player: Player, id: string): Result
        local pass, state = byId[id], states[player]
        if not pass or not state then
            return { ok = false, reason = "Invalid" }
        elseif not state.owned[id] then
            return { ok = false, reason = "NotOwned" }
        end
        ask(player, state, pass)
        if not isCurrent(player, state) then
            return { ok = false, reason = "Invalid" }
        end
        local owns = state.owned[id] == true
        if owns then
            putOn(state, pass)
        end
        tell(player, state)
        return if owns then { ok = true } else { ok = false, reason = "NotOwned" }
    end

    function service.TakeOff(player: Player, id: string): Result
        local pass, state = byId[id], states[player]
        if not pass or not state then
            return { ok = false, reason = "Invalid" }
        end
        takeOff(state, pass)
        tell(player, state)
        return { ok = true }
    end

    function service.Forget(player: Player)
        states[player] = nil
    end

    return service
end

return table.freeze({ new = new, parse = parse })
