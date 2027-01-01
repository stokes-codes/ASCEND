--!strict
-- What this screen adds to the lobby's gates: a light with the name of the mode, and who is walking into one.
-- The server has built one of two lobbies, and the name of the room says which: "Lobby", or the "Bastion" (shared/Bastion),
-- where each number of players also has a spot to stand on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Bastion = require(ReplicatedStorage.ASCEND.Bastion)
local BastionPortals = require(script.Parent.BastionPortals)
local ModeScreen = require(script.Parent.Parent.UI.ModeScreen)
local Theme = require(script.Parent.Parent.UI.Slice0UITheme)

local Gates = {}

type Mode = { id: string, world: "Tower" | "Limitless", name: string, line: string, size: number, isOpen: boolean, gate: number? }
export type Handle = {
    -- The veils are only there while a mode can be picked, so no scene shows them.
    show: (isShown: boolean) -> (),
    -- The gate a character stands in, else nil.
    at: (character: Model?) -> string?,
    -- Right before the shop's plinths.
    atShop: (character: Model?) -> boolean,
    -- The way to play whose spot they stand on, and whether they are in the lobby at all.
    atBay: (character: Model?) -> (string?, boolean),
    -- How far the time on that spot is, 0 to 1.
    -- What stands under the name of each spot.
    setTeams: (lines: { [string]: string }) -> (),
    fill: (bay: string?, share: number) -> (),
}

-- TeamController tells the share this often.
local FILL, FADE = TweenInfo.new(0.2, Enum.EasingStyle.Linear), TweenInfo.new(0.35)
local VEIL = Vector3.new(7, 10.4, 0.1)
-- Before the gates of the lobby.
local Z = -18.6

function Gates.sizeText(mode: Mode): string
    if not mode.isOpen then
        return "Coming soon"
    end
    return "1 to 4 players"
end

function Gates.bayText(mode: Mode): string
    return if not mode.isOpen then "Coming soon" elseif mode.size == 1 then "1 player" else `{mode.size} players`
end

local function floorOf(): BasePart?
    local tower = Workspace:FindFirstChild("Tower")
    local room = tower and (tower:FindFirstChild("Bastion") or tower:FindFirstChild("Lobby"))
    local floor = room and room:FindFirstChild("Floor")
    return if floor and floor:IsA("BasePart") then floor else nil
end

local function originOf(floor: BasePart): CFrame
    return floor.CFrame * CFrame.new(0, floor.Size.Y / 2, 0)
end

-- `at` is the floor under the veil.
local function makeVeil(mode: Mode, at: CFrame, parent: Instance)
    local part = Instance.new("Part")
    part.Name = "Veil" .. mode.id
    part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
    part.Size = VEIL
    -- Turned round, so that the front looks into the hall.
    part.CFrame = at * CFrame.new(0, VEIL.Y / 2, 0) * CFrame.Angles(0, math.pi, 0)
    part.Material = Enum.Material.Neon
    part.Color = assert(Theme.color(if not mode.isOpen then "locked" elseif mode.world == "Limitless" then "crimson" else "violet"), "veil")
    part.Transparency = if mode.isOpen then 0.72 else 0.85
    part.Parent = parent

    local gui = Instance.new("SurfaceGui")
    gui.Face, gui.LightInfluence, gui.Brightness = Enum.NormalId.Front, 0, 1.4
    gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 40
    gui.MaxDistance = 90
    gui.Parent = part
    local function line(text: string, size: number, y: number, color: string, isTitle: boolean)
        local label = Instance.new("TextLabel")
        label.Text = text
        Theme.styleLabel(label, size, color, isTitle)
        label.TextXAlignment = Enum.TextXAlignment.Center
        label.Position, label.Size = UDim2.fromScale(0, y), UDim2.fromScale(1, 0.16)
        label.Parent = gui
    end
    line(ModeScreen.worldName(mode.world), 58, 0.26, if mode.isOpen then "ivory" else "silver", true)
    line(Gates.sizeText(mode), 28, 0.4, if mode.isOpen then "gold" else "silver", false)
end

-- A sign over a spot of the Bastion, and a plate that fills up while somebody stands there.
local function makeBay(mode: Mode, at: CFrame, parent: Instance): BasePart
    local color = assert(Theme.color(if not mode.isOpen then "locked" elseif mode.world == "Limitless" then "crimson" else "violet"), "bay")
    local plate = Instance.new("Part")
    plate.Name = "Bay" .. mode.id
    plate.Shape = Enum.PartType.Cylinder
    plate.Anchored, plate.CanCollide, plate.CanQuery, plate.CanTouch, plate.CastShadow = true, false, false, false, false
    plate.Size = Vector3.new(0.08, 0.1, 0.1)
    plate.CFrame = at * CFrame.new(0, 0.26, 0) * CFrame.Angles(0, 0, math.pi / 2)
    plate.Material, plate.Color, plate.Transparency = Enum.Material.Neon, color, 1
    plate.Parent = parent

    local gui = Instance.new("BillboardGui")
    gui.Name = "Sign"
    -- The offset turns with the plate, which lies on its side: its x points up.
    gui.Size, gui.StudsOffsetWorldSpace = UDim2.fromScale(6, 2.2), Vector3.new(5.4, 0, 0)
    gui.LightInfluence, gui.MaxDistance = 0, 60
    gui.Parent = plate
    local label = Instance.new("TextLabel")
    label.Text = Gates.bayText(mode)
    Theme.styleLabel(label, 22, if mode.isOpen then "ivory" else "silver", true)
    label.TextXAlignment, label.TextScaled = Enum.TextXAlignment.Center, true
    label.Size = UDim2.fromScale(1, 0.58)
    label.Parent = gui
    -- Who waits here: "1 of 2 · Open".
    local team = label:Clone()
    team.Name, team.Text = "Team", ""
    team.Position, team.Size = UDim2.fromScale(0, 0.6), UDim2.fromScale(1, 0.4)
    team.Parent = gui
    return plate
