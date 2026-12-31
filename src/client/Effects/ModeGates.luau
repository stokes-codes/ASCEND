--!strict
-- What this screen adds to the lobby's gates: a veil of light with the name of the mode, and who is walking into one.
local Workspace = game:GetService("Workspace")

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
}

local VEIL = Vector3.new(7, 10.4, 0.1)
local Z = -18.6

function Gates.sizeText(mode: Mode): string
    if not mode.isOpen then
        return "Coming soon"
    end
    if mode.world == "Limitless" then
        return "1 to 4 players"
    end
    return if mode.size == 1 then "1 player" else `{mode.size} players`
end

local function floorOf(): BasePart?
    local tower = Workspace:FindFirstChild("Tower")
    local room = tower and tower:FindFirstChild("Sanctuary")
    local floor = if room and room:GetAttribute("Lobby") == true then room:FindFirstChild("Floor") else nil
    return if floor and floor:IsA("BasePart") then floor else nil
end

local function originOf(floor: BasePart): CFrame
    return floor.CFrame * CFrame.new(0, floor.Size.Y / 2, 0)
end

local function makeVeil(mode: Mode, gate: number, origin: CFrame, parent: Instance)
    local part = Instance.new("Part")
    part.Name = "Veil" .. mode.id
    part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
    part.Size = VEIL
    -- Turned round, so that the front looks into the hall.
    part.CFrame = origin * CFrame.new(gate, VEIL.Y / 2, Z) * CFrame.Angles(0, math.pi, 0)
    part.Material = Enum.Material.Neon
    part.Color = assert(Theme.color(if mode.isOpen then "violet" else "locked"), "veil")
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
    line(mode.name, 58, 0.26, if mode.isOpen then "ivory" else "silver", true)
    line(Gates.sizeText(mode), 28, 0.4, if mode.isOpen then "gold" else "silver", false)
end

-- Where the shop is, from the middle of the floor (server/Art/Layout.lobby.shop), and how near counts.
local SHOP, NEAR = Vector3.new(37, 0, 4), Vector3.new(6.5, 20, 7)

function Gates.new(list: { Mode }, gateAt: (x: number, z: number) -> string?): Handle
    local folder: Folder? = nil
    local floorNow: BasePart? = nil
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
            if floor then
                local made = Instance.new("Folder")
                made.Name = "ASCENDModeGates"
                for _, mode in list do
                    if mode.gate then
                        makeVeil(mode, mode.gate, originOf(floor), made)
                    end
                end
                made.Parent = Workspace
                folder = made
            end
        end,
        at = function(character)
            local at = placeOf(character)
            -- Somebody on another floor is not at a gate.
            return if at and math.abs(at.Y) < 20 and at.Z > -22 then gateAt(at.X, at.Z) else nil
        end,
        atShop = function(character)
            local at = placeOf(character)
            local off = if at then at - SHOP else nil
            return off ~= nil and math.abs(off.X) < NEAR.X and math.abs(off.Y) < NEAR.Y and math.abs(off.Z) < NEAR.Z
        end,
    }
end

return table.freeze(Gates)
