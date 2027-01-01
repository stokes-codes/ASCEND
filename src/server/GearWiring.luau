--!strict
-- Lets a player buy chests and change armor in the Sanctuary and between floors. GearService owns the rules and SessionWiring the
-- folder; this only carries requests and answers. Staged: the real Bootstrap does not load it.
-- What a player owns and wears is on the Player object, so a screen that joins late has it too:
-- OwnedArmor (armor IDs with commas between them) and WornArmor.
local Players = game:GetService("Players")
local GearService = require(script.Parent.Progression.GearService)

-- Per player and second. Refusals use the same limit.
local REQUESTS = 4
-- An update of the HUD that did not go out is sent again this often, so the old Gold does not stay on screen.
local RETRIES, RETRY_SECONDS = 5, 0.5

export type Dependencies = {
    gear: GearService.GearService,
    -- SessionWiring's folder. The remotes have to be in it before it is published.
    network: Folder,
    -- Sends StateChanged, which carries the new Gold.
    publish: (player: Player) -> boolean,
    -- The player opened or closed the shop.
    browse: (player: Player, open: boolean) -> (),
    -- StoreWiring's: it says what Roblox sold, and when somebody puts it on in the Robux shop.
    premium: ((set: (player: Player, itemId: string, owns: boolean) -> (), wear: (player: Player, itemId: string) -> ()) -> ())?,
}

local function create(deps: Dependencies)
    local function event(name: string): RemoteEvent
        local remote = Instance.new("RemoteEvent")
        remote.Name = name
        remote.Parent = deps.network
        return remote
    end
    local requests, answers, browsing = event("GearRequest"), event("GearAnswer"), event("GearBrowse")
    local recent: { [Player]: { number } } = {}

    local function show(player: Player)
        local gear = deps.gear.Get(player)
        local owned: { string } = {}
        for armorId in gear.owned do
            table.insert(owned, armorId)
        end
        table.sort(owned)
        player:SetAttribute("OwnedArmor", table.concat(owned, ","))
        player:SetAttribute("WornArmor", gear.worn)
        player:SetAttribute("WornSword", gear.sword)
    end

    if deps.premium then
        deps.premium(function(player: Player, itemId: string, owns: boolean)
            if deps.gear.SetPremium(player, itemId, owns) then
                show(player)
            end
        end, function(player: Player, itemId: string)
            if deps.gear.Wear(player, itemId).ok then
                show(player)
            end
        end)
    end

    local function allowed(player: Player): boolean
        local times, now = recent[player] or {}, os.clock()
        recent[player] = times
        while times[1] and times[1] <= now - 1 do
            table.remove(times, 1)
        end
        if #times >= REQUESTS then
            return false
        end
        table.insert(times, now)
        return true
    end

    local function update(player: Player, tries: number)
        if player.Parent ~= Players then
            return
        end
        local ran, sent = pcall(deps.publish, player)
        if ran and sent then
            return
        elseif not ran then
            warn("[ASCEND] Snapshot after a purchase failed", sent)
        end
        if tries > 0 then
            task.delay(RETRY_SECONDS, function()
                update(player, tries - 1)
            end)
        end
    end

    local function onRequest(player: Player, payload: any, ...: any)
        -- Too many requests get no answer, so a flood cannot make the server send one either.
        if player.Parent ~= Players or not allowed(player) then
            return
        end
        local request = if select("#", ...) == 0 then GearService.parse(payload) else nil
        if not request then
            answers:FireClient(player, { ok = false, reason = "Invalid" })
            return
        end
        local result = if request.action == "Buy"
            then deps.gear.Buy(player, request.id)
            else deps.gear.Wear(player, request.id)
        if result.ok then
            show(player)
            -- The purchase stands, so a missed update must not look like a refusal.
            update(player, RETRIES)
            answers:FireClient(player, {
                ok = true, action = request.action, id = request.id, armorId = result.armorId,
                token = request.token,
            })
        else
            answers:FireClient(player, {
                ok = false, action = request.action, id = request.id, reason = result.reason,
                token = request.token,
            })
        end
    end

    return {
        component = {
            name = "Gear",
            init = function()
                assert(not deps.network:IsDescendantOf(game), "Add gear before the network folder is published")
            end,
            start = function()
                requests.OnServerEvent:Connect(onRequest)
                -- No limit here: it only sets a flag, and a dropped "closed" would hold the player on this floor.
                browsing.OnServerEvent:Connect(function(player: Player, open: any, ...: any)
                    if player.Parent == Players and type(open) == "boolean" and select("#", ...) == 0 then
                        deps.browse(player, open)
                    end
                end)
                Players.PlayerAdded:Connect(show)
                Players.PlayerRemoving:Connect(function(player)
                    recent[player] = nil
                end)
                for _, player in Players:GetPlayers() do
                    show(player)
                end
            end,
        },
    }
end

return table.freeze({ create = create })
