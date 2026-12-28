-- This observer never requests recovery. The real HUD has to do that.
if not game:GetService("RunService"):IsStudio() then return end
local player = game:GetService("Players").LocalPlayer
local function child(parent, name)
    return assert(parent:WaitForChild(name, 15), "[C13 QA] Missing " .. name)
end
local net = child(child(game:GetService("ReplicatedStorage"), "ASCEND"), "Network")
local diagnoseJoin
local function waitFor(label, check)
    local finish = os.clock() + 20
    repeat task.wait() until check() or os.clock() > finish
    if not check() and label == "join recovery" then diagnoseJoin() end
    assert(check(), "[C13 QA] Timeout waiting for " .. label)
end

local state, clear, run
child(net, "StateChanged").OnClientEvent:Connect(function(value)
    state = value
end)
child(net, "RunChanged").OnClientEvent:Connect(function(value)
    run = value
    if value.phase == "Cleared" then clear = value end
end)
local gui = child(child(player, "PlayerGui"), "ASCENDSlice0")
local progress = child(gui, "Progress")
local level = child(progress, "Progress")
local coins = child(progress, "GoldBadge")
local xp = child(child(progress, "XPBar"), "XPBarValue")
diagnoseJoin = function()
    print("[C13 QA] Join flags (player, replay, sanctuary, progress, level, coins, root)",
        player.UserId, player:GetAttribute("QAJoinRecovered"), gui.Sanctuary.Visible,
        progress.Visible, level.Text, coins.Text,
        player.Character ~= nil and player.Character:FindFirstChild("HumanoidRootPart") ~= nil)
end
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
waitFor("combat", function() return run and run.phase == "Combat" end)
local action = child(net, "CombatAction")
action:FireServer({actionId = "Block", aim = Vector3.new(0, 0, -1)})
waitFor("guard", function() return state.isBlocking end)
action:FireServer({actionId = "Block", aim = Vector3.new(0, 0, -1), released = true})
waitFor("release", function() return not state.isBlocking end)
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

local firstId = clear.runId
local skip = child(net, "SkipReturn")
local function nextRun()
    local previous = run.runId
    child(net, "StartRun"):FireServer({modeId = "Solo"})
    waitFor("next combat", function() return run.runId ~= previous and run.phase == "Combat" end)
    return run.runId
end
local secondCharacter = player.Character
local secondId = nextRun()
waitFor("defeat", function() return run.phase == "Defeat" end)
local defeat = child(player.PlayerGui, "ASCENDDefeat")
waitFor("defeat overlay", function() return defeat.Enabled end)
assert(not run.returnsAt and not gui.Result.Visible)
skip:FireServer({runId = secondId})
waitFor("defeat return", function()
    return not defeat.Enabled and gui.Sanctuary.Visible and player.Character and player.Character ~= secondCharacter
end)
assert(state.gold == 40 and state.xp == 8)
print("[C13 QA] PASS defeat and unchanged balance", player.UserId)

local thirdCharacter = player.Character
local thirdId = nextRun()
waitFor("second win", function()
    return clear.runId == thirdId and state.gold == 80 and gui.Result.Visible
end)
skip:FireServer({runId = firstId})
task.wait(0.4)
assert(player.Character == thirdCharacter and gui.Result.Visible, "Stale Skip returned the player")
skip:FireServer({runId = thirdId})
waitFor("Skip spawn", function() return player.Character and player.Character ~= thirdCharacter end)
assert(workspace:GetServerTimeNow() < clear.returnsAt, "Skip missed deadline")
local lastCharacter = player.Character
skip:FireServer({runId = thirdId})
waitFor("Skip HUD", function() return gui.Sanctuary.Visible and not gui.Result.Visible end)
task.wait(math.max(0, clear.returnsAt - workspace:GetServerTimeNow()) + 1)
assert(lastCharacter == player.Character and state.gold == 80, "Duplicate spawn or settlement")
print("[C13 QA] PASS repeat win and Skip replay", player.UserId)
