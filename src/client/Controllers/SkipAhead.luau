--!strict
-- The offer to skip a floor for Robux. The server says when that is possible (MaySkip), and decides again with every press.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkipOffer = require(script.Parent.Parent.UI.SkipOffer)

export type Handle = {
    -- Whether the screen has room: a fight, and no scene, shop or card.
    refresh: (isFighting: boolean) -> (),
}

local function start(playerGui: Instance): Handle
    local player = Players.LocalPlayer
    local price: number? = nil
    local hasAsked = false
    local function network(): Instance?
        local ascend = ReplicatedStorage:FindFirstChild("ASCEND")
        return ascend and ascend:FindFirstChild("Network")
    end
    local offer = SkipOffer.new(playerGui, function()
        local folder = network()
        local remote = folder and folder:FindFirstChild("SkipAhead")
        if remote and remote:IsA("RemoteEvent") then
            remote:FireServer()
        end
    end)
    return {
        refresh = function(isFighting: boolean)
            local folder = network()
            local product = folder and tonumber(folder:GetAttribute("SkipProduct")) or 0
            local isFree = folder ~= nil and folder:GetAttribute("SkipFree") == true
            if not isFighting or player:GetAttribute("MaySkip") ~= true or (product == 0 and not isFree) then
                offer.show(nil)
                return
            end
            if product ~= 0 and not hasAsked then
                hasAsked = true
                task.spawn(function()
                    local ran, info = pcall(function(): any
                        return MarketplaceService:GetProductInfoAsync(product, Enum.InfoType.Product)
                    end)
                    price = if ran and type(info) == "table" then tonumber(info.PriceInRobux) else nil
                end)
            end
            offer.show({ credits = tonumber(player:GetAttribute("Skips")) or 0, isFree = isFree, price = price })
        end,
    }
end

return table.freeze({ start = start })
