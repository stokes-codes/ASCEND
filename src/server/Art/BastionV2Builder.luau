--!strict
-- ART-17 V2.2: Roblox Dark-Gothic Cliffside Bastion V2 Builder.
-- Uses ONLY native Roblox PBR materials & zero new asset uploads.
-- Preserves the approved 116x92 compact layout & existing Bastion/Dummy/Teleport contracts.

local BastionV2Layout = require("./BastionV2Layout")

export type Options = {
	mobileSafe: boolean?,
	reducedMotion: boolean?,
}

local P = BastionV2Layout.palette
local B = BastionV2Layout.budgets

local function rgb(c: BastionV2Layout.Rgb): Color3
	return Color3.fromRGB(c.r, c.g, c.b)
end

local function part(
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	solid: boolean
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = solid
	p.CanQuery = solid
	p.CanTouch = solid
	p.CastShadow = solid
	p.Parent = parent
	return p
end

local function wedge(
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	solid: boolean
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Anchored = true
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material
	w.CanCollide = solid
	w.CanQuery = solid
	w.CanTouch = solid
	w.CastShadow = solid
	w.Parent = parent
	return w
end

local function addLight(
	parent: Instance,
	pos: Vector3,
	color: Color3,
	range: number,
	brightness: number,
	shadows: boolean
): PointLight
	local host = part("V2Light", Vector3.new(0.4, 0.4, 0.4), CFrame.new(pos), color, Enum.Material.SmoothPlastic, parent, false)
	host.Transparency = 1
	local light = Instance.new("PointLight")
	light.Name = "BastionV2PointLight"
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = shadows
	light.Parent = host
	return light
end

local function ensureFx(lighting: Lighting, className: string, name: string): Instance
	local existing = lighting:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = lighting
	return created
end

-- Ominous dark-gothic lighting: selective warm amber lantern pools against cool charcoal/slate shadows.
-- Keeps avatar faces & routes readable without turning the scene into bright daylight.
local function applyLighting(lighting: Lighting?, options: Options?)
	local service = lighting or game:GetService("Lighting")
	local mobileSafe = options ~= nil and options.mobileSafe == true
	local reduced = options ~= nil and options.reducedMotion == true

	local targetTech = if mobileSafe then Enum.Technology.ShadowMap else Enum.Technology.Future
	local ok = pcall(function()
		(service :: any).Technology = targetTech
	end)
	if not ok then
		pcall(function()
			(service :: any).Technology = Enum.Technology.ShadowMap
		end)
	end

	service.GlobalShadows = not mobileSafe
	service.ClockTime = 21.6
	service.GeographicLatitude = 24
	service.Brightness = 1.35
	service.Ambient = Color3.fromRGB(40, 44, 58)
	service.OutdoorAmbient = Color3.fromRGB(50, 56, 74)
	service.EnvironmentDiffuseScale = 0.38
	service.EnvironmentSpecularScale = 0.32
	service.FogStart = 220
	service.FogEnd = 740
	service.FogColor = Color3.fromRGB(30, 34, 50)

	-- Subtle foreground->cliff->tower atmospheric separation without obscuring routes
	local atmo = ensureFx(service, "Atmosphere", "AscendBastionAtmosphere") :: Atmosphere
	atmo.Density = if mobileSafe then 0.2 else 0.24
	atmo.Offset = 0.22
	atmo.Color = Color3.fromRGB(44, 50, 70)
	atmo.Decay = Color3.fromRGB(22, 22, 36)
	atmo.Glare = 0
	atmo.Haze = if mobileSafe then 1.1 else 1.6

	local bloom = ensureFx(service, "BloomEffect", "AscendBastionBloom") :: BloomEffect
	bloom.Enabled = not reduced
	bloom.Intensity = if mobileSafe then 0.06 else 0.16
	bloom.Size = 14
	bloom.Threshold = 1.38

	local grade = ensureFx(service, "ColorCorrectionEffect", "AscendBastionGrade") :: ColorCorrectionEffect
	grade.Contrast = 0.11
	grade.Saturation = -0.06
	grade.Brightness = 0.05
	grade.TintColor = Color3.fromRGB(240, 242, 250)
end

local function addMistEmitter(parent: Instance, cf: CFrame, size: Vector3, rate: number)
	if rate <= 0 then
		return
	end
	local host = part("AbyssMist", size, cf, rgb(P.mistTint), Enum.Material.SmoothPlastic, parent, false)
	host.Transparency = 1
	local em = Instance.new("ParticleEmitter")
	em.Name = "CliffMistEmitter"
	em.Texture = "rbxasset://textures/particles/smoke_main.dds"
	em.Color = ColorSequence.new(rgb(P.mistTint), rgb(P.charcoal))
	em.LightEmission = 0.05
	em.LightInfluence = 0.35
	em.Rate = rate
	em.Lifetime = NumberRange.new(6, 10)
	em.Speed = NumberRange.new(0.8, 2.2)
	em.SpreadAngle = Vector2.new(25, 10)
	em.EmissionDirection = Enum.NormalId.Top
	em.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 10),
		NumberSequenceKeypoint.new(0.5, 18),
		NumberSequenceKeypoint.new(1, 22),
	})
	em.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.78),
		NumberSequenceKeypoint.new(0.75, 0.82),
		NumberSequenceKeypoint.new(1, 1),
	})
	em.Rotation = NumberRange.new(0, 360)
	em.RotSpeed = NumberRange.new(-4, 4)
	em.Parent = host
end

local function addLantern(model: Model, at: Vector3, poleH: number)
	local iron, amber = rgb(P.forgedIron), rgb(P.amberLight)
	part("LanternBase", Vector3.new(1.1, 0.9, 1.1), CFrame.new(at + Vector3.new(0, 0.45, 0)), iron, Enum.Material.Metal, model, false)
	part("LanternPole", Vector3.new(0.38, poleH, 0.38), CFrame.new(at + Vector3.new(0, poleH / 2, 0)), iron, Enum.Material.Metal, model, false)
	part("LanternCap", Vector3.new(1.3, 0.3, 1.3), CFrame.new(at + Vector3.new(0, poleH + 0.9, 0)), iron, Enum.Material.Metal, model, false)
	part("LanternGlow", Vector3.new(0.74, 0.88, 0.74), CFrame.new(at + Vector3.new(0, poleH + 0.4, 0)), amber, Enum.Material.Neon, model, false)
