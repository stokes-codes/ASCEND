--!strict
-- What a paid floor skip is worth and when it is used. No Roblox instances: the shop and the tower are passed in.
-- Like Revives: a purchase counts as granted only after the player really is one floor higher. Until then Roblox keeps it.
type Player = any
export type World = {
    -- The developer product. 0 is none yet.
    product: number,
    -- A test place gives skips away as long as there is no product.
    isFree: boolean,
    -- The tower's word. Never at a boss or a scene that the player has not beaten.
    mayPass: (player: Player) -> boolean,
    floorOf: (player: Player) -> number?,
    pass: (player: Player) -> { ok: boolean },
    prompt: (player: Player, product: number) -> (),
    isHere: (player: Player) -> boolean,
    -- One short wait. Only `Receive` uses it.
    wait: () -> (),
    -- How many paid skips the player still has.
    onCredits: (player: Player, credits: number) -> (),
}
type Purchase = { id: string, isUsed: boolean }

local function new(world: World)
    -- By purchase ID, so a receipt that is delivered again is known.
    local purchases: { [string]: Purchase } = {}
    -- The unused ones of a player, oldest first.
    local kept: { [Player]: { Purchase } } = {}
    -- Only the IDs, so nobody is kept in memory.
    local used: { [string]: boolean } = {}
    -- The floor on which somebody opened the purchase window.
    local asking: { [Player]: number } = {}

    local function spend(player: Player): boolean
        local list: { Purchase } = kept[player] or {}
        local purchase: Purchase? = list[1]
        if not purchase or not world.pass(player).ok then
            return false
        end
        purchase.isUsed = true
        used[purchase.id] = true
        purchases[purchase.id] = nil
        table.remove(list, 1)
        world.onCredits(player, #list)
        return true
    end

    local service = {}

    -- The player pressed the button.
    function service.Ask(player: Player)
        if not world.mayPass(player) or spend(player) then
            return
        elseif world.product ~= 0 then
            asking[player] = world.floorOf(player) or 0
            world.prompt(player, world.product)
        elseif world.isFree then
            world.pass(player)
        end
    end

    -- A paid receipt. Waits until it is used, and is true then. False when the player left before that.
    function service.Receive(player: Player, id: string): boolean
        if used[id] then
            return true
        end
        local known: Purchase? = purchases[id]
        local purchase: Purchase = known or { id = id, isUsed = false }
        if not known then
            purchases[id] = purchase
            local list: { Purchase } = kept[player] or {}
            kept[player] = list
            table.insert(list, purchase)
            world.onCredits(player, #list)
            local floor = asking[player]
            asking[player] = nil
            -- The fight went on behind the purchase window. On another floor the skip waits for the next press.
            if floor and floor == world.floorOf(player) and world.mayPass(player) then
                spend(player)
            end
        end
        while not purchase.isUsed do
            if not world.isHere(player) then
                if purchases[id] == purchase then
                    purchases[id] = nil
                end
                return false
            elseif purchases[id] ~= purchase then
                -- It waited for an earlier visit of the same player.
                return service.Receive(player, id)
            end
            world.wait()
        end
        return true
    end

    function service.Forget(player: Player)
        asking[player] = nil
        for _, purchase in (kept[player] or {}) :: { Purchase } do
            if purchases[purchase.id] == purchase then
                purchases[purchase.id] = nil
            end
        end
        kept[player] = nil
    end

    return service
end

return table.freeze({ new = new })
