-- This observer never requests recovery. The real HUD has to do that.
if not game:GetService("RunService"):IsStudio() then return end
local player = game:GetService("Players").LocalPlayer
local function child(parent, name)
    return assert(parent:WaitForChild(name, 15), "[C13 QA] Missing " .. name)
end
local net = child(child(game:GetService("ReplicatedStorage"), "ASCEND"), "Network")
local function waitFor(label, check)
    local finish = os.clock() + 20
    repeat task.wait() until check() or os.clock() > finish
    assert(check(), "[C13 QA] Timeout waiting for " .. label)
end

local state, clear
child(net, "StateChanged").OnClientEvent:Connect(function(value)
    state = value
end)
child(net, "RunChanged").OnClientEvent:Connect(function(value)
    if value.phase == "Cleared" then clear = value end
end)
local gui = child(child(player, "PlayerGui"), "ASCENDSlice0")
local progress = child(gui, "Progress")
local level = child(progress, "Progress")
local coins = child(progress, "GoldBadge")
local xp = child(child(progress, "XPBar"), "XPBarValue")
waitFor("join recovery", function()
    return player:GetAttribute("QAJoinRecovered") and gui.Sanctuary.Visible
        and progress.Visible and level.Text == "LEVEL 1" and coins.Text == "0"
        and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end)
print("[C13 QA] PASS join recovery", player.UserId)
local original = player.Character
child(net, "ChoosePower"):FireServer({powerId = "Flame"})
waitFor("Flame", function() return state and state.powerId == "Flame" end)
child(net, "StartRun"):FireServer({modeId = "Solo"})
waitFor("paid victory", function()
    return clear and gui.Result.Visible and state.level == 2 and state.xp == 8
        and state.xpToNextLevel == 55 and state.gold == 40
end)
assert(workspace:GetServerTimeNow() < clear.returnsAt, "[C13 QA] Payment after deadline")
local paidRevision = state.revision
waitFor("recovered Sanctuary", function()
    return player:GetAttribute("QAReturnRecovered") and state.revision > paidRevision
        and progress.Visible and level.Text == "LEVEL 2" and coins.Text == "40" and xp.Text == "8/55"
        and gui.Sanctuary.Visible and not gui.Result.Visible and player.Character and player.Character ~= original
end)
assert(state.gold == 40 and state.xp == 8 and state.level == 2, "[C13 QA] Incorrect reward")
print("[C13 QA] PASS return recovery", player.UserId, workspace:GetServerTimeNow() - clear.returnsAt)
