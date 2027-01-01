--!strict
-- Connects StoreService to Roblox's game passes and to one remote. Only the play copy has it.
-- What somebody owns and wears is on the Player, so every screen can draw it: OwnedPasses (IDs with commas), Look<slot>.
-- `ClearedFloor` is written by TowerWiring. Earned looks last for one visit: saving is not built yet.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Store = require(game:GetService("ReplicatedStorage").ASCEND.Store)
local StoreService = require(script.Parent.Store.StoreService)

local ASK_SECONDS = 0.3
-- Roblox can fail to answer. What somebody paid for should not be missing for a whole visit because of that.
local TRIES, TRY_AGAIN = 3, 1

local function create(deps: { network: Folder })
    local request = Instance.new("RemoteEvent")
    request.Name = "StoreRequest"
    request.Parent = deps.network
    local isFree = RunService:IsStudio()
    deps.network:SetAttribute("StoreFree", isFree)

    -- Set by GearWiring: the sword and the armor are gear like any other, only sold here.
    local setGear: ((player: Player, itemId: string, owns: boolean) -> ())? = nil
    local wearGear: ((player: Player, itemId: string) -> ())? = nil
    -- Set by CrateWiring.
    local kept: ((player: Player) -> { string })? = nil
    local service = StoreService.new({
        passes = Store.all, looks = Store.looks, isFree = isFree,
        ownsPass = function(player: Player, passId: number): boolean
            local ran, owns: any = false, nil
            for try = 1, TRIES do
                ran, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
                if ran or player.Parent ~= Players then
                    break
                elseif try < TRIES then
                    task.wait(TRY_AGAIN * try)
                end
            end
            assert(ran, owns)
            return owns == true
        end,
        prompt = function(player: Player, passId: number)
            MarketplaceService:PromptGamePassPurchase(player, passId)
        end,
        isHere = function(player: Player): boolean
            return player.Parent == Players
        end,
        wait = function(seconds: number)
            task.wait(seconds)
        end,
        kept = function(player: Player): { string }
            return if kept then kept(player) else {}
        end,
        onChanged = function(player: Player, owned: { string }, worn: { [string]: string })
            player:SetAttribute("OwnedPasses", table.concat(owned, ","))
            for _, slot in Store.slots do
                player:SetAttribute("Look" .. slot, worn[slot])
            end
            local set = setGear
            for _, pass in Store.passes do
                if pass.gear and set then
                    set(player, pass.gear, table.find(owned, pass.id) ~= nil)
                end
            end
        end,
    })
    local nextAllowed: { [Player]: number } = {}
    local function join(player: Player)
        player:GetAttributeChangedSignal("ClearedFloor"):Connect(function()
            local floor = player:GetAttribute("ClearedFloor")
            if type(floor) == "number" then
                service.Earn(player, floor)
            end
        end)
        service.Load(player)
    end

    return {
        give = service.Give,
        premium = function(set: (player: Player, itemId: string, owns: boolean) -> (), wear: (player: Player, itemId: string) -> ())
            setGear, wearGear = set, wear
        end,
        keep = function(source: (player: Player) -> { string })
            kept = source
        end,
        component = {
            name = "Store",
            init = function() end,
            start = function()
                request.OnServerEvent:Connect(function(player: Player, payload: any, ...: any)
                    local now = os.clock()
                    if player.Parent ~= Players or now < (nextAllowed[player] or 0) or select("#", ...) ~= 0 then
                        return
                    end
                    nextAllowed[player] = now + ASK_SECONDS
                    local asked = StoreService.parse(payload)
                    if asked then
                        if asked.action == "Buy" then
                            service.Buy(player, asked.id)
                        elseif asked.action == "Wear" then
                            local gear = Store.gearOf(asked.id)
                            local wear = wearGear
                            if service.Wear(player, asked.id).ok and gear and wear then
                                wear(player, gear)
                            end
                        else
                            service.TakeOff(player, asked.id)
                        end
                    end
                end)
                MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, wasPurchased: boolean)
                    service.Purchased(player, passId, wasPurchased)
                end)
                Players.PlayerAdded:Connect(join)
                Players.PlayerRemoving:Connect(function(player: Player)
                    nextAllowed[player] = nil
                    service.Forget(player)
                end)
                for _, player in Players:GetPlayers() do
                    task.spawn(join, player)
                end
            end,
        },
    }
end

return table.freeze({ create = create })
