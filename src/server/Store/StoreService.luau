--!strict
-- Who owns what from the Robux shop, and what they wear. No Roblox instances: the shop and the clock are passed in.
-- Roblox is the only one who says what is owned. A free trial can end, so it is asked again whenever something is put on.
type Player = any
-- The same two as in shared/Store, which this folder cannot reach.
export type Look = { slot: string, main: { number }, core: { number }, model: string? }
export type Pass = { id: string, name: string, line: string, passId: number, picture: number, gives: { string }, floor: number?, rarity: string?, gear: string? }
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
    -- What a player got out of crates before they left and came back.
    kept: ((player: Player) -> { string })?,
    -- `owned` holds pass IDs in the order of the shop, `worn` a look by slot.
    onChanged: (player: Player, owned: { string }, worn: { [string]: string }) -> (),
}
export type Result = { ok: boolean, reason: string? }
-- Answers can come late and out of order, so questions and choices have numbers.
type State = {
    owned: { [string]: boolean },
    worn: { [string]: string },
    count: number,
    -- By pass: the newest question that has an answer.
    answered: { [string]: number },
    -- By slot: the newest look somebody asked for, and the number of that choice.
    wanted: { [string]: { look: string, number: number } },
}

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

    local function nextNumber(state: State): number
        state.count += 1
        return state.count
    end

    -- What the player wants now. `putOn` follows once Roblox has answered.
    local function choose(state: State, pass: Pass): number
        local number = nextNumber(state)
        for _, look in pass.gives do
            state.wanted[world.looks[look].slot] = { look = look, number = number }
        end
        return number
    end

    -- Leaves out every slot for which the player chose something else since.
    local function putOn(state: State, pass: Pass, choice: number)
        for _, look in pass.gives do
            local slot = world.looks[look].slot
            local wanted = state.wanted[slot]
            if wanted and wanted.number == choice then
                state.worn[slot] = look
            end
        end
    end

    -- Asks Roblox. When it does not answer, everything stays as it was. True when the player lost the pass.
    local function ask(player: Player, state: State, pass: Pass): boolean
        if pass.passId == 0 then
            return false
        end
        local number = nextNumber(state)
        local ran, owns = pcall(world.ownsPass, player, pass.passId)
        if not ran or number < (state.answered[pass.id] or 0) then
            return false
        end
        state.answered[pass.id] = number
        local owned = state.owned[pass.id] == true
        if owns == true then
            state.owned[pass.id] = true
            return false
        end
        state.owned[pass.id] = nil
        takeOff(state, pass)
        return owned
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
        local state: State = states[player] or { owned = {}, worn = {}, count = 0, answered = {}, wanted = {} }
        states[player] = state
        local kept: { string } = if world.kept then world.kept(player) else {}
        for _, id in kept do
            state.owned[id] = true
        end
        for _, pass in world.passes do
            ask(player, state, pass)
            if not isCurrent(player, state) then
                return
            end
        end
        tell(player, state)
    end

    function service.Buy(player: Player, id: string): Result
        local pass, state = byId[id], states[player]
        if not pass or not state then
            return { ok = false, reason = "Invalid" }
        elseif state.owned[id] then
            return { ok = false, reason = "Owned" }
        elseif pass.floor or pass.rarity then
            return { ok = false, reason = "NotEarned" }
        elseif pass.passId ~= 0 then
            world.prompt(player, pass.passId)
            return { ok = true }
        elseif not world.isFree then
            return { ok = false, reason = "NotForSale" }
        end
        state.owned[id] = true
        putOn(state, pass, choose(state, pass))
        tell(player, state)
        return { ok = true }
    end

    -- The player cleared this floor of the Campaign. Gives every look that waits up to there, for this visit.
    function service.Earn(player: Player, floor: number)
        local state = states[player]
        if not state then
            return
        end
        local isNew = false
        for _, pass in world.passes do
            if pass.floor and pass.floor <= floor and not state.owned[pass.id] then
                state.owned[pass.id] = true
                isNew = true
            end
        end
        if isNew then
            tell(player, state)
        end
    end

    -- Out of a crate. Anything that a crate cannot hold is refused.
    function service.Give(player: Player, id: string)
        local pass, state = byId[id], states[player]
        if pass and pass.rarity and state then
            state.owned[id] = true
            tell(player, state)
        end
    end

    -- The purchase window closed. A changed client can claim that too, so only Roblox's own answer counts.
    function service.Purchased(player: Player, passId: number, wasPurchased: boolean)
        local state = states[player]
        if not state or not wasPurchased then
            return
        end
        for _, pass in world.passes do
            if pass.passId == passId and passId ~= 0 then
                local choice = choose(state, pass)
                for _, seconds in CONFIRM_WAITS do
                    if seconds > 0 then
                        world.wait(seconds)
                        if not isCurrent(player, state) then
                            return
                        end
                    end
                    local isLost = ask(player, state, pass)
                    if not isCurrent(player, state) then
                        return
                    elseif state.owned[pass.id] then
                        putOn(state, pass, choice)
                        tell(player, state)
                        return
                    elseif isLost then
                        tell(player, state)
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
        local choice = choose(state, pass)
        ask(player, state, pass)
        if not isCurrent(player, state) then
            return { ok = false, reason = "Invalid" }
        end
        local owns = state.owned[id] == true
        if owns then
            putOn(state, pass, choice)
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
        for _, look in pass.gives do
            local slot = world.looks[look].slot
            local wanted = state.wanted[slot]
            if wanted and wanted.look == look then
                state.wanted[slot] = nil
            end
        end
        tell(player, state)
        return { ok = true }
    end

    function service.Forget(player: Player)
        states[player] = nil
    end

    return service
end

return table.freeze({ new = new, parse = parse })
