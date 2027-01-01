--!strict
-- Connects Skips to its remote and to the Roblox shop. Only the play copy has it.
-- The product is Joshua's to create. Until then its ID in Tower/Tuning is 0: a live game offers nothing, Studio is free.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Skips = require(script.Parent.Tower.Skips)
local Tuning = require(script.Parent.Tower.Tuning)

local ASK_SECONDS = 0.5
local WAIT_SECONDS = 0.2

export type Dependencies = {
    SkipAhead: RemoteEvent,
    -- For attributes that the client reads before it draws the offer.
    network: Folder,
    mayPass: (Player) -> boolean,
    floorOf: (Player) -> number?,
    pass: (Player) -> { ok: boolean },
}

local function create(deps: Dependencies)
    assert(deps.SkipAhead:IsA("RemoteEvent") and deps.SkipAhead.Name == "SkipAhead", "Invalid SkipAhead remote")
    local product = Tuning.skipProduct
    local isFree = product == 0 and RunService:IsStudio()
    deps.network:SetAttribute("SkipProduct", product)
    deps.network:SetAttribute("SkipFree", isFree)
    local skips = Skips.new({
        product = product, isFree = isFree, mayPass = deps.mayPass, floorOf = deps.floorOf, pass = deps.pass,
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
            player:SetAttribute("Skips", credits)
        end,
    })
    local nextAllowed: { [Player]: number } = {}
    local connections: { RBXScriptConnection } = {}
    return {
        -- For ReviveWiring, which reads all receipts.
        product = product,
        receive = skips.Receive,
        component = {
            name = "SkipAhead",
            init = function() end,
            start = function()
                assert(#connections == 0, "SkipAhead already bound")
                table.insert(connections, deps.SkipAhead.OnServerEvent:Connect(function(player: Player, ...)
                    if player.Parent ~= Players or select("#", ...) ~= 0 then return end
                    local now = os.clock()
                    if now < (nextAllowed[player] or 0) then return end
                    nextAllowed[player] = now + ASK_SECONDS
                    skips.Ask(player)
                end))
                table.insert(connections, Players.PlayerRemoving:Connect(function(player)
                    nextAllowed[player] = nil
                    -- After the waiting receipts saw that the player is gone.
                    task.delay(2 * WAIT_SECONDS, skips.Forget, player)
                end))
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
