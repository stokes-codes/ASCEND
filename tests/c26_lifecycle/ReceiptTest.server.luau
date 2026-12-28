--!strict
-- Only included in studio.project.json. No live service dependencies.
assert(game:GetService("RunService"):IsStudio(), "Studio fixture only")
local players = game:GetService("Players")
local storage = game:GetService("ReplicatedStorage")
local catalog = require(script.Parent.Catalog)
local model = require(script.Parent.Model)(function(floor: number): boolean
    return catalog.floors[floor].temporaryBoss == true
end)

local function waitFor(check: () -> boolean, label: string)
    local deadline = os.clock() + 90
    while not check() do
        assert(os.clock() < deadline, "C26 timeout waiting for " .. label)
        task.wait(0.1)
    end
end

local observed: {[Player]: string} = {}
local signal = Instance.new("RemoteEvent")
signal.Name = "C26Observation"
signal.OnServerEvent:Connect(function(player, value)
    if type(value) == "string" and player:GetAttribute("C26Phase") == value then
        observed[player] = value
    end
end)
signal.Parent = storage

waitFor(function() return #players:GetPlayers() >= 2 end, "two clients")
local pair = players:GetPlayers()
assert(#pair == 2, "Use exactly two Studio clients")
local leaving, staying = pair[1], pair[2]
assert(leaving.UserId ~= staying.UserId)
local old, peer = model.start(leaving.UserId), model.start(staying.UserId)
local x, y = model.key(old), model.key(peer)
assert(model.resolve(old, x, true) and model.resolve(peer, y, true))
assert(not model.reconcile(old.owner, x, true) and model.writes() == 1)
local removed = false
players.PlayerRemoving:Connect(function(player)
    if player == leaving then
        model.detach(old)
        removed = true
    end
end)
leaving:SetAttribute("C26Phase", "Committed")
staying:SetAttribute("C26Phase", "Pending")
waitFor(function()
    return observed[leaving] == "Committed" and observed[staying] == "Pending"
end, "both clients to confirm initial state")
assert(not removed and leaving.Parent == players)
print("C26 close only the client named " .. leaving.Name)
waitFor(function() return removed end, "designated client to leave")

-- Simulate the same owner's next session without a third client or storage.
local fresh = model.start(old.owner)
task.wait(0.5)
assert(model.reconcile(old.owner, x, false) and model.writes() == 1)
assert(not model.acknowledge(old, x) and not model.acknowledge(fresh, x))
model.detach(old)
assert(model.sessions[fresh.owner] == fresh and fresh.floor == 1)
assert(staying.Parent == players and model.sessions[peer.owner] == peer)
assert(peer.pending == y and peer.floor == 1 and not model.records[y].confirmed)
assert(not model.acknowledge(peer, x))
staying:SetAttribute("C26Phase", "StillPending")
waitFor(function() return observed[staying] == "StillPending" end, "peer isolation")
assert(model.reconcile(peer.owner, y, false) and model.acknowledge(peer, y))
assert(model.writes() == 2 and peer.floor == 2)
staying:SetAttribute("C26Phase", "Advanced")
waitFor(function() return observed[staying] == "Advanced" end, "peer advance")
assert(staying.Parent == players)
print("C26 PASS two clients, one removal, simulated rejoin, two fake settlements")
