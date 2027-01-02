--!strict
-- Plays the short scenes, on this screen only, each once per visit: waking up in the Sanctuary, the roll for a power, the
-- first look at Floor 1, the rise of every boss and the farewell of a beaten one. The server is not told and does not wait, so a scene must never keep a player from
-- their fight: Skip, a combat key, a hit, or the end of the fight gives the camera back.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CutsceneOverlay = require(script.Parent.Parent.UI.CutsceneOverlay)
local CutsceneShots = require(script.Parent.Parent.Effects.CutsceneShots)
local EndingShots = require(script.Parent.Parent.Effects.EndingShots)
local EndingStage = require(script.Parent.Parent.Effects.EndingStage)
local Farewell = require(script.Parent.Parent.Effects.Farewell)
local FarewellStage = require(script.Parent.Parent.Effects.FarewellStage)
local FinishMotion = require(script.Parent.Parent.Effects.FinishMotion)
local KeeperWalk = require(script.Parent.Parent.Effects.KeeperWalk)
local PowerRoll = require(script.Parent.Parent.Effects.PowerRoll)
local RollMotion = require(script.Parent.Parent.Effects.RollMotion)

local STEP, HOLD = "ASCENDCutscene", "ASCENDCutsceneHold"
local REMOTE_TIMEOUT = 10
-- How long the server's move to the arena may take to show here.
local ARRIVE_SECONDS = 1.5
local ARRIVE_DISTANCE = 60
-- The press that entered the tower can still be held down when the scene starts.
local INPUT_GRACE = 0.35
-- Covers touch controls and anything else that moves the player without a key press here.
local WALKED = 1
-- The combat HUD would show around the bars.
local HUD = "ASCENDSlice0"
-- GateController's light. It has the camera until this is gone.
local PORTAL = "ASCENDPortal"
-- The initial loading screen. Scenes wait until it is gone so nothing plays behind the curtain.
local CURTAIN = "ASCENDCurtain"
-- Later than this the boss is almost up, and the fight matters more.
local LATEST = 2
-- In a farewell the fire of the boss is the brighter light.
local FAREWELL_LAMP = 0.45
-- A boss enters for 5 s and stays where it is. Its copy for the farewell is made when it has its full shape.
local ENTERED, COPY_AFTER = 4.5, 5.2
-- A light of its own for a boss, in studs from its feet: a room is still dark while the player arrives.
local LAMP = CFrame.new(3, 9, -11)
local LAMP_COLOR, LAMP_RANGE, LAMP_BRIGHTNESS = Color3.fromRGB(255, 226, 196), 34, 1.5
-- How long a newcomer looks at a dark screen while the Sanctuary and its Keeper load.
local OPENING_SECONDS = 6
local ASK_SECONDS, ASK_TIMES = 2.2, 6
-- Joshua, 2026-12-29: "make rolls always give you flame (for now)". The server decides whether it accepts it.
local ROLLED = "Flame"
-- Somebody who does not press gets their roll after this long.
local ROLL_WAIT = 10
-- Under the bars and Skip.
local DARK_ORDER = 39
-- The two endings.
local DAYLIGHT, NIGHT = Color3.fromRGB(255, 249, 236), Color3.fromRGB(14, 9, 24)
local LIFT_SECONDS = 1.2
-- So long the same body has to be there before an ending begins.
local SETTLED = 1
-- Normally the models are here before the player has answered. After this long the scene begins with those that are.
local LOAD_SECONDS = 10
-- The sheet stays closed until the new place has its light.
local DRAWN = 1.6
-- What the words at the altar say: E, a click, a tap, or X on a controller.
local ROLL_KEYS = { [Enum.KeyCode.E] = true, [Enum.KeyCode.ButtonX] = true }
-- After this long without an answer the menu comes back, so nobody is stuck without a power.
local POWER_WAIT = 3
-- A scene that holds the player still is not ended by the keys they walk with.
local WALK_KEYS = {
    [Enum.KeyCode.W] = true, [Enum.KeyCode.A] = true, [Enum.KeyCode.S] = true, [Enum.KeyCode.D] = true,
    [Enum.KeyCode.Up] = true, [Enum.KeyCode.Left] = true, [Enum.KeyCode.Down] = true, [Enum.KeyCode.Right] = true,
    [Enum.KeyCode.Space] = true, [Enum.KeyCode.Thumbstick1] = true, [Enum.KeyCode.Thumbstick2] = true,
}