end

local function addBanner(model: Model, top: Vector3, height: number, width: number, clothColor: Color3)
	local iron = rgb(P.forgedIron)
	part("BannerRod", Vector3.new(width + 0.9, 0.24, 0.24), CFrame.new(top), iron, Enum.Material.Metal, model, false)
	part("BannerCloth", Vector3.new(width, height, 0.14), CFrame.new(top - Vector3.new(0, height / 2, 0)), clothColor, Enum.Material.Fabric, model, false)
	for _, s in { -1, 1 } do
		part("BannerTail", Vector3.new(width * 0.34, 1.3, 0.14), CFrame.new(top + Vector3.new(s * width * 0.28, -height - 0.55, 0)), clothColor, Enum.Material.Fabric, model, false)
	end
end

local function addPointedArchRibs(
	model: Model,
	center: Vector3,
	span: number,
	springY: number,
	apexRise: number,
	ribThick: number,
	depth: number,
	color: Color3,
	material: Enum.Material,
	fractured: boolean
)
	local half = span / 2
	local segs = 5
	for _, side in { -1, 1 } do
		for i = 0, segs - 1 do
			-- Fracture LIMITLESS arch near its upper apex for unmistakably jagged silhouette
			if fractured and side == 1 and i == segs - 1 then
				continue
			end
			local t0, t1 = i / segs, (i + 1) / segs
			local x0 = side * half * (1 - t0) ^ 1.15
			local y0 = springY + apexRise * math.sin(t0 * math.pi / 2) ^ 0.8
			local x1 = side * half * (1 - t1) ^ 1.15
			local y1 = springY + apexRise * math.sin(t1 * math.pi / 2) ^ 0.8
			local mid = center + Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, 0)
			local len = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2) + 0.35
			local ang = math.atan2(y1 - y0, x1 - x0)
			part("ArchRib", Vector3.new(len, ribThick, depth), CFrame.new(mid) * CFrame.Angles(0, 0, ang), color, material, model, false)
		end
	end
end