end

-- Where the shop is, from the middle of the floor (server/Art/Layout.lobby.shop), and how near counts.
local SHOP, NEAR = Vector3.new(37, 0, 4), Vector3.new(6.5, 20, 7)

function Gates.new(list: { Mode }, gateAt: (x: number, z: number) -> string?): Handle
    local folder: Folder? = nil
    local floorNow: BasePart? = nil
    local isBastion = false
    local bays: { [string]: BasePart } = {}
    local filled: { [string]: number } = {}
    local function placeOf(character: Model?): Vector3?
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local floor = floorNow
        return if floor and root and root:IsA("BasePart") then originOf(floor):PointToObjectSpace(root.Position) else nil
    end
    return {
        show = function(isShown)
            local floor = if isShown then floorOf() else nil
            if floor == floorNow and (folder ~= nil) == (floor ~= nil) then
                return
            end
            if folder then
                folder:Destroy()
                folder = nil
            end
            floorNow = floor
            table.clear(bays)
            table.clear(filled)
            if floor then
                local origin = originOf(floor)
                isBastion = floor.Parent ~= nil and floor.Parent.Name == "Bastion"
                local made = Instance.new("Folder")
                made.Name = "ASCENDModeGates"
                local function on(at: { number }): CFrame
                    return origin * CFrame.new(at[1], 0, at[2])
                end
                for _, mode in list do
                    if not isBastion then
                        if mode.gate then
                            makeVeil(mode, on({ mode.gate, Z }), made)
                        end
                        continue
                    end
                    for _, gate in Bastion.gates do
                        if gate.world == mode.world and mode.size == 1 then
                            BastionPortals.make(mode.world, if mode.isOpen then ModeScreen.worldName(mode.world) else "Coming soon", on(gate.at), gate.front, made)
                        end
                    end
                    for _, bay in Bastion.bays do
                        if bay.mode == mode.id then
                            bays[mode.id] = makeBay(mode, on(bay.at), made)
                        end
                    end
                end
                made.Parent = Workspace
                folder = made
            end
        end,
        at = function(character)
            local at = placeOf(character)
            if isBastion then
                return if at and math.abs(at.Y) < 20 then Bastion.gateAt(at.X, at.Z) else nil
            end
            -- Somebody on another floor is not at a gate.
            return if at and math.abs(at.Y) < 20 and at.Z > -22 then gateAt(at.X, at.Z) else nil
        end,
        atShop = function(character)
            local at = placeOf(character)
            if isBastion then
                return at ~= nil and math.abs(at.Y) < NEAR.Y and Bastion.isAtShop(at.X, at.Z)
            end
            local off = if at then at - SHOP else nil
            return off ~= nil and math.abs(off.X) < NEAR.X and math.abs(off.Y) < NEAR.Y and math.abs(off.Z) < NEAR.Z
        end,
        atBay = function(character)
            local at = placeOf(character)
            if not isBastion or not at or math.abs(at.Y) > 20 or math.abs(at.X) > Bastion.width / 2 or math.abs(at.Z) > Bastion.depth / 2 then
                return nil, false
            end
            return Bastion.bayAt(at.X, at.Z), true
        end,
        setTeams = function(lines)
            for id, plate in bays do
                local sign = plate:FindFirstChild("Sign")
                local team = sign and sign:FindFirstChild("Team")
                if team and team:IsA("TextLabel") then
                    team.Text = lines[id] or ""
                end
            end
        end,
        fill = function(bay, share)
            for id, plate in bays do
                local part = if id == bay then share else 0
                local before = filled[id] or 0
                filled[id] = part
                if part == before then
                    continue
                elseif part == 0 then
                    TweenService:Create(plate, FADE, { Transparency = 1 }):Play()
                    continue
                elseif before == 0 then
                    plate.Size = Vector3.new(0.08, 0.1, 0.1)
                end
                local wide = Bastion.bayReach * 2 * part
                TweenService:Create(plate, FILL, { Size = Vector3.new(0.08, wide, wide), Transparency = 0.35 }):Play()
            end
        end,
    }
end

return table.freeze(Gates)
