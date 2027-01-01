--!strict
-- Connects Revives to the Revive remote and to the Roblox shop. Only the play copy has it.
-- The product is Joshua's to create. Until then its ID in Tower/Tuning is 0: a live game offers nothing, Studio is free.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Revives = require(script.Parent.Tower.Revives)
local Tuning = require(script.Parent.Tower.Tuning)

local ASK_SECONDS = 0.5
local WAIT_SECONDS = 0.2

export type Dependencies = {
    Revive: RemoteEvent,
    -- For attributes that the client reads before it draws the offer.
    network: Folder,
    stateOf: (Player) -> string?,
    revive: (Player) -> { ok: boolean },
    -- Nothing hurts the player for the first seconds of being back.
    protect: (Player, number) -> (),
    hold: (Player) -> (),
    -- Roblox allows one reader of receipts, so this one also hands out those of the other products.
    others: { [number]: (Player, string) -> boolean }?,
}

local function create(deps: Dependencies)
    assert(deps.Revive:IsA("RemoteEvent") and deps.Revive.Name == "Revive", "Invalid Revive remote")
    local product = Tuning.reviveProduct
    local isFree = product == 0 and RunService:IsStudio()
    deps.network:SetAttribute("ReviveProduct", product)
    deps.network:SetAttribute("ReviveFree", isFree)
    local revives = Revives.new({
        product = product,
        isFree = isFree,
        stateOf = deps.stateOf,
        revive = function(player: Player): { ok: boolean }
            local result = deps.revive(player)
            if result.ok then
                deps.protect(player, Tuning.safeSeconds)
            end
            return result
        end,
        hold = deps.hold,
        prompt = function(player: Player, id: number)
            MarketplaceService:PromptProductPurchase(player, id)
        end,
        isHere = function(player: Player): boolean
            return player.Parent == Players
        end,
        wait = function()
            task.wait(WAIT_SECONDS)
        end,
        onCredits = function(player: Player, credits: number)
            player:SetAttribute("Revives", credits)
        end,
    })
    local nextAllowed: { [Player]: number } = {}
    local connections: { RBXScriptConnection } = {}
    return {
        offers = revives.Offers,
        changed = revives.Changed,
        component = {
            name = "Revive",
            init = function() end,
            start = function()
                assert(#connections == 0, "Revive already bound")
                table.insert(connections, deps.Revive.OnServerEvent:Connect(function(player: Player, ...)
                    if player.Parent ~= Players or select("#", ...) ~= 0 then return end
                    local now = os.clock()
                    if now < (nextAllowed[player] or 0) then return end
                    nextAllowed[player] = now + ASK_SECONDS
                    revives.Ask(player)
                end))
                table.insert(connections, Players.PlayerRemoving:Connect(function(player)
                    nextAllowed[player] = nil
                    -- After the waiting receipts saw that the player is gone.
                    task.delay(2 * WAIT_SECONDS, revives.Forget, player)
                end))
                local readers: { [number]: (Player, string) -> boolean } = table.clone(deps.others or {})
                readers[product] = revives.Receive
                -- 0 is a product that does not exist yet.
                readers[0] = nil
                if next(readers) then
                    MarketplaceService.ProcessReceipt = function(receipt: any): Enum.ProductPurchaseDecision
                        local player = Players:GetPlayerByUserId(receipt.PlayerId)
                        local read = readers[receipt.ProductId]
                        if not player or not read or not read(player, tostring(receipt.PurchaseId)) then
                            return Enum.ProductPurchaseDecision.NotProcessedYet
                        end
                        return Enum.ProductPurchaseDecision.PurchaseGranted
                    end
                end
            end,
        },
        disconnectNetwork = function()
            for _, connection in connections do
                connection:Disconnect()
            end
            table.clear(nextAllowed)
        end,
    }
end

return table.freeze({ create = create })
