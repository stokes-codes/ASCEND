-- This observer never requests recovery. The real HUD has to do that.
if not game:GetService("RunService"):IsStudio() then return end
local player = game:GetService("Players").LocalPlayer
local net = game:GetService("ReplicatedStorage"):WaitForChild("ASCEND"):WaitForChild("Network", 15)
assert(net, "[C13 QA] No Network")
local function waitFor(label, check)
    local finish = os.clock() + 20
    repeat task.wait() until check() or os.clock() > finish
    assert(check(), "[C13 QA] Timeout waiting for " .. label)
end

local state, clear
net:WaitForChild("StateChanged").OnClientEvent:Connect(function(value)
    state = value
end)
net:WaitForChild("RunChanged").OnClientEvent:Connect(function(value)
    if value.phase == "Cleared" then clear = value end
end)
local gui = player:WaitForChild("PlayerGui"):WaitForChild("ASCENDSlice0", 15)
assert(gui, "[C13 QA] No HUD")
waitFor("join recovery", function()
    return player:GetAttribute("QAJoinRecovered") and gui.Sanctuary.Visible
        and gui.Sanctuary.Progress.Text == "Level 1" and gui.Sanctuary.GoldBadge.Text == "Gold 0"
        and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end)
print("[C13 QA] PASS join recovery", player.UserId)
local original = player.Character
net.ChoosePower:FireServer({powerId = "Flame"})
waitFor("Flame", function() return state and state.powerId == "Flame" end)
net.StartRun:FireServer({modeId = "Solo"})
waitFor("paid victory", function()
    return clear and gui.Result.Visible and state.level == 2 and state.xp == 8
        and state.xpToNextLevel == 55 and state.gold == 40
end)
assert(workspace:GetServerTimeNow() < clear.returnsAt, "[C13 QA] Payment after deadline")
local paidRevision = state.revision
waitFor("recovered Sanctuary", function()
    return player:GetAttribute("QAReturnRecovered") and state.revision > paidRevision
        and gui.Sanctuary.Progress.Text == "Level 2" and gui.Sanctuary.GoldBadge.Text == "Gold 40"
        and gui.Sanctuary.Visible and not gui.Result.Visible and player.Character and player.Character ~= original
end)
assert(state.gold == 40 and state.xp == 8 and state.level == 2, "[C13 QA] Incorrect reward")
print("[C13 QA] PASS return recovery", player.UserId, workspace:GetServerTimeNow() - clear.returnsAt)