local function addTerraceAndCliffs(model: Model, origin: Vector3, mistRate: number)
	local charcoal, slate, ashlar = rgb(P.charcoal), rgb(P.slateShadow), rgb(P.ashlarWarm)
	local moss, iron = rgb(P.moss), rgb(P.forgedIron)
	local wide, deep = BastionV2Layout.width, BastionV2Layout.depth
	local center = origin + Vector3.new(0, 0, 4)

	-- Solid playable floor (top at Y = 0)
	part("Floor", Vector3.new(wide, 4, deep), center - Vector3.new(0, 2, 0), charcoal, Enum.Material.Basalt, model, true)
	-- Varied warm-ashlar central avenue & cross courtyard paving (breaks cold uniform box)
	part("PaveAvenue", Vector3.new(22, 0.2, 70), origin + Vector3.new(0, 0.08, 2), ashlar, Enum.Material.Cobblestone, model, false)
	part("PaveCross", Vector3.new(78, 0.18, 14), origin + Vector3.new(0, 0.07, 15), ashlar, Enum.Material.Cobblestone, model, false)
	for _, pz in { 24, 18, 12, -4, -10, -16 } do
		part("AvenueInlay", Vector3.new(14.5, 0.22, 2.5), origin + Vector3.new(0, 0.09, pz), slate, Enum.Material.Slate, model, false)
	end
	for _, side in { -1, 1 } do
		part("AvenueCurb", Vector3.new(1.3, 0.28, 70), origin + Vector3.new(side * 11.6, 0.12, 2), slate, Enum.Material.Basalt, model, false)
		part("WingRunner", Vector3.new(12, 0.16, 26), CFrame.new(origin + Vector3.new(side * 18, 0.06, -10)) * CFrame.Angles(0, math.rad(side * 38), 0), ashlar, Enum.Material.Cobblestone, model, false)
	end

	-- Spawn compass dais at (0, 32)
	local spawnAt = origin + Vector3.new(BastionV2Layout.spawn[1], 0, BastionV2Layout.spawn[2])
	local outer = part("SpawnDais", Vector3.new(0.24, 13.6, 13.6), CFrame.new(spawnAt + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.pi / 2), slate, Enum.Material.Basalt, model, false)
	outer.Shape = Enum.PartType.Cylinder
	local inner = part("SpawnRing", Vector3.new(0.28, 9.6, 9.6), CFrame.new(spawnAt + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.pi / 2), ashlar, Enum.Material.Cobblestone, model, false)
	inner.Shape = Enum.PartType.Cylinder
	part("SpawnCore", Vector3.new(2.2, 0.3, 2.2), CFrame.new(spawnAt + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, math.rad(45), 0), rgb(P.amberLight), Enum.Material.Neon, model, false)

	-- Continuous 4.5-stud crenellated parapet walls + invisible 48-stud Guard perimeter
	local ph, gh = B.parapetHeight, B.guardHeight
	local function addWall(size: Vector3, at: Vector3)
		part("Wall", Vector3.new(size.X, ph, size.Z), CFrame.new(at + Vector3.new(0, ph / 2, 0)), slate, Enum.Material.Basalt, model, true)
		local guard = part("Guard", Vector3.new(size.X, gh, size.Z), CFrame.new(at + Vector3.new(0, gh / 2, 0)), charcoal, Enum.Material.Basalt, model, true)
		guard.Transparency, guard.CastShadow = 1, false
	end
	addWall(Vector3.new(38, 0, 2.4), origin + Vector3.new(-39, 0, -41))
	addWall(Vector3.new(38, 0, 2.4), origin + Vector3.new(39, 0, -41))
	-- Low scenic parapet framing the Forsaken Tower view
	part("NorthScenicWall", Vector3.new(40, 3.2, 2.2), CFrame.new(origin + Vector3.new(0, 1.6, -41)), slate, Enum.Material.Basalt, model, true)
	local northGuard = part("Guard", Vector3.new(40, gh, 2.2), CFrame.new(origin + Vector3.new(0, gh / 2, -41)), charcoal, Enum.Material.Basalt, model, true)
	northGuard.Transparency, northGuard.CastShadow = 1, false
	addWall(Vector3.new(wide + 4, 0, 2.4), origin + Vector3.new(0, 0, 49))
	addWall(Vector3.new(2.4, 0, deep), origin + Vector3.new(-57, 0, 4))
	addWall(Vector3.new(2.4, 0, deep), origin + Vector3.new(57, 0, 4))

	-- Purposeful parapet masonry crenellations & matte edge banners (zero walkway intrusion)
	for mx = -46, 46, 12 do
		part("ParapetMerlon", Vector3.new(3.4, 1.5, 2.7), CFrame.new(origin + Vector3.new(mx, ph + 0.75, 49)), ashlar, Enum.Material.Slate, model, false)
		if math.abs(mx) > 20 then
			part("ParapetMerlon", Vector3.new(3.4, 1.5, 2.7), CFrame.new(origin + Vector3.new(mx, ph + 0.75, -41)), ashlar, Enum.Material.Slate, model, false)
		end
	end
	for _, mz in { -28, -14, 0, 14, 28, 40 } do
		for _, side in { -1, 1 } do
			part("ParapetMerlon", Vector3.new(2.7, 1.5, 3.4), CFrame.new(origin + Vector3.new(side * 57, ph + 0.75, mz)), ashlar, Enum.Material.Slate, model, false)
		end
	end
	for _, side in { -1, 1 } do
		local cloth = rgb(if side == -1 then P.campaignCloth else P.limitlessCloth)
		addBanner(model, origin + Vector3.new(side * 55.2, 4.4, -14), 3.4, 1.8, cloth)
		addBanner(model, origin + Vector3.new(side * 55.2, 4.4, 28), 3.4, 1.8, cloth)
	end

	-- Corner watch-bastions with varied rooflines
	for _, corner in {
		{ x = -56.5, z = -40.5, h = 18, spire = 10.5, cloth = rgb(P.campaignCloth) },
		{ x = 56.5, z = -40.5, h = 18, spire = 10.5, cloth = rgb(P.limitlessCloth) },
		{ x = -56.5, z = 48.5, h = 12, spire = 4.5, cloth = nil },
		{ x = 56.5, z = 48.5, h = 12, spire = 4.5, cloth = nil },
	} do
		local cPos = origin + Vector3.new(corner.x, 0, corner.z)
		part("CornerBastion", Vector3.new(11, corner.h, 11), CFrame.new(cPos + Vector3.new(0, corner.h / 2, 0)), slate, Enum.Material.Basalt, model, false)
		part("CornerCap", Vector3.new(12.2, 1.6, 12.2), CFrame.new(cPos + Vector3.new(0, corner.h + 0.5, 0)), ashlar, Enum.Material.Slate, model, false)
		part("CornerSpire", Vector3.new(7.4, corner.spire, 7.4), CFrame.new(cPos + Vector3.new(0, corner.h + 1.2 + corner.spire / 2, 0)) * CFrame.Angles(0, math.rad(45), 0), iron, Enum.Material.Metal, model, false)
		if corner.cloth then
			addBanner(model, cPos + Vector3.new(if corner.x < 0 then 5.2 else -5.2, 14, 5.8), 7, 2.2, corner.cloth)
		end
	end

	-- Sculpted dark cliff under-crags & moss weathering (non-colliding foundation skirt)
	for _, crag in {
		{ -38, -16, -24, 34, 28, 30 }, { 38, -16, -24, 36, 28, 30 },
		{ -40, -18, 32, 34, 24, 30 }, { 40, -18, 32, 34, 24, 30 },
		{ 0, -24, 4, 72, 36, 62 },
	} do
		part("CliffCrag", Vector3.new(crag[4], crag[5], crag[6]), CFrame.new(origin + Vector3.new(crag[1], crag[2], crag[3])) * CFrame.Angles(math.rad(6), math.rad(crag[1] * 0.4), math.rad(-4)), charcoal, Enum.Material.Rock, model, false)
	end
	for _, mp in { { -50, -34 }, { 50, -34 }, { -52, 42 }, { 52, 42 }, { -46, 0 }, { 46, 0 } } do
		part("MossPatch", Vector3.new(4.2, 0.4, 3.2), CFrame.new(origin + Vector3.new(mp[1], 0.16, mp[2])) * CFrame.Angles(0, math.rad(mp[1] * 3), 0), moss, Enum.Material.Grass, model, false)
	end

	-- Layered translucent abyss mist around cliff perimeter (replaces flat polygon clouds!)
	addMistEmitter(model, CFrame.new(origin + Vector3.new(0, -12, -52)), Vector3.new(130, 2, 16), mistRate)
	addMistEmitter(model, CFrame.new(origin + Vector3.new(-68, -10, 4)), Vector3.new(16, 2, 96), math.floor(mistRate * 0.65))
	addMistEmitter(model, CFrame.new(origin + Vector3.new(68, -10, 4)), Vector3.new(16, 2, 96), math.floor(mistRate * 0.65))
end

