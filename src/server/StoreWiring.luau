--!strict
-- Connects StoreService to Roblox's game passes and to one remote. Only the play copy has it.
-- What somebody owns and wears is on the Player, so every screen can draw it: OwnedPasses (IDs with commas), Look<slot>.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Store = require(game:GetService("ReplicatedStorage").ASCEND.Store)
local StoreService = require(script.Parent.Store.StoreService)

local ASK_SECONDS = 0.3

local function create(deps: { network: Folder })
    local request = Instance.new("RemoteEvent")
    request.Name = "StoreRequest"
    request.Parent = deps.network
    local isFree = RunService:IsStudio()
    deps.network:SetAttribute("StoreFree", isFree)

    local service = StoreService.new({
        passes = Store.passes, looks = Store.looks, isFree = isFree,
        ownsPass = function(player: Player, passId: number): boolean
            return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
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
        onChanged = function(player: Player, owned: { string }, worn: { [string]: string })
            player:SetAttribute("OwnedPasses", table.concat(owned, ","))
            for _, slot in Store.slots do
                player:SetAttribute("Look" .. slot, worn[slot])
            end
        end,
    })
    local nextAllowed: { [Player]: number } = {}

    return {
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
                            service.Wear(player, asked.id)
                        else
                            service.TakeOff(player, asked.id)
                        end
                    end
                end)
                MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, wasPurchased: boolean)
                    service.Purchased(player, passId, wasPurchased)
                end)
                Players.PlayerAdded:Connect(service.Load)
                Players.PlayerRemoving:Connect(function(player: Player)
                    nextAllowed[player] = nil
                    service.Forget(player)
                end)
                for _, player in Players:GetPlayers() do
                    task.spawn(service.Load, player)
                end
            end,
        },
    }
end

return table.freeze({ create = create })
