--!strict
-- ART-17 V2.2: Dimensional dark-core swirling portal VFX for Cliffside Bastion V2.
-- Reuses ASCEND's already-uploaded swirl textures from BastionPortals.luau (ZERO new uploads!).
-- Dark abyssal void core + 3 counter-rotating depth layers + restrained rim glow + diegetic signs.

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Parent.UI.Slice0UITheme)

export type WorldLook = {
	outer: number,
	deep: number,
	coreColor: Color3,
	accent: Color3,
	rim: Color3,
	top: number,
	plateY: number,
	plateZ: number,
	label: string,
	sublabel: string,
}

-- Existing uploaded swirl texture IDs reused verbatim from src/client/Effects/BastionPortals.luau
local LOOKS: { [string]: WorldLook } = {
	Tower = {
		outer = 137559528135485,
		deep = 73471628310444,
		coreColor = Color3.fromRGB(10, 6, 18),
		accent = Color3.fromRGB(109, 74, 224),
		rim = Color3.fromRGB(174, 146, 240),
		top = 17.4,
		plateY = 20.6,
		plateZ = 3.25,
		label = "CAMPAIGN",
		sublabel = "TOWER CLIMB",
	},
	Limitless = {
		outer = 138255619419477,
		deep = 121684205873286,
		coreColor = Color3.fromRGB(18, 4, 6),
		accent = Color3.fromRGB(184, 34, 54),
		rim = Color3.fromRGB(224, 92, 98),
		top = 18.6,
		plateY = 21.6,
		plateZ = 3.25,
		label = "LIMITLESS",
		sublabel = "ENDLESS WAVES",
	},
}

local HIGH = { sparks = 7, mist = 4, lightBright = 1.25, lightRange = 22 }
local LOW = { sparks = 2, mist = 0, lightBright = 0.75, lightRange = 14 }
local PIXELS = 24
local WIDE = 10.4