-- Intact carved gothic arch for Campaign vs. fractured spiked iron/stone silhouette for LIMITLESS.
local function addGatehouse(model: Model, origin: Vector3, gate: BastionV2Layout.GateDef)
	local gx, gz = gate.at[1], gate.at[2]
	local at = origin + Vector3.new(gx, 0, gz)
	local isLimitless = gate.world == "Limitless"
	local slate, ashlar, iron, charcoal = rgb(P.slateShadow), rgb(P.ashlarWarm), rgb(P.forgedIron), rgb(P.charcoal)
	local cloth = rgb(if isLimitless then P.limitlessCloth else P.campaignCloth)

	part(gate.world .. "Threshold", Vector3.new(23, 0.35, 13), CFrame.new(at + Vector3.new(0, 0.175, 1.8)), ashlar, Enum.Material.Cobblestone, model, false)

	local h = if isLimitless then 24 else 21.5
	for _, side in { -1, 1 } do
		local tx = at + Vector3.new(side * 8.6, 0, 0)
		local col = if isLimitless and side == 1 then charcoal else slate
		part(gate.world .. "Tower", Vector3.new(7.4, h, 7.4), CFrame.new(tx + Vector3.new(0, h / 2, 0)), col, Enum.Material.Basalt, model, true)
		part(gate.world .. "TowerBand", Vector3.new(8.2, 1.2, 8.2), CFrame.new(tx + Vector3.new(0, h * 0.56, 0)), ashlar, Enum.Material.Slate, model, false)
		part(gate.world .. "TowerCrown", Vector3.new(8.6, 1.8, 8.6), CFrame.new(tx + Vector3.new(0, h + 0.5, 0)), ashlar, Enum.Material.Slate, model, false)
		if isLimitless then
			-- Fractured jagged storm-iron obelisk horns & asymmetric tilt
			part("LimitlessSpire", Vector3.new(4.2, 13, 4.2), CFrame.new(tx + Vector3.new(0, h + 7, 0)) * CFrame.Angles(0, math.rad(45), math.rad(side * 6)), iron, Enum.Material.Metal, model, false)
			part("LimitlessHorn", Vector3.new(1.1, 8.2, 2.4), CFrame.new(tx + Vector3.new(-side * 2.5, h + 2.8, 1.2)) * CFrame.Angles(0, 0, math.rad(side * 24)), iron, Enum.Material.Metal, model, false)
		else
			-- Intact symmetrical gothic pinnacle
			part("CampaignSpire", Vector3.new(5.2, 10, 5.2), CFrame.new(tx + Vector3.new(0, h + 5.8, 0)) * CFrame.Angles(0, math.rad(45), 0), iron, Enum.Material.Metal, model, false)
		end
		addBanner(model, tx + Vector3.new(0, 15.2, 4.1), 9.4, 2.5, cloth)
	end

	-- Triple carved arch ribs (fractured gap on LIMITLESS!)
	addPointedArchRibs(model, at, 10.6, if isLimitless then 9 else 8.6, if isLimitless then 9.8 else 8.8, 1.35, 4.8, ashlar, Enum.Material.Slate, isLimitless)
	addPointedArchRibs(model, at, 12.8, if isLimitless then 9 else 8.6, if isLimitless then 11 else 10, 1.5, 5.6, slate, Enum.Material.Basalt, isLimitless)

	if isLimitless then
		-- Hovering fractured keystone shard above broken arch gap!
		part("LimitlessFracturedShard", Vector3.new(2.8, 3.6, 2.6), CFrame.new(at + Vector3.new(1.6, 21.8, 0.2)) * CFrame.Angles(math.rad(14), math.rad(28), math.rad(-18)), iron, Enum.Material.Metal, model, false)
		part("LimitlessCrackGlow", Vector3.new(0.4, 4.8, 0.4), CFrame.new(at + Vector3.new(1.6, 19.8, 0.3)) * CFrame.Angles(0, 0, math.rad(-16)), rgb(P.limitlessCrimson), Enum.Material.Neon, model, false)
	else
		part("CampaignKeystone", Vector3.new(2.2, 2.8, 5.4), CFrame.new(at + Vector3.new(0, 18.2, 0)), ashlar, Enum.Material.Slate, model, false)
		part("CampaignSignPlaque", Vector3.new(12.6, 2.4, 0.8), CFrame.new(at + Vector3.new(0, 20.6, 2.8)), iron, Enum.Material.Metal, model, false)
	end
	if isLimitless then
		part("LimitlessSignPlaque", Vector3.new(12.6, 2.4, 0.8), CFrame.new(at + Vector3.new(0, 21.6, 2.8)), iron, Enum.Material.Metal, model, false)
	end

	-- Framing stone bollards with selective warm amber caps
	for _, side in { -1, 1 } do
		part("GateBollard", Vector3.new(1.6, 3.2, 1.6), CFrame.new(at + Vector3.new(side * 6.4, 1.6, 5.6)), ashlar, Enum.Material.Basalt, model, false)
		part("GateBollardLight", Vector3.new(0.7, 0.8, 0.7), CFrame.new(at + Vector3.new(side * 6.4, 3.6, 5.6)), rgb(P.amberLight), Enum.Material.Neon, model, false)
	end
end