type Scene = {
    title: string, subtitle: string, shots: CutsceneShots.Scene, frame: CFrame,
    -- Seconds since the scene began.
    age: () -> number,
    -- Holds the player where they are. Without it their first step ends the scene.
    holds: boolean,
    -- Only Skip and Return end it, not a combat key.
    patient: boolean,
    still: boolean,
    -- So many seconds without a camera path: the player keeps camera and controls.
    free: number?,
    isOver: () -> boolean,
    step: ((age: number) -> ())?,
    -- Which way the held player walks by themselves, as Player:Move takes it.
    walk: ((age: number) -> Vector3)?,
    done: (() -> ())?,
}
type Playing = {
    scene: Scene, startedAt: number, startAt: Vector3,
    character: Model, root: BasePart, humanoid: Humanoid,
    camera: Camera, cameraType: Enum.CameraType, connections: { RBXScriptConnection },
}

local function getBody(): (Model?, BasePart?, Humanoid?)
    local character = Players.LocalPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if character and humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
        return character, root, humanoid
    end
    return nil, nil, nil
end

-- Level with the floor, the way `part` faces.
local function ahead(part: BasePart, position: Vector3): CFrame?
    local facing = part.CFrame.LookVector * Vector3.new(1, 0, 1)
    return if facing.Magnitude < 1e-3 then nil else CFrame.lookAlong(position, facing)
end