local function hostPart(name: string, size: Vector3, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame = size, cf
	p.Transparency = 1
	p.Parent = parent
	return p
end

local function addLayer(part: Part, assetId: number, transparency: number, seconds: number, scale: number, tint: Color3, reduced: boolean)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.Brightness = Enum.NormalId.Back, 0, 1.15
	gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, PIXELS
	gui.ClipsDescendants, gui.MaxDistance = true, 240
	gui.Parent = part

	local img = Instance.new("ImageLabel")
	img.Name = "DimensionalSwirl"
	img.BackgroundTransparency = 1
	img.Image = `rbxassetid://{assetId}`
	img.ImageColor3 = tint
	img.ImageTransparency = transparency
	img.AnchorPoint, img.Position = Vector2.one / 2, UDim2.fromScale(0.5, 0.5)
	local side = math.max(part.Size.X, part.Size.Y) * scale * PIXELS
	img.Size = UDim2.fromOffset(side, side)
	img.Parent = gui

	if not reduced then
		TweenService:Create(
			img,
			TweenInfo.new(math.abs(seconds), Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
			{ Rotation = 360 * math.sign(seconds) }
		):Play()
	end
end

local function addDarkCore(part: Part, coreColor: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.Brightness = Enum.NormalId.Back, 0, 0.4
	gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, PIXELS
	gui.ClipsDescendants, gui.MaxDistance = true, 240
	gui.Parent = part

	local core = Instance.new("Frame")
	core.Name = "AbyssCore"
	core.BackgroundColor3 = coreColor
	core.BorderSizePixel = 0
	core.AnchorPoint, core.Position = Vector2.one / 2, UDim2.fromScale(0.5, 0.5)
	core.Size = UDim2.fromScale(0.62, 0.68)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = core
	local grad = Instance.new("UIGradient")
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.6, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	grad.Parent = core
	core.Parent = gui
end

local function addGateSign(at: CFrame, look: WorldLook, parent: Instance)
	local plate = hostPart("V2GateSign", Vector3.new(12.2, 2.2, 0.06), at * CFrame.new(0, look.plateY, look.plateZ), parent)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.Brightness = Enum.NormalId.Back, 0, 1.3
	gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 48
	gui.MaxDistance = 240
	gui.Parent = plate

	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	back.BackgroundTransparency = 0.2
	back.BorderSizePixel = 0
	back.Parent = gui

	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 0.66)
	title.BackgroundTransparency = 1
	title.Text = look.label
	Theme.styleLabel(title, 50, "ivory", true)
	title.TextScaled = true
	title.TextColor3 = look.rim
	title.Parent = back

	local sub = Instance.new("TextLabel")
	sub.Position = UDim2.fromScale(0, 0.64)
	sub.Size = UDim2.fromScale(1, 0.34)
	sub.BackgroundTransparency = 1
	sub.Text = look.sublabel
	Theme.styleLabel(sub, 24, "ivory", false)
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(204, 210, 226)
	sub.Parent = back
end

local function make(world: "Tower" | "Limitless", at: CFrame, parent: Instance, options: { mobileSafe: boolean?, reducedMotion: boolean? }?)
	local look = LOOKS[world]
	local isMobile = (options ~= nil and options.mobileSafe == true) or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
	local reduced = (options ~= nil and options.reducedMotion == true) or Theme.reducedMotionEnabled()
	local power = if isMobile then LOW else HIGH

	local function sheet(name: string, zOff: number): Part
		return hostPart(name, Vector3.new(WIDE, look.top - 0.2, 0.05), at * CFrame.new(0, look.top / 2, zOff), parent)
	end

	-- Abyssal void backdrop + 3 counter-rotating depth layers + dark void core center
	local back = sheet("V2PortalVoid_" .. world, -0.25)
	back.Transparency, back.Color, back.Material = 0.04, look.coreColor, Enum.Material.SmoothPlastic
	addLayer(sheet("V2PortalDeep_" .. world, 0.05), look.deep, 0.35, -28, 1.85, look.accent, reduced)
	addLayer(sheet("V2PortalMid_" .. world, 0.25), look.outer, 0.42, 18, 1.48, look.accent, reduced)
	addLayer(sheet("V2PortalRim_" .. world, 0.45), look.outer, 0.68, -11, 1.22, look.rim, reduced)
	addDarkCore(sheet("V2PortalCore_" .. world, 0.6), look.coreColor)
	addGateSign(at, look, parent)

	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = look.accent, power.lightRange, power.lightBright
	glow.Shadows = false
	glow.Parent = hostPart("V2PortalLight_" .. world, Vector3.one, at * CFrame.new(0, 6.5, 2.2), parent)

	if not reduced then
		TweenService:Create(glow, TweenInfo.new(3.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			Brightness = power.lightBright * 1.35,
		}):Play()

		local mouth = hostPart("V2PortalSparks_" .. world, Vector3.new(WIDE - 1.4, look.top - 2.6, 0.4), at * CFrame.new(0, look.top / 2, 1.4), parent)
		local pull = Instance.new("ParticleEmitter")
		pull.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pull.Color = ColorSequence.new(look.rim, look.accent)
		pull.LightEmission, pull.LightInfluence, pull.Rate = 0.72, 0.1, power.sparks
		pull.Speed, pull.Lifetime = NumberRange.new(1.5, 3.0), NumberRange.new(1.0, 1.6)
		pull.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.35, 0.28),
			NumberSequenceKeypoint.new(1, 0.05),
		})
		pull.Parent = mouth

		if power.mist > 0 then
			local ground = hostPart("V2PortalMist_" .. world, Vector3.new(WIDE - 1, 0.2, 2.4), at * CFrame.new(0, 0.4, 2.2), parent)
			local mist = Instance.new("ParticleEmitter")
			mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
			mist.Color = ColorSequence.new(look.accent, look.coreColor)
			mist.LightEmission, mist.LightInfluence, mist.Rate = 0.22, 0.25, power.mist
			mist.Speed, mist.Lifetime = NumberRange.new(0.4, 1.0), NumberRange.new(2.8, 4.4)
			mist.Size = NumberSequence.new(2.0, 4.2)
			mist.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.3, 0.8),
				NumberSequenceKeypoint.new(1, 1),
			})
			mist.Rotation, mist.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-10, 10)
			mist.Parent = ground
		end
	end
end

local function mount(parent: Instance, origin: Vector3, options: { mobileSafe: boolean?, reducedMotion: boolean? }?)
	local fx = parent:FindFirstChild("BastionV2PortalFx")
	if fx then
		fx:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "BastionV2PortalFx"
	make("Tower", CFrame.new(origin + Vector3.new(-28, 0, -28)), folder, options)
	make("Limitless", CFrame.new(origin + Vector3.new(28, 0, -28)), folder, options)
	folder.Parent = parent
	return folder
end

return table.freeze({
	make = make,
	mount = mount,
	looks = LOOKS,
})
