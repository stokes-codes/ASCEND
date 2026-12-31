--!strict
-- Who may get up again, and what a paid revive is worth. No Roblox instances: the shop and the clock are passed in.
-- A purchase is only taken as granted once the player really stands in the room again.
type Player = any
export type World = {
    -- The developer product. 0 is none yet.
    product: number,
    -- A test place gives revives away as long as there is no product.
    isFree: boolean,
    -- "Fighting", "Down", "Arriving", or nil in the Sanctuary.
    stateOf: (player: Player) -> string?,
    revive: (player: Player) -> { ok: boolean },
    -- Makes the countdown wait for the purchase window.
    hold: (player: Player) -> (),
    prompt: (player: Player, product: number) -> (),
    isHere: (player: Player) -> boolean,
    -- One short wait. Only `Receive` uses it.
    wait: () -> (),
    -- How many paid revives the player still has.
    onCredits: (player: Player, credits: number) -> (),
}
type Purchase = { id: string, player: Player, state: "Kept" | "Asked" | "Rising" | "Used" }

local function new(world: World)
    -- By purchase ID, so a receipt that is delivered again is known.
    local purchases: { [string]: Purchase } = {}
    -- The kept ones of a player, oldest first.
    local kept: { [Player]: { Purchase } } = {}
    -- Only the IDs, so nobody is kept in memory.
    local used: { [string]: boolean } = {}
    -- Who pressed the button and has not got up, fallen again or paid since. A purchase that arrives without that waits.
    local asking: { [Player]: boolean } = {}

    local function tell(player: Player)
        local credits = 0
        for _, purchase in (kept[player] or {}) :: { Purchase } do
            credits += if purchase.state == "Kept" then 1 else 0
        end
        world.onCredits(player, credits)
    end

    local service = {}

    function service.Offers(_player: Player): boolean
        return world.product ~= 0 or world.isFree
    end

    -- The player pressed the button.
    function service.Ask(player: Player)
        if world.stateOf(player) ~= "Down" then
            return
        end
        for _, purchase in (kept[player] or {}) :: { Purchase } do
            if purchase.state == "Asked" then
                return
            elseif purchase.state == "Kept" then
                purchase.state = "Asked"
                return
            end
        end
        if world.product ~= 0 then
            asking[player] = true
            world.hold(player)
            world.prompt(player, world.product)
        elseif world.isFree then
            world.revive(player)
        end
    end

    -- A paid receipt. Waits until it is used, and is true then. False when the player left before that: Roblox keeps the
    -- purchase and delivers it again.
    function service.Receive(player: Player, id: string): boolean
        if used[id] then
            return true
        end
        local known = purchases[id]
        local purchase: Purchase = known or { id = id, player = player, state = if asking[player] then "Asked" else "Kept" }
        if not known then
            asking[player] = nil
            purchases[id] = purchase
            local list = kept[player] or {}
            kept[player] = list
            table.insert(list, purchase)
            tell(player)
        end
        local isMine = known == nil
        while purchase.state ~= "Used" do
            if not world.isHere(player) then
                -- Not while another delivery of it waits for the same player.
                if purchases[id] == purchase then
                    purchases[id] = nil
                end
                return false
            elseif purchases[id] ~= purchase then
                -- It waited for an earlier visit of the same player, and that one is over.
                return service.Receive(player, id)
            end
            if isMine then
                local state = world.stateOf(player)
                if purchase.state == "Asked" then
                    -- First, because the player can stand before `revive` is back.
                    purchase.state = "Rising"
                    if state ~= "Down" or not world.revive(player).ok then
                        purchase.state = "Kept"
                    end
                    tell(player)
                elseif purchase.state == "Rising" and state ~= "Arriving" then
                    purchase.state = "Kept"
                    tell(player)
                end
            end
            world.wait()
        end
        return true
    end

    -- The tower tells about every fall and every arrival in a room. `Receive` only looks now and then and can miss one.
    function service.Changed(player: Player, state: "Down" | "Fighting")
        asking[player] = nil
        local list: { Purchase } = kept[player] or {}
        for index, purchase in list do
            if state == "Fighting" and purchase.state == "Rising" then
                purchase.state = "Used"
                used[purchase.id] = true
                purchases[purchase.id] = nil
                table.remove(list, index)
                tell(player)
                return
            end
        end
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