-- `onArise` puts the player on their knees and lets them get up. `onSettle` ends that when the opening is over.
local function new(onArise: (() -> boolean)?, onSettle: (() -> ())?)
    local arise = onArise or function(): boolean
        return true
    end
    local settle = onSettle or function() end
    local overlay: CutsceneOverlay.CutsceneOverlayHandle? = nil
    local playing: Playing? = nil
    local hiddenHud: ScreenGui? = nil
    -- The power the server says you have, and until when the menu waits for that answer. The menu would ask for it again.
    local power: string?, powerDue = nil, 0
    local floor, fighting = 0, false
    local isNew = false
    -- The server's number. Hits in a fight never change Humanoid.Health.
    local health: number? = nil
    -- Once per visit to the game. A retry goes straight to the fight.
    local seen: { [string]: boolean } = {}

    local function hideHud()
        local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local hud = if playerGui then playerGui:FindFirstChild(HUD) else nil
        if hud and hud:IsA("ScreenGui") and hud.Enabled then
            hud.Enabled = false
            hiddenHud = hud
        end
    end

    local function showHud()
        -- Not before this key press is over: the menu would take the Return that skipped the scene as its own.
        task.defer(function()
            while not playing and not power and os.clock() < powerDue do
                task.wait()
            end
            if not playing and hiddenHud then
                hiddenHud.Enabled = true
                hiddenHud = nil
            end
        end)
    end

    local function finish()
        local current = playing
        if not current then
            return
        end
        playing = nil
        RunService:UnbindFromRenderStep(STEP)
        if current.scene.holds then
            RunService:UnbindFromRenderStep(HOLD)
        end
        for _, connection in current.connections do
            connection:Disconnect()
        end
        if overlay then
            overlay.hide()
        end
        showHud()
        -- Leave it alone if something else took the camera in the meantime.
        if not current.scene.free and current.camera.CameraType == Enum.CameraType.Scriptable then
            current.camera.CameraType = current.cameraType
        end
        if current.scene.done then
            current.scene.done()
        end
    end

    local function step()
        local current = playing
        if not current then
            return
        end
        local scene, humanoid = current.scene, current.humanoid
        local age = scene.age()
        -- Without a picture of its own the scene leaves the camera and the legs to the player.
        local free = scene.free
        local at, look = CutsceneShots.sample(scene.shots, age, scene.still)
        local moved = (current.root.Position - current.startAt) * Vector3.new(1, 0, 1)
        local walks = not scene.holds and not free and os.clock() - current.startedAt > INPUT_GRACE
            and (humanoid.MoveDirection.Magnitude > 0.1 or moved.Magnitude > WALKED)
        local isDone = if free then age >= free else not at or not look
        if isDone or walks or scene.isOver() or humanoid.Health <= 0
            or Players.LocalPlayer.Character ~= current.character
            or Workspace.CurrentCamera ~= current.camera then
            finish()
            return
        end
        if at and look then
            local place = scene.frame * Vector3.new(at.x, at.y, at.z)
            current.camera.CFrame = CFrame.lookAt(place, scene.frame * Vector3.new(look.x, look.y, look.z))
        end
        if scene.step then
            scene.step(age)
        end
    end

    -- Right after the game has read the player's keys.
    local function hold()
        local current = playing
        if current then
            local walk = current.scene.walk
            Players.LocalPlayer:Move(if walk then walk(current.scene.age()) else Vector3.zero)
            current.humanoid.Jump = false
        end
    end

    local function play(scene: Scene): boolean
        local character, root, humanoid = getBody()
        local camera, shown = Workspace.CurrentCamera, overlay
        if playing or not camera or not shown or not character or not root or not humanoid then
            return false
        end
        local current: Playing = {
            scene = scene, startedAt = os.clock(), startAt = root.Position,
            character = character, root = root, humanoid = humanoid,
            camera = camera, cameraType = camera.CameraType, connections = {},
        }
        playing = current
        if not scene.free then
            camera.CameraType = Enum.CameraType.Scriptable
        end
        hideHud()
        shown.show({ title = scene.title, subtitle = scene.subtitle, onSkip = finish })
        if not scene.patient then
            table.insert(current.connections, UserInputService.InputBegan:Connect(function(input, processed)
                local isPress = input.UserInputType == Enum.UserInputType.Keyboard
                    or input.UserInputType == Enum.UserInputType.MouseButton1
                    or input.UserInputType == Enum.UserInputType.Gamepad1
                local isStep = scene.holds and WALK_KEYS[input.KeyCode]
                if isPress and not isStep and not processed and os.clock() - current.startedAt > INPUT_GRACE then
                    finish()
                end
            end))
        end
        if scene.holds then
            RunService:BindToRenderStep(HOLD, Enum.RenderPriority.Input.Value + 1, hold)
        end
        RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, step)
        step()
        return true
    end

    -- The room the player stands in, once the server has moved them and it has arrived here.
    local function hasArrived(root: BasePart): boolean
        for _, folder in Workspace:GetChildren() do
            if not folder:IsA("Folder") then
                continue
            end
            -- Every player in the tower has a room of this name.
            for _, room in folder:GetChildren() do
                -- The middle of the model will not do: effect parts parked at the world origin pull it away.
                local ground = if room.Name == "CinderLanding" then room:FindFirstChild("Floor") else nil
                if ground and ground:IsA("BasePart") and (ground.Position - root.Position).Magnitude < ARRIVE_DISTANCE then
                    return true
                end
            end
        end
        return false
    end

    local function isFightOver(on: number): () -> boolean
        return function()
            return not fighting or floor ~= on
        end
    end

    local function clock(): () -> number
        local startedAt = os.clock()
        return function()
            return os.clock() - startedAt
        end
    end

    local function isLoadingScreenUp(): boolean
        local player = Players.LocalPlayer
        if player:GetAttribute("LoadingCurtain") == true then
            return true
        end
        local playerGui = player:FindFirstChildOfClass("PlayerGui")
        return playerGui ~= nil and playerGui:FindFirstChild(CURTAIN) ~= nil
    end

    local function enterCinderLanding()
        while fighting and floor == 1 and isLoadingScreenUp() do
            task.wait()
        end
        local deadline = os.clock() + ARRIVE_SECONDS
        while fighting and floor == 1 and os.clock() < deadline do
            local _, root = getBody()
            if root and hasArrived(root) then
                local frame = ahead(root, root.Position)
                if frame then
                    play({
                        title = "Cinder Landing", subtitle = "Floor 1", shots = CutsceneShots.CinderLanding, frame = frame,
                        age = clock(), holds = false, patient = false, still = false, isOver = isFightOver(1),
                    })
                end
                return
            end
            task.wait(0.05)
        end
    end

    -- The player's own boss is the nearest. Everybody in the tower can have one.
    local function findBoss(root: BasePart, kind: string): Model?
        local enemies = Workspace:FindFirstChild("Enemies")
        local nearest: Model?, least = nil, 120
        for _, model in if enemies then enemies:GetChildren() else {} do
            local body = if model:IsA("Model") and model:GetAttribute("ArchetypeId") == kind then model.PrimaryPart else nil
            local distance = if body then (body.Position - root.Position).Magnitude else math.huge
            if distance < least then
                nearest, least = model :: Model, distance
            end
        end
        return nearest
    end

    local function isCrossing(): boolean
        local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
        return playerGui ~= nil and playerGui:FindFirstChild(PORTAL) ~= nil
    end

    local function makeLamp(frame: CFrame, share: number): Part
        local lamp = Instance.new("Part")
        lamp.Name = "ASCENDSceneLamp"
        lamp.Anchored, lamp.CanCollide, lamp.CanQuery, lamp.CanTouch = true, false, false, false
        lamp.Transparency = 1
        lamp.Size = Vector3.one
        lamp.CFrame = frame * LAMP
        local light = Instance.new("PointLight")
        light.Color, light.Range, light.Brightness = LAMP_COLOR, LAMP_RANGE, LAMP_BRIGHTNESS * share
        light.Parent = lamp
        lamp.Parent = Workspace
        return lamp
    end

    -- Runs on the server's clock like the boss itself, so a late start joins in and never shows it standing twice. Nothing can
    -- hurt the player before it ends, so only Skip and Return end it earlier.
    local function enterBoss(on: number, scene: CutsceneShots.Boss)
        while fighting and floor == on and isLoadingScreenUp() do
            task.wait()
        end
        local deadline = os.clock() + scene.from + LATEST + ARRIVE_SECONDS
        while fighting and floor == on and os.clock() < deadline do
            local _, root = getBody()
            local boss = if root then findBoss(root, scene.kind) else nil
            local body = if boss then boss.PrimaryPart else nil
            local spawnedAt = if boss then tonumber(boss:GetAttribute("SpawnedAt")) else nil
            if boss and body and spawnedAt then
                local function age(): number
                    return Workspace:GetServerTimeNow() - spawnedAt - scene.from
                end
                if age() > LATEST then
                    return
                elseif age() >= 0 and not isCrossing() then
                    local height = tonumber(boss:GetAttribute("BodyHeight")) or 0
                    local frame = ahead(body, body.Position - Vector3.yAxis * height)
                    if frame then
                        local lamp = makeLamp(frame, 1)
                        local isShown = play({
                            title = scene.title, subtitle = scene.line, shots = scene.shots,
                            frame = frame, age = age, holds = true, patient = true, still = false,
                            isOver = function()
                                return isFightOver(on)() or boss.Parent == nil
                            end,
                            done = function()
                                lamp:Destroy()
                            end,
                        })
                        if not isShown then
                            lamp:Destroy()
                        end
                    end
                    return
                end
            end
            task.wait()
        end
    end

    -- The boss of this floor for its farewell, made while it still lives. Its weapon stays until the player leaves the floor.
    local stage: FarewellStage.Stage?, stageOn, stageHome = nil, 0, CFrame.identity
    local wonIn: string? = nil

    local function dropStage()
        if stage then
            stage.close()
        end
        stage, stageOn = nil, 0
    end

    local function prepareFarewell(on: number, farewell: CutsceneShots.Farewell)
        local home: CFrame? = nil
        while fighting and floor == on do
            local _, root = getBody()
            local boss = if root then findBoss(root, farewell.kind) else nil
            local body = if boss then boss.PrimaryPart else nil
            local spawnedAt = if boss then tonumber(boss:GetAttribute("SpawnedAt")) else nil
            if boss and body and spawnedAt then
                local age = Workspace:GetServerTimeNow() - spawnedAt
                if age < ENTERED then
                    home = ahead(body, body.Position - Vector3.yAxis * (tonumber(boss:GetAttribute("BodyHeight")) or 0))
                elseif not home then
                    return
                elseif age >= COPY_AFTER then
                    local made = FarewellStage.new(boss, farewell, GuiService.ReducedMotionEnabled)
                    if not made then
                        return
                    end
                    stage, stageOn, stageHome = made, on, home
                    Farewell.shared.ready(on)
                    -- Without a place for the player the scene is wherever the boss falls.
                    while not farewell.pad and stage == made and boss.Parent do
                        local now = ahead(body, body.Position)
                        if now then
                            stageHome = now.Rotation + Vector3.new(now.X, home.Y, now.Z)
                        end
                        task.wait()
                    end
                    return
                end
            end
            task.wait(0.1)
        end
    end

    -- Begins when the light of the final kill is over. The player faces the boss where it entered the floor.
    local function enterFarewell(encounterId: string, farewell: CutsceneShots.Farewell)
        local reduced = GuiService.ReducedMotionEnabled
        if not reduced then
            task.wait(FinishMotion.SECONDS)
        end
        local function over()
            if stage then
                stage.settle()
            end
            Farewell.shared.finish(encounterId)
        end
        local character, root, humanoid = getBody()
        local shown = stage
        if wonIn ~= encounterId or not shown or not character or not root or not humanoid then
            over()
            return
        end
        local startedAt = Workspace:GetServerTimeNow()
        local home, pad, said = stageHome, farewell.pad, nil :: string?
        if pad then
            local spot = home * Vector3.new(pad.x, home:PointToObjectSpace(root.Position).Y, pad.z)
            root.CFrame = CFrame.lookAlong(spot, -home.LookVector)
            root.AssemblyLinearVelocity = Vector3.zero
        end
        shown.begin(startedAt, home)
        local lamp = makeLamp(home, FAREWELL_LAMP)
        -- The sign of the gate opens in the middle of the picture, and shines through everything.
        local signs: { BillboardGui } = {}
        local function cover(item: Instance)
            if item:IsA("BillboardGui") and item.Enabled then
                item.Enabled = false
                table.insert(signs, item)
            end
        end
        local tower = Workspace:FindFirstChild("Tower")
        local arrives = if tower then tower.DescendantAdded:Connect(cover) else nil
        for _, item in if tower then tower:GetDescendants() else {} do
            cover(item)
        end
        local function done()
            lamp:Destroy()
            if arrives then
                arrives:Disconnect()
            end
            for _, sign in signs do
                sign.Enabled = true
            end
            over()
        end
        local isShown = play({
            title = "", subtitle = "", shots = farewell.shots, frame = home,
            age = function()
                return Workspace:GetServerTimeNow() - startedAt
            end,
            holds = pad ~= nil, patient = true, still = reduced, free = if pad then nil else farewell.seconds,
            isOver = function()
                return wonIn ~= encounterId
            end,
            step = function(age: number)
                shown.step(age)
                local line = CutsceneShots.lineAt(farewell.lines, age)
                local text = if line then line.text else ""
                if text ~= said and overlay then
                    said = text
                    overlay.setSubtitle(text, if line then line.speaker else nil)
                end
            end,
            done = done,
        })
        if not isShown then
            done()
        end
    end

    local function makeSheet(color: Color3): (ScreenGui, Frame)
        local gui = Instance.new("ScreenGui")
        gui.Name = "ASCENDOpening"
        gui.IgnoreGuiInset = true
        gui.ResetOnSpawn = false
        gui.DisplayOrder = DARK_ORDER
        local sheet = Instance.new("Frame")
        sheet.Size = UDim2.fromScale(1, 1)
        sheet.BorderSizePixel = 0
        sheet.BackgroundColor3 = color
        sheet.Parent = gui
        gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
        return gui, sheet
    end

    local function choosePower(power: string)
        local ascend = ReplicatedStorage:FindFirstChild("ASCEND")
        local network = ascend and ascend:FindFirstChild("Network")
        local remote = network and network:FindFirstChild("ChoosePower")
        if remote and remote:IsA("RemoteEvent") then
            remote:FireServer({ powerId = power })
        end
    end

    local function rollPrompt(): string
        local input = UserInputService:GetLastInputType()
        if input == Enum.UserInputType.Touch then
            return "Tap to roll"
        elseif string.find(input.Name, "Gamepad", 1, true) then
            return "Press X to roll"
        end
        return "Press E or click to roll"
    end

    -- The scene stands still at RollMotion.READY until the press. Skip gives the same power without the show.
    local function enterRoll(middle: CFrame, onDone: () -> ())
        local character, root = getBody()
        local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
        -- A new body can stand somewhere else. Then the menu offers the power.
        local isHere = root ~= nil and (root.Position - middle.Position).Magnitude < ARRIVE_DISTANCE
        if fighting or not character or not root or not isHere or not playerGui then
            onDone()
            showHud()
            return
        end
        local scenery, reduced = CutsceneShots.Roll, GuiService.ReducedMotionEnabled
        local pad, altar = scenery.pad, scenery.altar
        root.CFrame = middle * CFrame.new(pad.x, middle:PointToObjectSpace(root.Position).Y, pad.z)
        local wheel = PowerRoll.new(middle * CFrame.new(altar.x, 0, altar.z), ROLLED, playerGui)
        local startedAt, rolledAt = os.clock(), nil :: number?
        local pressed, asked, said = false, false, nil :: string?
        local function ask()
            if not asked and not power then
                asked = true
                powerDue = os.clock() + POWER_WAIT
                choosePower(ROLLED)
            end
        end
        local connection = UserInputService.InputBegan:Connect(function(input, processed)
            local kind = input.UserInputType
            local isPress = ROLL_KEYS[input.KeyCode] or kind == Enum.UserInputType.MouseButton1
                or kind == Enum.UserInputType.Touch
            if isPress and not processed and os.clock() - startedAt > INPUT_GRACE then
                pressed = true
            end
        end)
        local function age(): number
            local now = os.clock()
            local waited = now - startedAt
            if not rolledAt and waited >= RollMotion.READY and (pressed or waited >= ROLL_WAIT) then
                rolledAt = now
            end
            return if rolledAt then RollMotion.READY + now - rolledAt else math.min(waited, RollMotion.READY)
        end
        local function done()
            connection:Disconnect()
            wheel.close()
            ask()
            onDone()
        end
        local isShown = play({
            title = "", subtitle = "", shots = scenery.shots, frame = middle,
            age = age, holds = true, patient = true, still = reduced,
            isOver = function()
                return fighting
            end,
            step = function(time: number)
                wheel.step(time, rollPrompt())
                if time >= RollMotion.LAND then
                    ask()
                end
                local line = CutsceneShots.lineAt(scenery.lines, time)
                local text = if line then line.text else ""
                if text ~= said and overlay then
                    said = text
                    overlay.setSubtitle(text, if line then line.speaker else nil)
                end
            end,
            done = done,
        })
        if not isShown then
            connection:Disconnect()
            wheel.close()
            onDone()
            showHud()
        end
    end

    local function enterOpening()
        while not fighting and isLoadingScreenUp() do
            task.wait()
        end
        if fighting then
            return
        end
        local reduced = GuiService.ReducedMotionEnabled
        local opening = CutsceneShots.Opening
        local dark, sheet = makeSheet(Color3.new(0, 0, 0))
        local deadline = os.clock() + OPENING_SECONDS
        while not fighting do
            -- The menu works behind the dark too, and a key would press it.
            hideHud()
            local _, root = getBody()
            local middle = KeeperWalk.findMiddle()
            local keeper = if root then KeeperWalk.find() else nil
            local isLate = os.clock() >= deadline
            -- A Keeper who loads later still walks in. The body kneels before the first picture.
            local isHere = root ~= nil and middle ~= nil and (root.Position - middle.Position).Magnitude < ARRIVE_DISTANCE
            if root and middle and isHere and (keeper or isLate) and arise() then
                -- Players appear anywhere on the pad. In the dark they are moved to its middle, towards the gate.
                local pad = opening.pad
                root.CFrame = middle * CFrame.new(pad.x, middle:PointToObjectSpace(root.Position).Y, pad.z)
                local said: string? = nil
                local function done()
                    dark:Destroy()
                    settle()
                    enterRoll(middle, function()
                        if keeper then
                            keeper.leave(reduced or fighting)
                        end
                    end)
                end
                local isShown = play({
                    title = "", subtitle = "", shots = opening.shots, frame = middle,
                    age = clock(), holds = true, patient = true, still = reduced,
                    isOver = function()
                        return fighting
                    end,
                    step = function(age: number)
                        sheet.BackgroundTransparency = 1 - CutsceneShots.darkness(age)
                        keeper = keeper or KeeperWalk.find()
                        if keeper then
                            keeper.walk(if reduced then math.huge else age)
                        end
                        local line = CutsceneShots.lineAt(opening.lines, age)
                        local text = if line then line.text else nil
                        if text ~= said and overlay then
                            said = text
                            overlay.setSubtitle(text, if line then line.speaker else nil)
                        end
                    end,
                    done = done,
                })
                if not isShown then
                    done()
                end
                return
            elseif isLate then
                break
            end
            task.wait()
        end
        dark:Destroy()
        showHud()
    end

    -- After Floor 100. The sheet covers the way back and the building of the scene, and the title stands over it.
    local function enterEnding(choice: string)
        local ending = EndingShots.Endings[choice]
        if not ending then
            return
        end
        local gui, sheet = makeSheet(if ending.isLight then DAYLIGHT else NIGHT)
        local words: { TextLabel } = {}
        for index, copy in ending.words do
            local word = Instance.new("TextLabel")
            word.BackgroundTransparency, word.TextTransparency, word.TextStrokeTransparency = 1, 1, 1
            word.AnchorPoint = Vector2.new(0.5, 0.5)
            word.Position, word.Size = UDim2.fromScale(0.5, 0.1 + 0.13 * index), UDim2.fromScale(0.86, if index == 1 then 0.14 else 0.07)
            word.Font = if index == 1 then Enum.Font.Merriweather else Enum.Font.GothamMedium
            word.TextColor3, word.TextStrokeColor3 = Color3.new(1, 1, 1), NIGHT
            word.Text, word.TextScaled = copy, true
            local limit = Instance.new("UITextSizeConstraint")
            limit.MaxTextSize = if index == 1 then 72 else 26
            limit.Parent = word
            word.Parent = sheet
            table.insert(words, word)
        end
        local stage: EndingStage.Stage? = nil
        local function lift()
            for _, word in words do
                word:Destroy()
            end
            sheet.BackgroundTransparency = 0
            if stage then
                stage.close()
            end
            local tween = TweenService:Create(sheet, TweenInfo.new(LIFT_SECONDS), { BackgroundTransparency = 1 })
            tween.Completed:Once(function()
                gui:Destroy()
            end)
            tween:Play()
        end
        local isLoaded = false
        task.spawn(function()
            EndingStage.load()
            isLoaded = true
        end)
        -- The server may bring a new body, in the lobby or in the hall, and that would end the scene.
        local player = Players.LocalPlayer
        local deadline, body, since = os.clock() + LOAD_SECONDS, player.Character, os.clock()
        while not fighting and os.clock() < deadline and not (isLoaded and os.clock() - since >= SETTLED) do
            hideHud()
            if player.Character ~= body or not getBody() then
                body, since = player.Character, os.clock()
            end
            task.wait()
        end
        local character = getBody()
        if fighting or not character then
            lift()
            showHud()
            return
        end
        local made = EndingStage.new(ending, character)
        stage = made
        local said: string?, started = nil, clock()
        local isShown = play({
            title = "", subtitle = "", shots = ending.shots, frame = made.frame,
            age = function()
                return started() - DRAWN
            end,
            holds = true, patient = true, still = GuiService.ReducedMotionEnabled,
            isOver = function()
                return fighting
            end,
            step = function(age: number)
                made.step(age)
                local lifted = 1 - math.clamp(age / LIFT_SECONDS, 0, 1)
                sheet.BackgroundTransparency = 1 - math.max(lifted, EndingShots.coverAt(ending, age))
                local card = EndingShots.cardAt(ending, age)
                for _, word in words do
                    word.TextTransparency, word.TextStrokeTransparency = 1 - card, 1 - 0.55 * card
                end
                local line = CutsceneShots.lineAt(ending.lines, age)
                local text = if line then line.text else ""
                if text ~= said and overlay then
                    said = text
                    overlay.setSubtitle(text, if line then line.speaker else nil)
                end
            end,
            done = lift,
        })
        if not isShown then
            lift()
            showHud()
        end
    end

    local function once(name: string, enter: () -> ())
        if not seen[name] then
            seen[name] = true
            -- After everybody has heard the same news: a chest that opens gives the camera back first.
            task.defer(enter)
        end
    end

    local function onRun(update: any)
        if type(update) ~= "table" then
            return
        end
        local wasFighting, before = fighting, floor
        fighting = update.phase == "Combat" or update.phase == "Boss"
        floor = if type(update.floor) == "number" then update.floor else 0
        local farewell = CutsceneShots.Farewells[floor]
        -- After Floor 100 the same win waits for the player's answer. Its scene lasts longer than the wait for the question.
        local isWon = (update.phase == "Cleared" or update.phase == "Conquest") and type(update.encounterId) == "string"
        if update.phase == "Cleared" and isWon and farewell and Farewell.shared.plays(update) then
            if wonIn ~= update.encounterId then
                local encounterId: string = update.encounterId
                wonIn = encounterId
                task.defer(enterFarewell, encounterId, farewell)
            end
        elseif not isWon then
            wonIn = nil
        end
        if stageOn ~= 0 and (stageOn ~= floor or not (fighting or isWon)) then
            dropStage()
        end
        if farewell and fighting and (not wasFighting or floor ~= before) then
            dropStage()
            task.spawn(prepareFarewell, floor, farewell)
        end
        -- A moving camera is what reduced motion asks us to leave out.
        if fighting and (not wasFighting or floor ~= before) and not GuiService.ReducedMotionEnabled then
            if floor == 1 then
                once("CinderLanding", enterCinderLanding)
            else
                local on, scene = floor, CutsceneShots.Bosses[floor]
                if scene then
                    once(scene.kind, function()
                        enterBoss(on, scene)
                    end)
                end
            end
        end
    end

    -- The first-time opening cutscene and power roll play strictly in the pre-lobby prologue.
    -- Once PrologueDone is true, entering Campaign mode never replays them.
    local function openHall()
        local player = Players.LocalPlayer
        if isLoadingScreenUp() then
            return
        end
        if player:GetAttribute("PrologueDone") == true then
            return
        end
        local stage = player:GetAttribute("PrologueStage")
        if stage ~= nil and stage ~= "Awaken" then
            return
        end
        local room = player:GetAttribute("Room")
        if isNew and not power and not fighting and (room == nil or room == "Sanctuary") then
            once("Opening", enterOpening)
        end
    end

    local function onState(update: any)
        if type(update) ~= "table" or type(update.health) ~= "number" then
            return
        end
        if health and update.health < health then
            finish()
        end
        power = if type(update.powerId) == "string" then update.powerId else nil
        -- Only the first report tells whether somebody is new.
        if health == nil and not fighting then
            isNew = CutsceneShots.isNewcomer(update)
        end
        health = update.health
        openHall()
    end

    local function listen(name: string, handle: (update: any) -> ())
        task.spawn(function()
            while true do
                local ascend = ReplicatedStorage:WaitForChild("ASCEND", REMOTE_TIMEOUT)
                local network = ascend and ascend:WaitForChild("Network", REMOTE_TIMEOUT)
                local event = network and network:WaitForChild(name, REMOTE_TIMEOUT)
                if event and event:IsA("RemoteEvent") then
                    event.OnClientEvent:Connect(handle)
                    return
                end
                task.wait(5)
            end
        end)
    end

    -- The first report can be gone before anybody here listens. The server repeats it on request.
    local function askForState()
        for _ = 1, ASK_TIMES do
            task.wait(ASK_SECONDS)
            if health then
                return
            end
            local ascend = ReplicatedStorage:FindFirstChild("ASCEND")
            local network = ascend and ascend:FindFirstChild("Network")
            local request = network and network:FindFirstChild("RequestSnapshot")
            if request and request:IsA("RemoteEvent") then
                request:FireServer({ version = 1 })
            end
        end
    end

    return {
        playEnding = enterEnding,
        init = function() end,
        start = function()
            local player = Players.LocalPlayer
            local playerGui = player:WaitForChild("PlayerGui")
            overlay = CutsceneOverlay.new(playerGui)
            listen("RunChanged", onRun)
            listen("StateChanged", onState)
            player:GetAttributeChangedSignal("Room"):Connect(openHall)
            player:GetAttributeChangedSignal("PrologueStage"):Connect(openHall)
            player:GetAttributeChangedSignal("LoadingCurtain"):Connect(openHall)
            playerGui.ChildRemoved:Connect(function(child)
                if child.Name == CURTAIN then
                    openHall()
                end
            end)
            player:SetAttribute("ClientReady", true)
            task.spawn(askForState)
            openHall()
        end,
    }
end

return table.freeze({ new = new })