-- Strengthened Keeper's Ascent Waystone (r=3.4 plinth — clear Spawn->Gate sightlines).
local function addWaystone(model: Model, origin: Vector3)
	local at = origin + Vector3.new(BastionV2Layout.waystone[1], 0, BastionV2Layout.waystone[2])
	local slate, ashlar, iron, amber = rgb(P.slateShadow), rgb(P.ashlarWarm), rgb(P.forgedIron), rgb(P.amberLight)
	for _, ring in { { r = 3.4, h = 0.7, y = 0.35, c = slate }, { r = 2.7, h = 0.6, y = 1.0, c = ashlar }, { r = 1.9, h = 0.5, y = 1.55, c = iron } } do
		local cyl = part("WaystonePlinth", Vector3.new(ring.h, ring.r * 2, ring.r * 2), CFrame.new(at + Vector3.new(0, ring.y, 0)) * CFrame.Angles(0, 0, math.pi / 2), ring.c, Enum.Material.Basalt, model, true)
		cyl.Shape = Enum.PartType.Cylinder
	end
	addPointedArchRibs(model, at, 4.6, 1.6, 11.8, 0.8, 0.9, slate, Enum.Material.Basalt, false)
	local rotated = CFrame.new(at) * CFrame.Angles(0, math.pi / 2, 0)
	for _, side in { -1, 1 } do
		for i = 0, 4 do
			local t0, t1 = i / 5, (i + 1) / 5
			local x0, y0 = side * 2.3 * (1 - t0) ^ 1.15, 1.6 + 11.8 * math.sin(t0 * math.pi / 2) ^ 0.8
			local x1, y1 = side * 2.3 * (1 - t1) ^ 1.15, 1.6 + 11.8 * math.sin(t1 * math.pi / 2) ^ 0.8
			local len = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2) + 0.3
			local ang = math.atan2(y1 - y0, x1 - x0)
			part("WaystoneRib", Vector3.new(len, 0.8, 0.9), rotated * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, 0) * CFrame.Angles(0, 0, ang), slate, Enum.Material.Basalt, model, false)
		end
	end
	part("WaystoneFinial", Vector3.new(1.5, 4.8, 1.5), CFrame.new(at + Vector3.new(0, 16.4, 0)) * CFrame.Angles(0, math.rad(45), 0), iron, Enum.Material.Metal, model, false)
	part("WaystoneCollar", Vector3.new(3.2, 0.9, 3.2), CFrame.new(at + Vector3.new(0, 13.8, 0)) * CFrame.Angles(0, math.rad(45), 0), ashlar, Enum.Material.Slate, model, false)
	part("WaystoneCrownCross", Vector3.new(3.4, 0.36, 0.36), CFrame.new(at + Vector3.new(0, 17.6, 0)), iron, Enum.Material.Metal, model, false)
	part("KeeperLanternChain", Vector3.new(0.24, 3.0, 0.24), CFrame.new(at + Vector3.new(0, 12.1, 0)), iron, Enum.Material.Metal, model, false)
	part("KeeperLanternCap", Vector3.new(1.7, 0.35, 1.7), CFrame.new(at + Vector3.new(0, 10.5, 0)), iron, Enum.Material.Metal, model, false)
	part("KeeperLanternCore", Vector3.new(1.05, 1.55, 1.05), CFrame.new(at + Vector3.new(0, 9.5, 0)), amber, Enum.Material.Neon, model, false)
	part("KeeperLanternBase", Vector3.new(1.55, 0.3, 1.55), CFrame.new(at + Vector3.new(0, 8.6, 0)), iron, Enum.Material.Metal, model, false)
	for _, corner in { { -0.68, -0.68 }, { 0.68, -0.68 }, { -0.68, 0.68 }, { 0.68, 0.68 } } do
		part("KeeperLanternBar", Vector3.new(0.14, 1.85, 0.14), CFrame.new(at + Vector3.new(corner[1], 9.55, corner[2])), iron, Enum.Material.Metal, model, false)
	end
	part("WaystoneHalo", Vector3.new(4.1, 0.22, 4.1), CFrame.new(at + Vector3.new(0, 9.5, 0)) * CFrame.Angles(math.rad(22), math.rad(16), 0), iron, Enum.Material.Metal, model, false)
	-- 4 stepped buttress pilasters + low ward stones strictly inside compact r=3.4 plinth
	for i = 0, 3 do
		local ang = math.rad(i * 90 + 45)
		local px, pz = math.cos(ang), math.sin(ang)
		part("WaystoneButtress", Vector3.new(0.85, 3.8, 1.35), CFrame.new(at + Vector3.new(px * 2.25, 2.5, pz * 2.25)) * CFrame.Angles(0, -ang + math.pi / 2, 0), ashlar, Enum.Material.Basalt, model, false)
		part("WaystoneWard", Vector3.new(0.75, 1.5, 0.75), CFrame.new(at + Vector3.new(px * 2.95, 0.75, pz * 2.95)) * CFrame.Angles(0, ang, 0), rgb(P.moss), Enum.Material.Rock, model, false)
	end
end

