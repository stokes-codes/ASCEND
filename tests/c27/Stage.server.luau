--!strict
assert(game:GetService("RunService"):IsStudio(), "C27 is an isolated Studio test")
local players = game:GetService("Players")
local catalog = require(script.Parent.Catalog)
local layout = require(script.Parent.Layout)
local rooms = require(script.Parent.Rooms)(layout.arena)
local newRun = require(script.Parent.Rehearsal)
local stone = Color3.fromRGB(62,65,79)
local gold = Color3.fromRGB(253,190,80)
local teal = Color3.fromRGB(63,208,182)
local red = Color3.fromRGB(230,89,91)
local v = Vector3.new
local function point(p: {number}): Vector3 return v(p[1],p[2],p[3]) end

local inReach = require(script.Parent.Reach)
local slots: {[Player]: Folder} = {}
local serial = 0
local function join(player: Player)
    if slots[player] then return end
    serial += 1
    local origin = v(serial*180,10,0)
    local stage = Instance.new("Folder")
    stage.Name = "C27_" .. player.Name
    stage.Parent = workspace
    slots[player] = stage
    local attempt = 0
    local function characterAdded(character: Model)
        local root = character:WaitForChild("HumanoidRootPart",10)
        if not root or not root:IsA("BasePart") or player.Character ~= character or not stage.Parent then return end
        -- CharacterAdded can precede the engine's initial spawn placement.
        local deadline = os.clock() + 10
        while not character:IsDescendantOf(workspace) do
            if player.Character ~= character or not stage.Parent then return end
            if os.clock() >= deadline then
                warn("[C27] Character never entered Workspace",player.Name)
                return
            end
            task.wait()
        end
        task.wait()
        if player.Character ~= character or not stage.Parent or not character:IsDescendantOf(workspace)
            or not root:IsDescendantOf(character) then return end
        local body: BasePart = root
        local function block(pos: Vector3, size: Vector3, color: Color3, name: string, yaw: number?, wedge: boolean?): BasePart
            local part: BasePart = if wedge then Instance.new("WedgePart") else Instance.new("Part")
            if yaw then part.Orientation = v(0,yaw,0) end
            part.Name, part.Anchored, part.Color = name, true, color
            part.Size, part.Position = size, origin + pos
            part.Material = Enum.Material.Slate
            part.Parent = stage
            return part
        end
        local controls: {BasePart} = {}
        local function button(pos: Vector3, color: Color3, label: string, action: string, callback: () -> ())
            local p = block(pos+v(0,1.5,0),v(3,3,3),color,label)
            table.insert(controls,p)
            p.Material = Enum.Material.Neon
            p.CanCollide = false
            local sign = Instance.new("BillboardGui")
            sign.Size, sign.StudsOffset = UDim2.fromOffset(170,44), v(0,3,0)
            sign.AlwaysOnTop = true
            sign.MaxDistance = 125
            sign.Parent = p
            local caption = Instance.new("TextLabel")
            caption.Size = UDim2.fromScale(1,1)
            caption.BackgroundColor3 = Color3.fromRGB(22,24,34)
            caption.BackgroundTransparency = 0.18
            caption.TextColor3, caption.TextSize = color, 14
            caption.Font = Enum.Font.GothamMedium
            caption.Text = label .. "\n" .. action
            caption.Parent = sign
            local prompt = Instance.new("ProximityPrompt")
            prompt.ObjectText, prompt.ActionText = label, action
            prompt.RequiresLineOfSight = false
            -- The Choir gallery starts four studs from each Cantor marker.
            local reach = if pos.Y == 3 then 4 else 9
            prompt.MaxActivationDistance = reach
            prompt.Parent = p
            prompt.Triggered:Connect(function(who)
                if who ~= player then return end
                local function sample(): number?
                    if player.Character ~= character or not body:IsDescendantOf(character)
                        or not stage.Parent or p.Parent ~= stage then return nil end
                    return (body.Position-p.Position).Magnitude
                end
                if not inReach(reach, sample, function() task.wait(0.05) end) then
                    if sample() then warn("[C27] Move closer and retry", label) end
                    return
                end
                p:Destroy()
                callback()
            end)
        end
        local function move(feet: Vector3)
            body.AssemblyLinearVelocity = Vector3.zero
            character:PivotTo(CFrame.new(origin+feet+v(0,4,0)))
        end
        local function start()
            attempt += 1
            local run = newRun(`{player.UserId}:{attempt}`,catalog.floors,rooms)
            local function render(reposition: boolean, last: Vector3)
                -- Keep floors and ramps in place while clearing markers.
                for _, control in controls do
                    if control.Parent then control:Destroy() end
                end
                table.clear(controls)
                if reposition then stage:ClearAllChildren() end
                if not run.active() then
                    stage:SetAttribute("Room","Sanctuary")
                    stage:SetAttribute("Wave",0)
                    local result = run.events[#run.events-1].phase
                    block(v(0,-1,0),v(30,2,30),stone,"Sanctuary")
                    move(v(0,0,5))
                    button(v(0,0,0),teal,result .. " • Sanctuary","Retry from Floor 1",start)
                    print("[C27]",player.Name,result,"Sanctuary")
                    return
                end
                local index = run.floor()
                local room = rooms[index]
                local title = `{index} · {catalog.floors[index].name}`
                local entry = point(room.entry)
                if reposition then
                    for i, b in room.blocks do
                        local floor = b[2] < 0
                        block(point(b),v(b[4],b[5],b[6]),if floor then stone else Color3.fromRGB(105,95,90),
                            if floor then "Floor" else `Proxy_{i}`,b[7],b[8] == 1)
                    end
                    move(entry)
                end
                local id = run.pending()
                if id then
                    button(last,gold,title,"Confirm fake clear",function()
                        if run.confirm(id,true) then render(true,entry) end
                    end)
                    return
                end
                stage:SetAttribute("Room",title)
                stage:SetAttribute("Wave",run.wave())
                print("[C27]",player.Name,title,"Wave",run.wave())
                -- Leave the player outside the defeat prompt when arriving.
                local offset = if index == 3 then v(0,0,-12) else v(12,0,0)
                button(entry+offset,red,title,"Simulate defeat",function()
                    if run.defeat() then render(true,entry) end
                end)
                for key, actor in run.live do
                    local feet = point(actor.feet)
                    button(feet,teal,actor.kind,"Clear test marker",function()
                        if run.clear(key) then render(false,feet) end
                    end)
                end
            end
            render(true,Vector3.zero)
        end
        start()
    end
    player.CharacterAdded:Connect(characterAdded)
    if player.Character then task.spawn(characterAdded,player.Character) end
end
players.PlayerRemoving:Connect(function(player)
    local stage = slots[player]
    if stage then stage:Destroy() end
    slots[player] = nil
end)
players.PlayerAdded:Connect(join)
for _, player in players:GetPlayers() do join(player) end
