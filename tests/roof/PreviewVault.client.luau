-- Solo Studio probe. Test actual wedge collision rather than bounding boxes.
if not game:GetService("RunService"):IsStudio() then return end
local player = game:GetService("Players").LocalPlayer
local tower = assert(workspace:WaitForChild("Tower", 15))
local world = require(script.Parent:WaitForChild("Art"):WaitForChild("WorldModels"))
world.start()
local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.Name = "RoofPreview"
local button = Instance.new("TextButton")
button.Position = UDim2.new(0.5, -118, 1, -66)
button.Size = UDim2.fromOffset(236, 48)
button.Font = Enum.Font.GothamBold
button.TextSize = 15
button.BackgroundColor3 = Color3.fromRGB(29, 26, 39)
button.TextColor3 = Color3.fromRGB(229, 204, 151)
button.Text = "View Cinder Landing"
button.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui")
local arena = false
button.Activated:Connect(function()
    local character = player.Character
    if not character then return end
    arena = not arena
    character:PivotTo(CFrame.new(0, 104, if arena then -126 else 10))
    button.Text = if arena then "View Sanctuary" else "View Cinder Landing"
end)

local function verify(room)
    local floor = assert(room:WaitForChild("Floor", 10))
    local vault = assert(floor:WaitForChild("GothicVault", 10))
    assert(vault:HasTag("ASCENDCameraVault"))
    local bars = 0
    for _, child in room:GetChildren() do
        if child.Name == "KIT_CeilingRib" then
            assert(child.LocalTransparencyModifier == 1, "[Roof QA] Visible legacy bar")
            bars += 1
        end
    end
    assert(bars == (if room.Name == "Sanctuary" then 2 else 1), "[Roof QA] Missing kit bars")
    local late = Instance.new("Part")
    late.Name = "KIT_CeilingRib"
    late.Anchored = true
    late.CanCollide = false
    late.Parent = room
    task.wait()
    assert(late.LocalTransparencyModifier == 1, "[Roof QA] Visible late bar")
    late.Parent = nil
    task.wait()
    assert(late.LocalTransparencyModifier == 0, "[Roof QA] Removed bar stayed hidden")
    late:Destroy()
    print("[Roof QA] PASS legacy bars", room.Name, bars)
    local count = 0
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Include
    params.RespectCanCollide = true
    for _, part in vault:GetChildren() do
        assert(part.Anchored and part.CanCollide and part.CanQuery and not part.CanTouch)
        if part:IsA("WedgePart") then
            count += 1
            params.FilterDescendantsInstances = {part}
            local center = floor.CFrame:PointToObjectSpace(part.Position)
            local towardsPeak = -math.sign(center.X)
            for _, fraction in {0.25, 0.75} do
                local point = center + Vector3.xAxis * (towardsPeak * part.Size.Z * (fraction - 0.5))
                local from = floor.CFrame:PointToWorldSpace(point + Vector3.yAxis * part.Size.Y)
                local hit = workspace:Raycast(from, -floor.CFrame.UpVector * (2 * part.Size.Y), params)
                assert(hit and math.abs(hit.Distance - part.Size.Y * (1.5 - fraction)) < 0.05,
                    "[Roof QA] Gable slope mismatch")
            end
        end
    end
    assert(count == 8 and #vault:GetChildren() == (if room.Name == "Sanctuary" then 47 else 59))
    print("[Roof QA] PASS gables", room.Name, count)
    return vault
end

if not player.Character then player.CharacterAdded:Wait() end
local sanctuary = verify(assert(tower:WaitForChild("Sanctuary", 10)))
local previous = verify(assert(tower:WaitForChild("CinderLanding", 10)))
player.CharacterAdded:Connect(function()
    arena = false
    button.Text = "View Cinder Landing"
    local deadline = os.clock() + 10
    repeat task.wait() until not previous:IsDescendantOf(workspace) or os.clock() >= deadline
    assert(not previous:IsDescendantOf(workspace), "[Roof QA] Old roof survived reset")
    previous = verify(assert(tower:WaitForChild("CinderLanding", 10)))
    assert(sanctuary:IsDescendantOf(workspace))
    print("[Roof QA] PASS arena replacement")
end)