-- Medieval Forge & Merchant Pavilion with A-frame gabled slate roof, weapon racks & armor displays.
local function addForge(model: Model, origin: Vector3, mistRate: number)
	local at = origin + Vector3.new(BastionV2Layout.shop[1], 0, BastionV2Layout.shop[2])
	local slate, ashlar, oak, iron, amber = rgb(P.slateShadow), rgb(P.ashlarWarm), rgb(P.oakTimber), rgb(P.forgedIron), rgb(P.amberLight)

	part("ForgePlinth", Vector3.new(17.5, 0.35, 14.5), CFrame.new(at + Vector3.new(0, 0.175, 0)), ashlar, Enum.Material.Cobblestone, model, false)
	part("ForgeBackWall", Vector3.new(1.6, 9.6, 13.4), CFrame.new(at + Vector3.new(-7.6, 4.8, 0)), slate, Enum.Material.Basalt, model, true)
	for _, post in { { -7.4, -6.2 }, { -7.4, 6.2 }, { 0, -6.2 }, { 0, 6.2 }, { 7.4, -6.2 }, { 7.4, 6.2 } } do
		part("ForgePost", Vector3.new(1, 9.6, 1), CFrame.new(at + Vector3.new(post[1], 4.8, post[2])), oak, Enum.Material.WoodPlanks, model, true)
	end
	-- Classic A-frame pitched gabled slate roof (WedgeParts sloping cleanly UP to center ridge)
	wedge("ForgeRoofN", Vector3.new(19.6, 4.8, 8.2), CFrame.new(at + Vector3.new(0, 12, -4.1)), slate, Enum.Material.Slate, model, false)
	wedge("ForgeRoofS", Vector3.new(19.6, 4.8, 8.2), CFrame.new(at + Vector3.new(0, 12, 4.1)) * CFrame.Angles(0, math.pi, 0), slate, Enum.Material.Slate, model, false)
	part("ForgeRidge", Vector3.new(20.2, 0.9, 0.9), CFrame.new(at + Vector3.new(0, 14.5, 0)), oak, Enum.Material.WoodPlanks, model, false)

	-- Chimney, glowing hearth & anvil
	part("ForgeChimney", Vector3.new(3.8, 20, 4), CFrame.new(at + Vector3.new(-7.4, 10, -3)), slate, Enum.Material.Basalt, model, true)
	local hearth = part("ForgeHearthFire", Vector3.new(2.2, 2.0, 2.4), CFrame.new(at + Vector3.new(-4.8, 1.6, -3)), amber, Enum.Material.Neon, model, false)
	part("ForgeStump", Vector3.new(2.1, 1.65, 2.1), CFrame.new(at + Vector3.new(-1.2, 0.825, -3)), oak, Enum.Material.WoodPlanks, model, true)
	part("ForgeAnvil", Vector3.new(1.5, 0.9, 2.6), CFrame.new(at + Vector3.new(-1.2, 2.1, -3)), iron, Enum.Material.Metal, model, true)

	if mistRate > 0 then
		local embers = Instance.new("ParticleEmitter")
		embers.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		embers.Color = ColorSequence.new(amber, Color3.fromRGB(220, 88, 38))
		embers.LightEmission, embers.Rate = 0.9, 5
		embers.Speed, embers.Lifetime = NumberRange.new(2, 4), NumberRange.new(0.8, 1.4)
		embers.Size = NumberSequence.new(0.18, 0.04)
		embers.Parent = hearth
	end

	-- Weapon racks with sculpted broadswords + armored cuirass displays + counter + crates
	for _, r in { { x = 3.2, z = -4.6, ang = 0 }, { x = -2.6, z = 4.8, ang = math.pi / 2 } } do
		local rcf = CFrame.new(at + Vector3.new(r.x, 0, r.z)) * CFrame.Angles(0, r.ang, 0)
		part("WeaponRackBase", Vector3.new(4.4, 0.45, 1.1), rcf * CFrame.new(0, 0.5, 0), oak, Enum.Material.WoodPlanks, model, false)
		for _, off in { -1.25, 0, 1.25 } do
			part("RackSwordBlade", Vector3.new(0.28, 3.2, 0.12), rcf * CFrame.new(off, 3.0, 0) * CFrame.Angles(math.rad(10), 0, 0), ashlar, Enum.Material.Metal, model, false)
			part("RackSwordGuard", Vector3.new(0.95, 0.2, 0.22), rcf * CFrame.new(off, 1.5, 0), iron, Enum.Material.Metal, model, false)
		end
	end
	for _, a in { { -4.8, 2.4 }, { 4.6, 4.2 } } do
		local ap = at + Vector3.new(a[1], 0, a[2])
		part("ArmorStand", Vector3.new(0.45, 4.8, 0.45), CFrame.new(ap + Vector3.new(0, 2.4, 0)), oak, Enum.Material.WoodPlanks, model, false)
		part("ArmorCuirass", Vector3.new(1.7, 2.2, 1.2), CFrame.new(ap + Vector3.new(0, 3.8, 0)), ashlar, Enum.Material.Metal, model, false)
		part("ArmorPauldrons", Vector3.new(2.6, 0.65, 1.1), CFrame.new(ap + Vector3.new(0, 4.75, 0)), iron, Enum.Material.Metal, model, false)
		part("ArmorHelm", Vector3.new(1.05, 1.25, 1.05), CFrame.new(ap + Vector3.new(0, 5.75, 0)), ashlar, Enum.Material.Metal, model, false)
	end
	part("ForgeCounter", Vector3.new(2.2, 3.2, 6.2), CFrame.new(at + Vector3.new(3.6, 1.6, 0.2)), oak, Enum.Material.WoodPlanks, model, true)
	-- Edge supply barrels, crates & hanging wrought-iron forge sign (clear of central walkway)
	for _, b in { { 6.6, -4.8 }, { 6.6, -3.1 } } do
		local barrel = part("ForgeBarrel", Vector3.new(2.2, 1.6, 1.6), CFrame.new(at + Vector3.new(b[1], 1.1, b[2])) * CFrame.Angles(0, 0, math.pi / 2), oak, Enum.Material.WoodPlanks, model, true)
		barrel.Shape = Enum.PartType.Cylinder
	end
	part("ForgeCrate", Vector3.new(2.0, 1.8, 2.0), CFrame.new(at + Vector3.new(6.6, 0.9, 4.4)) * CFrame.Angles(0, math.rad(18), 0), oak, Enum.Material.WoodPlanks, model, true)
	part("ForgeCrateTop", Vector3.new(1.3, 1.2, 1.3), CFrame.new(at + Vector3.new(6.5, 2.4, 4.3)) * CFrame.Angles(0, math.rad(-12), 0), oak, Enum.Material.WoodPlanks, model, false)
	part("ForgeSignBracket", Vector3.new(2.8, 0.3, 0.3), CFrame.new(at + Vector3.new(8.8, 8.6, 0)), iron, Enum.Material.Metal, model, false)
	part("ForgeSignPlate", Vector3.new(0.45, 2.1, 4.6), CFrame.new(at + Vector3.new(9.2, 7.2, 0)), oak, Enum.Material.WoodPlanks, model, false)
	part("ForgeSignTrim", Vector3.new(0.52, 0.35, 3.6), CFrame.new(at + Vector3.new(9.2, 7.2, 0)), amber, Enum.Material.Neon, model, false)
	addLantern(model, at + Vector3.new(8.6, 0, -6.8), 5.8)
	addLantern(model, at + Vector3.new(8.6, 0, 6.8), 5.8)
end

