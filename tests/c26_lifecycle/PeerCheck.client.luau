--!strict
assert(game:GetService("RunService"):IsStudio(), "Studio fixture only")
local player = game:GetService("Players").LocalPlayer
local signal = game:GetService("ReplicatedStorage"):WaitForChild("C26Observation", 90)
assert(signal and signal:IsA("RemoteEvent"), "Missing fixture event")
local previous = ""
local function observe()
    local phase = player:GetAttribute("C26Phase")
    if type(phase) ~= "string" or phase == previous then return end
    assert((previous == "" and (phase == "Committed" or phase == "Pending"))
        or (previous == "Pending" and phase == "StillPending")
        or (previous == "StillPending" and phase == "Advanced"), "Unexpected C26 sequence")
    previous = phase
    print("C26", player.Name, phase)
    signal:FireServer(phase)
end
player:GetAttributeChangedSignal("C26Phase"):Connect(observe)
observe()
