--!strict
-- Connects CrateService to one remote and its answer. Staged: only the play copy starts it. SessionWiring owns the folder.
-- The answer goes to whoever asked. What they own reaches everybody through StoreWiring.
local Players = game:GetService("Players")
local ASCEND = game:GetService("ReplicatedStorage").ASCEND
local Crates = require(ASCEND.Crates)
local Store = require(ASCEND.Store)
local CrateService = require(script.Parent.Store.CrateService)
local Services = require(script.Parent.ServiceTypes)

local ASK_SECONDS = 0.5

export type Dependencies = {
    network: Folder,
    data: Services.DataService,
    -- DataService's, as GearService has it.
    applyGrant: (player: Player, kind: any, amount: number, transactionId: string, change: (profile: any) -> ()) -> any,
    isShopOpen: (player: Player) -> boolean,
    -- Sends StateChanged, which carries the new Gold.
    publish: (player: Player) -> boolean,
    -- StoreWiring's.
    looks: { give: (player: Player, id: string) -> (), keep: (source: (player: Player) -> { string }) -> () },
}

local function create(deps: Dependencies)
    local function event(name: string): RemoteEvent
        local remote = Instance.new("RemoteEvent")
        remote.Name = name
        remote.Parent = deps.network
        return remote
    end
    local request, answer = event("CrateRequest"), event("CrateAnswer")
    local names: { string } = {}
    for index, rarity in Crates.rarities do
        names[index] = rarity.id
    end
    local random = Random.new()
    local service = CrateService.new({
        crates = Crates.crates :: any, rarities = names, pool = Crates.pool(Store.all),
        getProfile = deps.data.GetProfile, applyGrant = deps.applyGrant, isShopOpen = deps.isShopOpen, give = deps.looks.give,
        random = function(most: number): number
            return random:NextInteger(1, most)
        end,
    })
    deps.looks.keep(service.Owned)
    local nextAllowed: { [Player]: number } = {}

    return {
        component = {
            name = "Crates",
            init = function()
                assert(not deps.network:IsDescendantOf(game), "Add crates before the network folder is published")
            end,
            start = function()
                request.OnServerEvent:Connect(function(player: Player, payload: any, ...: any)
                    local now = os.clock()
                    if player.Parent ~= Players or now < (nextAllowed[player] or 0) or select("#", ...) ~= 0 then
                        return
                    end
                    nextAllowed[player] = now + ASK_SECONDS
                    local asked = CrateService.parse(payload)
                    if not asked then
                        return
                    end
                    local result = service.Open(player, asked.id)
                    if result.ok then
                        -- The look is theirs already, so a missed update must not look like a refusal.
                        local ran, problem = pcall(deps.publish, player)
                        if not ran then
                            warn("[ASCEND] Snapshot after a crate failed", problem)
                        end
                    end
                    local profile = deps.data.GetProfile(player)
                    answer:FireClient(player, {
                        ok = result.ok, reason = result.reason, token = asked.token, id = asked.id, item = result.item, rarity = result.rarity,
                        isNew = result.isNew, back = result.back, gold = if profile then profile.gold else nil,
                    })
                end)
                Players.PlayerRemoving:Connect(function(player: Player)
                    nextAllowed[player] = nil
                end)
            end,
        },
    }
end

return table.freeze({ create = create })