local function addPracticeYard(model: Model, origin: Vector3)
	local at = origin + Vector3.new(BastionV2Layout.yard[1], 0, BastionV2Layout.yard[2])
	local slate, ashlar, oak, iron, amber = rgb(P.slateShadow), rgb(P.ashlarWarm), rgb(P.oakTimber), rgb(P.forgedIron), rgb(P.amberLight)
	local rim = part("YardCurb", Vector3.new(0.38, BastionV2Layout.yardRadius * 2, BastionV2Layout.yardRadius * 2), CFrame.new(at + Vector3.new(0, 0.14, 0)) * CFrame.Angles(0, 0, math.pi / 2), slate, Enum.Material.Basalt, model, false)
	rim.Shape = Enum.PartType.Cylinder
	local floor = part("YardFloor", Vector3.new(0.26, (BastionV2Layout.yardRadius - 1) * 2, (BastionV2Layout.yardRadius - 1) * 2), CFrame.new(at + Vector3.new(0, 0.18, 0)) * CFrame.Angles(0, 0, math.pi / 2), ashlar, Enum.Material.Cobblestone, model, false)
	floor.Shape = Enum.PartType.Cylinder

	for _, b in { { -7.2, -7.2 }, { 7.2, -7.2 }, { -7.2, 7.2 }, { 7.2, 7.2 } } do
		part("YardBrazier", Vector3.new(2.1, 2.6, 2.1), CFrame.new(at + Vector3.new(b[1], 1.3, b[2])), iron, Enum.Material.Metal, model, true)
		part("YardFlame", Vector3.new(1.1, 1.1, 1.1), CFrame.new(at + Vector3.new(b[1], 3.0, b[2])) * CFrame.Angles(0, math.rad(45), 0), amber, Enum.Material.Neon, model, false)
	end
	-- Far East edge sparring weapon rack (clear of combat ring center)
	local rackPos = at + Vector3.new(7.8, 0, 0)
	part("YardBladeRack", Vector3.new(1.1, 2.6, 4.2), CFrame.new(rackPos + Vector3.new(0, 1.3, 0)), oak, Enum.Material.WoodPlanks, model, true)
	for _, oz in { -1.2, 0, 1.2 } do
		part("YardSparBlade", Vector3.new(0.24, 3.0, 0.14), CFrame.new(rackPos + Vector3.new(0, 2.8, oz)) * CFrame.Angles(0, 0, math.rad(-10)), ashlar, Enum.Material.Metal, model, false)
	end

	for index, d in BastionV2Layout.dummies do
		local dummy = Instance.new("Model")
		dummy.Name = "Dummy"
		dummy:SetAttribute("Dummy", index)
		local dp = origin + Vector3.new(d[1], 0, d[2])
		local core = part("Body", Vector3.new(2.2, 5.5, 1.4), CFrame.new(dp + Vector3.new(0, 2.75, 0)), oak, Enum.Material.WoodPlanks, dummy, true)
		dummy.PrimaryPart = core
		part("DummyCuirass", Vector3.new(2.4, 2.6, 1.7), CFrame.new(dp + Vector3.new(0, 4.3, 0)), ashlar, Enum.Material.Metal, dummy, false)
		part("DummyPauldrons", Vector3.new(3.6, 0.9, 1.6), CFrame.new(dp + Vector3.new(0, 5.4, 0)), iron, Enum.Material.Metal, dummy, false)
		part("DummyHelm", Vector3.new(1.4, 1.5, 1.4), CFrame.new(dp + Vector3.new(0, 6.7, 0)), ashlar, Enum.Material.Metal, dummy, false)
		part("DummyVisor", Vector3.new(1.45, 0.3, 0.45), CFrame.new(dp + Vector3.new(0, 6.8, 0.6)), amber, Enum.Material.Neon, dummy, false)
		dummy.Parent = model
	end
end

-- Monumental distant Forsaken Tower fading organically into Roblox Atmosphere mist (strictly non-collidable).
local function addForsakenTower(model: Model, origin: Vector3)
	local at = origin + Vector3.new(BastionV2Layout.tower[1], 0, BastionV2Layout.tower[2])
	local charcoal, slate, iron, amber = rgb(P.charcoal), rgb(P.slateShadow), rgb(P.forgedIron), rgb(P.amberLight)
	for _, tier in {
		{ w = 78, h = 88, y = -18, c = charcoal },
		{ w = 62, h = 110, y = 70, c = slate },
		{ w = 52, h = 120, y = 175, c = charcoal },
		{ w = 44, h = 95, y = 270, c = iron },
	} do
		part("ForsakenTower", Vector3.new(tier.w, tier.h, tier.w), CFrame.new(at + Vector3.new(0, tier.y, 0)) * CFrame.Angles(0, math.rad(22.5), 0), tier.c, Enum.Material.Basalt, model, false)
	end
	for i = 0, 7 do
		local ang = math.rad(i * 45 + 22.5)
		local bp = at + Vector3.new(math.cos(ang) * 34, 72, math.sin(ang) * 34)
		part("TowerButtress", Vector3.new(8, 170, 14), CFrame.new(bp) * CFrame.Angles(0, -ang, 0), charcoal, Enum.Material.Rock, model, false)
	end
	for _, wy in { 28, 56, 88, 122, 156 } do
		for _, ox in { -8, 8 } do
			part("TowerSlit", Vector3.new(1.8, 8.2, 1.5), CFrame.new(at + Vector3.new(ox, wy, 32)), amber, Enum.Material.Neon, model, false)
		end
	end
end

local function build(origin: Vector3, parent: Instance, options: Options?): SpawnLocation
	local model = Instance.new("Model")
	model.Name = "BastionV2"
	local mobileSafe = options ~= nil and options.mobileSafe == true
	local reduced = options ~= nil and options.reducedMotion == true
	local mistRate = if reduced then 0 elseif mobileSafe then 4 else 10

	addTerraceAndCliffs(model, origin, mistRate)
	for _, gate in BastionV2Layout.gates do
		addGatehouse(model, origin, gate)
	end
	addWaystone(model, origin)
	addForge(model, origin, mistRate)
	addPracticeYard(model, origin)
	addForsakenTower(model, origin)

	-- 8 runic party bays matching exact mode names
	for _, bay in BastionV2Layout.bays do
		local bp = origin + Vector3.new(bay.at[1], 0, bay.at[2])
		local isL = bay.world == "Limitless"
		local accent = rgb(if isL then P.limitlessCrimson else P.campaignPurple)
		local rim = part("Bay_" .. bay.mode, Vector3.new(0.24, BastionV2Layout.bayReach * 2, BastionV2Layout.bayReach * 2), CFrame.new(bp + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.pi / 2), accent, Enum.Material.Slate, model, false)
		rim.Shape = Enum.PartType.Cylinder
		local inner = part("BayPad", Vector3.new(0.3, (BastionV2Layout.bayReach - 0.5) * 2, (BastionV2Layout.bayReach - 0.5) * 2), CFrame.new(bp + Vector3.new(0, 0.14, 0)) * CFrame.Angles(0, 0, math.pi / 2), rgb(P.charcoal), Enum.Material.Basalt, model, false)
		inner.Shape = Enum.PartType.Cylinder
		for i = 1, bay.size do
			local off = (i - (bay.size + 1) / 2) * 0.78
			part("BayPip", Vector3.new(0.36, 1.2, 0.36), CFrame.new(bp + Vector3.new(off, 2.1, -BastionV2Layout.bayReach)), accent, Enum.Material.Neon, model, false)
		end
	end

	-- Avenue lanterns, off-avenue info boards & off-route overlooks
	for _, board in BastionV2Layout.infoBoards do
		local bp = origin + Vector3.new(board[1], 0, board[2])
		local cloth = rgb(if board[1] < 0 then P.campaignCloth else P.limitlessCloth)
		part("InfoBoardPost", Vector3.new(0.55, 4.8, 0.55), CFrame.new(bp + Vector3.new(-2.1, 2.4, 0)), rgb(P.oakTimber), Enum.Material.WoodPlanks, model, true)
		part("InfoBoardPost", Vector3.new(0.55, 4.8, 0.55), CFrame.new(bp + Vector3.new(2.1, 2.4, 0)), rgb(P.oakTimber), Enum.Material.WoodPlanks, model, true)
		part("InfoBoardRoof", Vector3.new(5.4, 0.75, 1.6), CFrame.new(bp + Vector3.new(0, 5.15, 0)), rgb(P.slateShadow), Enum.Material.Slate, model, false)
		part("InfoBoardPanel", Vector3.new(4.5, 3.0, 0.45), CFrame.new(bp + Vector3.new(0, 3.5, 0)), rgb(P.forgedIron), Enum.Material.Metal, model, false)
		part("InfoBoardBanner", Vector3.new(4.1, 0.42, 0.52), CFrame.new(bp + Vector3.new(0, 4.65, 0)), cloth, Enum.Material.Fabric, model, false)
	end
	for _, lp in { { -12.2, 26 }, { 12.2, 26 }, { -12.2, 7 }, { 12.2, 7 } } do
		addLantern(model, origin + Vector3.new(lp[1], 0, lp[2]), 6.2)
	end
	for _, ov in BastionV2Layout.socialOverlooks do
		local op = origin + Vector3.new(ov[1], 0, ov[2])
		part("OverlookPad", Vector3.new(14.5, 0.24, 9.2), CFrame.new(op + Vector3.new(0, 0.1, 0)), rgb(P.ashlarWarm), Enum.Material.Cobblestone, model, false)
		part("OverlookBench", Vector3.new(5.2, 1.2, 1.5), CFrame.new(op + Vector3.new(-3, 0.6, 2.2)), rgb(P.oakTimber), Enum.Material.WoodPlanks, model, true)
		part("OverlookBench", Vector3.new(5.2, 1.2, 1.5), CFrame.new(op + Vector3.new(3, 0.6, 2.2)), rgb(P.oakTimber), Enum.Material.WoodPlanks, model, true)
		addLantern(model, op + Vector3.new(0, 0, -2.5), 6.0)
	end

	-- Exactly 12 bounded lights (<= 14 mobile budget): warm amber surface pools + readable spawn/gates
	local amber, purple, crimson = rgb(P.amberLight), rgb(P.campaignPurple), rgb(P.limitlessCrimson)
	local moon = Color3.fromRGB(174, 186, 222)
	local sh = not mobileSafe
	addLight(model, origin + Vector3.new(0, 14, 30), moon, 56, 1.45, false) -- readable spawn avatar faces & route
	addLight(model, origin + Vector3.new(0, 9.5, 4), amber, 46, 2.35, sh) -- Keeper Waystone warm paving pool
	addLight(model, origin + Vector3.new(-28, 9.5, -19.5), purple, 46, 1.65, false) -- Campaign arch wash
	addLight(model, origin + Vector3.new(28, 9.5, -19.5), crimson, 46, 1.65, false) -- Limitless fractured arch wash
	addLight(model, origin + Vector3.new(-34.5, 5.2, 13.5), amber, 42, 2.65, sh) -- Medieval Forge warm hearth pool
	addLight(model, origin + Vector3.new(36, 6.2, 15), amber, 42, 2.1, false) -- Practice Yard sparring ring pool
	addLight(model, origin + Vector3.new(-12.2, 6.8, 26), amber, 34, 1.75, false) -- West spawn lantern paving wash
	addLight(model, origin + Vector3.new(12.2, 6.8, 26), amber, 34, 1.75, false) -- East spawn lantern paving wash
	addLight(model, origin + Vector3.new(-26, 6.5, 35.5), amber, 30, 1.35, false) -- SW overlook lantern
	addLight(model, origin + Vector3.new(26, 6.5, 35.5), amber, 30, 1.35, false) -- SE overlook lantern
	addLight(model, origin + Vector3.new(3.4, 7.2, -30.8), amber, 34, 1.5, false) -- Keeper north overlook
	addLight(model, origin + Vector3.new(0, 13, -15), moon, 54, 1.25, false) -- Readable mid-court & gate faces

	local pad = Instance.new("SpawnLocation")
	pad.Name = "SpawnPad"
	pad.Anchored = true
	pad.Size = Vector3.new(8, 0.4, 8)
	pad.Position = origin + Vector3.new(BastionV2Layout.spawn[1], -0.2, BastionV2Layout.spawn[2])
	pad.Transparency = 1
	pad.Neutral = true
	pad.Duration = 0
	pad.Parent = model

	model.Parent = parent
	return pad
end

return table.freeze({
	applyLighting = applyLighting,
	build = build,
})
