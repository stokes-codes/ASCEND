--!strict
-- Floor 1 combat visual effects powered by the reusable pooled VFX foundation (src/client/VFX).
-- Preserves every existing CombatController signature verbatim while upgrading trails, impacts,
-- Cinder Sweep, parry/block/dodge readability, quality presets, pooling, and accessibility.
-- Presentation only: never changes damage, hitboxes, cooldowns, or combat timing.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CloneGuard = require(script.Parent.CloneGuard)
local Budget = require(script.Parent.Parent.VFX.Budget)
local Presets = require(script.Parent.Parent.VFX.Presets)
local Runtime = require(script.Parent.Parent.VFX.Runtime)
local TellVfx = require(script.Parent.Parent.VFX.TellVfx)

local FLAME = Presets.ELEMENTS.Flame
local HOT = Runtime.toColor3(FLAME.core)
local EMBER = Runtime.toColor3(FLAME.primary)
local DEEP = Runtime.toColor3(FLAME.deep)
local ASH = Runtime.toColor3(FLAME.ash)
local SCORCH = Runtime.toColor3(FLAME.scorch)

local CHARCOAL = Runtime.toColor3(Presets.DEFENSE.dodgeCharcoal)
local DODGE_EMBER = Runtime.toColor3(Presets.DEFENSE.dodgeEmber)
local PARRY_GOLD = Runtime.toColor3(Presets.DEFENSE.parryGold)
local PARRY_PEAK = Runtime.toColor3(Presets.DEFENSE.parryPeak)
local BLOCK_GOLD = Runtime.toColor3(Presets.DEFENSE.blockGold)
local BLOCK_ASH = Runtime.toColor3(Presets.DEFENSE.blockBreakAsh)
local HURT = Runtime.toColor3(Presets.DEFENSE.hurtEdge)
local HURT_TEXT = Runtime.toColor3(Presets.DEFENSE.hurtText)

local SPAWN_ASH = Runtime.toColor3(Presets.PROGRESSION.spawnAsh)
local DEATH_ASH = Runtime.toColor3(Presets.PROGRESSION.deathAsh)
local VICTORY_PEARL = Runtime.toColor3(Presets.PROGRESSION.victoryPearl)
local VICTORY_GOLD = Runtime.toColor3(Presets.PROGRESSION.victoryGold)
local DEFEAT_EMBER = Runtime.toColor3(Presets.PROGRESSION.defeatEmber)

local FEET = 2.9
local FAN_SLICES = 12
local GHOST_SETS = 3

local function tween(target: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad), goal):Play()
end

-- Creates a lightweight floor fan matching the exact server reach and arcDegrees.
local function addFan(root: BasePart, aim: Vector3, reach: number, degrees: number, color: Color3, transparency: number): { Part }
	local base = CFrame.lookAt(root.Position, root.Position + aim) * CFrame.new(0, -FEET, 0)
	local slice = degrees / FAN_SLICES
	local width = 2 * reach * math.tan(math.rad(slice / 2))
	local parts: { Part } = {}
	local container = Runtime.getFolder()
	for index = 1, FAN_SLICES do
		local angle = (index - 0.5) * slice - degrees / 2
		local frame = base * CFrame.Angles(0, math.rad(angle), 0) * CFrame.new(0, index * 0.002, -reach / 2)
		local part = Instance.new("Part")
		part.Name = "FlameFanSlice"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Size = Vector3.new(width, 0.05, reach)
		part.CFrame = frame
		part.Color = color
		part.Transparency = transparency
		part.Parent = container
		table.insert(parts, part)
	end
	return parts
end

local function fadeAll(parts: { Part }, seconds: number)
	for _, part in parts do
		tween(part, seconds, { Transparency = 1 })
	end
	task.delay(seconds + 0.02, function()
		for _, part in parts do
			if part.Parent then
				part:Destroy()
			end
		end
	end)
end

-- Layered Flame weapon trail synchronized with Basic 1 / Basic 2 / Basic 3 swings.
local function swing(root: BasePart, aim: Vector3, reach: number, degrees: number, windup: number, active: number, fromLeft: boolean)
	Runtime.trailArc(root, aim, reach, degrees, windup, active, fromLeft, HOT, EMBER)
	local caps = Runtime.effectiveCaps()
	-- Brief mid-swing spark flick and warm hand glow on Medium / High.
	task.delay(windup, function()
		if not root.Parent then
			return
		end
		local tip = root.Position + aim * (reach * 0.65)
		Runtime.burst(tip, {
			count = 7,
			speed = 16,
			color = ColorSequence.new(HOT, EMBER),
			sizeStart = 0.45,
			sizeEnd = 0,
			lifetimeMin = 0.14,
			lifetimeMax = 0.28,
			priority = "Combat",
		})
		if caps.enableTemporaryLights then
			Runtime.flashLight(tip, EMBER, 6, 1.1, 0.16, "Combat")
		end
	end)
end

-- Basic 3 heavy finisher: bright ember arc, ground scorch disc, directional burst, and shockwave ring.
local function slam(root: BasePart, aim: Vector3, reach: number, degrees: number, windup: number)
	task.delay(windup, function()
		if not root.Parent then
			return
		end
		local caps = Runtime.effectiveCaps()
		local fanTrans = Budget.safeTransparency(0.4, caps, true)
		fadeAll(addFan(root, aim, reach, degrees, EMBER, fanTrans), 0.26)
		local impactPos = root.Position + aim * (reach * 0.55) - Vector3.yAxis * 1.1
		local floorPos = Vector3.new(impactPos.X, root.Position.Y - FEET + 0.02, impactPos.Z)

		Runtime.burst(impactPos, {
			count = 26,
			speed = 32,
			color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, HOT),
				ColorSequenceKeypoint.new(0.5, EMBER),
				ColorSequenceKeypoint.new(1, ASH),
			}),
			sizeStart = 0.78,
			sizeEnd = 0,
			lifetimeMin = 0.2,
			lifetimeMax = 0.42,
			priority = "Combat",
		})
		Runtime.ring(impactPos, EMBER, 1.8, 8.5, 0.28, 5, "Combat")
		Runtime.flashLight(impactPos + Vector3.yAxis, EMBER, 8.5, 1.7, 0.24, "Combat")
		if caps.enableGroundScorch then
			Runtime.groundDisc(floorPos, reach * 0.32, SCORCH, 0.45, 1.4, reach * 0.42, Enum.Material.SmoothPlastic, "Combat")
		end
	end)
end

-- Skill1 — Cinder Sweep: gathering wind-up ember, readable 70-degree floor cone outline,
-- sweeping flame pulse wave, and brief ground scorch.
local function sweep(root: BasePart, aim: Vector3, reach: number, degrees: number, windup: number, active: number)
	local caps = Runtime.effectiveCaps()
	-- Wind-up gather cue at hands so player sees Cinder Sweep committing before the active pulse.
	Runtime.burst(root.Position + aim * 1.4, {
		count = 8,
		speed = 8,
		color = ColorSequence.new(HOT, DEEP),
		sizeStart = 0.5,
		sizeEnd = 0.1,
		lifetimeMin = 0.12,
		lifetimeMax = math.max(0.16, windup),
		acceleration = Vector3.new(0, 6, 0),
		priority = "Combat",
	})

	local outline = addFan(root, aim, reach, degrees, EMBER, 1)
	local windupTargetTrans = Budget.safeTransparency(0.58, caps, false)
	for _, part in outline do
		tween(part, windup, { Transparency = windupTargetTrans })
	end

	task.delay(windup, function()
		if not root.Parent then
			fadeAll(outline, 0.15)
			return
		end
		local activeCaps = Runtime.effectiveCaps()
		local activeTrans = Budget.safeTransparency(0.18, activeCaps, true)
		for _, part in outline do
			part.Color = HOT
			part.Transparency = activeTrans
			tween(part, 0.28, { Color = DEEP })
		end
		fadeAll(outline, 0.44)

		local midFloor = root.Position + aim * (reach * 0.5) - Vector3.yAxis * (FEET - 0.03)
		Runtime.flashLight(midFloor + Vector3.yAxis * 2, EMBER, 10, 1.8, 0.32, "Combat")
		if activeCaps.enableGroundScorch then
			Runtime.groundDisc(midFloor, reach * 0.28, SCORCH, 0.48, 1.8, reach * 0.46, Enum.Material.SmoothPlastic, "Combat")
		end

		local stepDist = if activeCaps.quality == "Low" or activeCaps.reducedMotion then 6 else 4
		local sides: { number } = if activeCaps.quality == "Low" then { 0 } else { -0.68, 0, 0.68 }
		for distance = 4, reach, stepDist do
			for _, side in sides do
				local direction = CFrame.Angles(0, math.rad(side * degrees / 2), 0):VectorToWorldSpace(aim)
				task.delay(active * distance / reach, function()
					if not root.Parent then
						return
					end
					Runtime.burst(root.Position + direction * distance - Vector3.yAxis * 2, {
						count = 9,
						speed = 21,
						color = ColorSequence.new(HOT, EMBER),
						sizeStart = 0.72,
						sizeEnd = 0,
						lifetimeMin = 0.18,
						lifetimeMax = 0.38,
						acceleration = Vector3.new(0, 8, 0),
						priority = "Combat",
					})
				end)
			end
		end
	end)
end

-- Pre-cloned body ghosts for dodge afterimages + pre-warmed VFX pools before combat starts.
type Ghost = { source: BasePart, part: BasePart }
local ghosts: { character: Model, sets: { { Ghost } } }? = nil

local function prepare(character: Model)
	Runtime.prewarm()
	local old = ghosts
	if old ~= nil and old.character == character then
		return
	end
	if old ~= nil then
		for _, set in old.sets do
			for _, ghost in set do
				if ghost.part.Parent then
					ghost.part:Destroy()
				end
			end
		end
	end
	local container = Runtime.getFolder()
	local sets: { { Ghost } } = {}
	for index = 1, GHOST_SETS do
		local set: { Ghost } = {}
		for _, item in character:GetDescendants() do
			if item:IsA("BasePart") and item.Transparency < 1 then
				if not item.Archivable then
					continue
				end
				local cloned: any = item:Clone()
				if not CloneGuard.usable(item.Archivable, cloned) then
					continue
				end
				local part = cloned :: BasePart
				part:ClearAllChildren()
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				part.CastShadow = false
				part.Material = Enum.Material.ForceField
				part.Color = if index % 2 == 1 then DODGE_EMBER else CHARCOAL
				part.Transparency = 1
				part.Parent = container
				table.insert(set, { source = item, part = part })
			end
		end
		table.insert(sets, set)
	end
	ghosts = { character = character, sets = sets }
end

-- Dodge: crisp takeoff dust/ember burst + quality-scaled charcoal-gold afterimages.
local function dodge(character: Model, seconds: number)
	prepare(character)
	local caps = Runtime.effectiveCaps()
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local footPos = root.Position - Vector3.yAxis * (FEET - 0.15)
		Runtime.groundDisc(footPos, 1.4, CHARCOAL, 0.45, 0.24, 3.2, Enum.Material.SmoothPlastic, "Defense")
		Runtime.burst(footPos + Vector3.yAxis * 0.4, {
			count = 10,
			speed = 18,
			color = ColorSequence.new(DODGE_EMBER, CHARCOAL),
			sizeStart = 0.55,
			sizeEnd = 0,
			lifetimeMin = 0.16,
			lifetimeMax = 0.3,
			priority = "Defense",
		})
	end

	local current = ghosts
	if current == nil then
		return
	end
	local countToShow = math.clamp(caps.maxAfterimages, 1, #current.sets)
	local ghostStartTrans = Budget.safeTransparency(0.28, caps, true)
	for index = 1, countToShow do
		local set = current.sets[index]
		task.delay(seconds * (index - 1) / math.max(countToShow, 1), function()
			for _, ghost in set do
				if ghost.source.Parent and ghost.part.Parent then
					ghost.part.CFrame = ghost.source.CFrame
					ghost.part.Transparency = ghostStartTrans
					tween(ghost.part, 0.28, { Transparency = 1 })
				end
			end
		end)
	end
end

-- Connected hit reported by authoritative RunChanged health loss.
local function hit(model: Model?, damage: number, killed: boolean, humanoid: Humanoid?)
	local root = if model then model.PrimaryPart else nil
	if not model or not root then
		return
	end
	local caps = Runtime.effectiveCaps()
	local center = root.Position + Vector3.yAxis * 0.5

	if caps.enableImpactHighlight then
		local flash = Instance.new("Highlight")
		flash.FillColor = HOT
		flash.FillTransparency = Budget.safeTransparency(0.14, caps, true)
		flash.OutlineColor = EMBER
		flash.OutlineTransparency = Budget.safeTransparency(0.1, caps, true)
		flash.DepthMode = Enum.HighlightDepthMode.Occluded
		flash.Adornee = model
		flash.Parent = Runtime.getFolder()
		tween(flash, 0.2, { FillTransparency = 1, OutlineTransparency = 1 })
		task.delay(0.22, function()
			if flash.Parent then
				flash:Destroy()
			end
		end)
	end

	Runtime.burst(center, {
		count = if killed then 34 else 14,
		speed = if killed then 34 else 22,
		color = ColorSequence.new(HOT, ASH),
		sizeStart = if killed then 0.85 else 0.62,
		sizeEnd = 0,
		lifetimeMin = 0.18,
		lifetimeMax = if killed then 0.45 else 0.34,
		priority = "Combat",
	})
	Runtime.ring(
		center,
		if killed then EMBER else HOT,
		if killed then 2.2 else 1.1,
		if killed then 11.5 else 4.2,
		if killed then 0.36 else 0.18,
		if killed then 5 else 3,
		"Combat"
	)
	Runtime.flashLight(
		center,
		if killed then EMBER else HOT,
		if killed then 10 else 6.5,
		if killed then 1.9 else 1.2,
		if killed then 0.26 else 0.15,
		"Combat"
	)

	if killed then
		-- Non-gore ash dissipation matching D02 visual language.
		Runtime.burst(root.Position + Vector3.yAxis * 0.8, {
			count = 14,
			speed = 10,
			color = ColorSequence.new(DEATH_ASH, ASH),
			texture = Presets.TEXTURES.smoke,
			sizeStart = 0.9,
			sizeEnd = 2.1,
			lifetimeMin = 0.3,
			lifetimeMax = 0.55,
			acceleration = Vector3.new(0, 9, 0),
			lightEmission = 0.15,
			priority = "Combat",
		})
	end

	Runtime.floatText(root.Position + Vector3.yAxis * 3.4, tostring(math.max(1, math.round(damage))), HOT, if killed then 34 else 25)
	Runtime.shake(humanoid, if killed then 0.7 else 0.3)
end

-- Parry window open: crisp frontal gold guard ring distinct from Block's shield plane.
local function parry(root: BasePart)
	local front = root.Position + root.CFrame.LookVector * 1.6
	Runtime.ring(front, PARRY_GOLD, 2.4, 5.6, 0.2, 5, "Defense")
	Runtime.burst(front, {
		count = 6,
		speed = 10,
		color = ColorSequence.new(PARRY_PEAK, PARRY_GOLD),
		sizeStart = 0.35,
		sizeEnd = 0,
		lifetimeMin = 0.12,
		lifetimeMax = 0.22,
		priority = "Defense",
	})
end

-- Successful Parry: unmistakable concentric snap shockwave, bright gold sparks, callout, micro-shake.
local function parried(root: BasePart, humanoid: Humanoid?)
	local front = root.Position + root.CFrame.LookVector * 2.1
	Runtime.ring(front, PARRY_PEAK, 2.5, 13.5, 0.34, 6, "Defense")
	Runtime.ring(front, PARRY_GOLD, 5.2, 1.4, 0.18, 4, "Defense")
	Runtime.burst(front, {
		count = 32,
		speed = 38,
		color = ColorSequence.new(PARRY_PEAK, PARRY_GOLD),
		sizeStart = 0.72,
		sizeEnd = 0,
		lifetimeMin = 0.18,
		lifetimeMax = 0.38,
		priority = "Defense",
	})
	Runtime.flashLight(front, PARRY_GOLD, 10, 2.1, 0.22, "Defense")
	Runtime.floatText(front + Vector3.yAxis * 2.5, "PARRY!", PARRY_GOLD, 32)
	Runtime.shake(humanoid, 0.5)
end

-- Block hold: frontal charcoal-gold ForceField shield plane with subtle rim contrast.
-- Returns a teardown callback that cleanly lowers the shield.
local function guard(root: BasePart): () -> ()
	local caps = Runtime.effectiveCaps()
	local shield = Instance.new("Part")
	shield.Name = "BlockShield"
	shield.Anchored = true
	shield.CanCollide = false
	shield.CanQuery = false
	shield.CanTouch = false
	shield.CastShadow = false
	shield.Material = Enum.Material.ForceField
	shield.Color = BLOCK_GOLD
	shield.Size = Vector3.new(4.4, 4.8, 0.22)
	shield.Transparency = 0.9
	shield.CFrame = root.CFrame * CFrame.new(0, 0, -2.2)
	shield.Parent = Runtime.getFolder()

	local targetTrans = Budget.safeTransparency(0.36, caps, false)
	tween(shield, 0.08, { Transparency = targetTrans })

	local follow = RunService.PreRender:Connect(function()
		if root.Parent and shield.Parent then
			shield.CFrame = root.CFrame * CFrame.new(0, 0, -2.2)
		end
	end)

	local lowered = false
	return function()
		if lowered then
			return
		end
		lowered = true
		tween(shield, 0.12, { Transparency = 1 })
		task.delay(0.14, function()
			follow:Disconnect()
			if shield.Parent then
				shield:Destroy()
			end
		end)
	end
end

-- Blocked frontal hit: subdued shield flash distinct from Parry success.
local function blockedHit(root: BasePart)
	local front = root.Position + root.CFrame.LookVector * 2.1
	Runtime.ring(front, BLOCK_GOLD, 1.8, 4.8, 0.18, 3, "Defense")
	Runtime.burst(front, {
		count = 10,
		speed = 18,
		color = ColorSequence.new(BLOCK_GOLD, CHARCOAL),
		sizeStart = 0.45,
		sizeEnd = 0,
		lifetimeMin = 0.14,
		lifetimeMax = 0.26,
		priority = "Defense",
	})
end

-- Block 0-mana break: shield shatters into charcoal/ash chips.
local function guardBreak(root: BasePart)
	local front = root.Position + root.CFrame.LookVector * 2.1
	Runtime.burst(front, {
		count = 16,
		speed = 20,
		color = ColorSequence.new(BLOCK_GOLD, BLOCK_ASH),
		sizeStart = 0.55,
		sizeEnd = 0.1,
		lifetimeMin = 0.22,
		lifetimeMax = 0.42,
		priority = "Defense",
	})
	Runtime.ring(front, BLOCK_ASH, 3.8, 6.2, 0.24, 3, "Defense")
end

-- Enemy spawn: non-damaging ash rise cue (never looks like a CombatTell).
local function enemySpawn(position: Vector3)
	Runtime.groundDisc(position + Vector3.yAxis * 0.05, 0.9, SPAWN_ASH, 0.45, 0.42, 2.6, Enum.Material.SmoothPlastic, "Combat")
	Runtime.burst(position + Vector3.yAxis * 0.6, {
		count = 12,
		speed = 9,
		color = ColorSequence.new(SPAWN_ASH, DEATH_ASH),
		texture = Presets.TEXTURES.smoke,
		sizeStart = 0.7,
		sizeEnd = 1.6,
		lifetimeMin = 0.26,
		lifetimeMax = 0.48,
		acceleration = Vector3.new(0, 8, 0),
		lightEmission = 0.2,
		priority = "Combat",
	})
end

-- Enemy defeat: standalone ash-burst cue if called without hit().
local function enemyDefeat(position: Vector3)
	Runtime.burst(position + Vector3.yAxis * 0.8, {
		count = 18,
		speed = 14,
		color = ColorSequence.new(DEATH_ASH, ASH),
		texture = Presets.TEXTURES.smoke,
		sizeStart = 0.85,
		sizeEnd = 2.0,
		lifetimeMin = 0.28,
		lifetimeMax = 0.5,
		acceleration = Vector3.new(0, 8, 0),
		lightEmission = 0.2,
		priority = "Combat",
	})
	Runtime.ring(position + Vector3.yAxis * 0.5, EMBER, 1.5, 8.5, 0.35, 4, "Combat")
end

-- Player victory flourish cue: pearl-gold rising ascent motes (passive, non-blocking).
local function playerVictory(root: BasePart)
	local feet = root.Position - Vector3.yAxis * (FEET - 0.08)
	Runtime.groundDisc(feet, 2.2, VICTORY_GOLD, 0.45, 0.9, 6.5, Enum.Material.Neon, "Ambient")
	Runtime.burst(root.Position, {
		count = 22,
		speed = 11,
		color = ColorSequence.new(VICTORY_PEARL, VICTORY_GOLD),
		sizeStart = 0.55,
		sizeEnd = 0,
		lifetimeMin = 0.5,
		lifetimeMax = 0.95,
		acceleration = Vector3.new(0, 12, 0),
		drag = 1.5,
		priority = "Ambient",
	})
	Runtime.flashLight(root.Position + Vector3.yAxis, VICTORY_GOLD, 16, 1.8, 0.65, "Ambient")
end

-- Player defeat dissipation cue: calm ember/ash fade, zero gore.
local function playerDefeat(root: BasePart)
	Runtime.burst(root.Position, {
		count = 16,
		speed = 9,
		color = ColorSequence.new(DEFEAT_EMBER, DEATH_ASH),
		texture = Presets.TEXTURES.smoke,
		sizeStart = 0.75,
		sizeEnd = 1.8,
		lifetimeMin = 0.35,
		lifetimeMax = 0.7,
		acceleration = Vector3.new(0, 5, 0),
		lightEmission = 0.25,
		priority = "Combat",
	})
end

local hurtGui: ScreenGui? = nil
local hurtEdges: { Frame } = {}
local function getHurtEdges(): { Frame }
	local currentGui = hurtGui
	if currentGui and currentGui.Parent then
		return hurtEdges
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "ASCENDHurt"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = -1
	hurtEdges = {}
	for _, edge in {
		{ UDim2.fromScale(0, 0), UDim2.fromScale(0.22, 1), 0 },
		{ UDim2.fromScale(0.78, 0), UDim2.fromScale(0.22, 1), 180 },
		{ UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.25), 90 },
		{ UDim2.fromScale(0, 0.75), UDim2.fromScale(1, 0.25), 270 },
	} :: { { any } } do
		local frame = Instance.new("Frame")
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = HURT
		frame.BackgroundTransparency = 1
		frame.Position = edge[1]
		frame.Size = edge[2]
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = edge[3]
		gradient.Transparency = NumberSequence.new(0, 1)
		gradient.Parent = frame
		frame.Parent = gui
		table.insert(hurtEdges, frame)
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	hurtGui = gui
	return hurtEdges
end

local function hurt(root: BasePart, humanoid: Humanoid?, damage: number)
	local caps = Runtime.effectiveCaps()
	local edgeTrans = Budget.safeTransparency(0.35, caps, true)
	for _, edge in getHurtEdges() do
		edge.BackgroundTransparency = edgeTrans
		tween(edge, 0.45, { BackgroundTransparency = 1 })
	end
	Runtime.floatText(root.Position + Vector3.yAxis * 3.5, "-" .. tostring(math.max(1, math.round(damage))), HURT_TEXT, 26)
	Runtime.shake(humanoid, 0.8)
end

local function cleanup()
	TellVfx.clearAll()
	Runtime.cleanup()
end

-- Warm effect pools asynchronously on client load to prevent first-hit allocation hitches.
task.defer(Runtime.prewarm)

local CombatEffects = {
	-- Legacy CombatController-compatible API (signatures unchanged):
	swing = swing,
	slam = slam,
	sweep = sweep,
	prepare = prepare,
	dodge = dodge,
	hit = hit,
	parry = parry,
	parried = parried,
	guard = guard,
	hurt = hurt,
	-- Additive Phase 1 / Phase 2 hooks for follow-up G01 / U01 wiring:
	-- Note: keep showTell unwired while server StalkerBody draws Stalker markings.
	blockedHit = blockedHit,
	guardBreak = guardBreak,
	enemySpawn = enemySpawn,
	enemyDefeat = enemyDefeat,
	playerVictory = playerVictory,
	playerDefeat = playerDefeat,
	showTell = TellVfx.showTell,
	clearTell = TellVfx.clearTell,
	clearAllTells = TellVfx.clearAll,
	setQuality = Runtime.setQuality,
	setSettings = Runtime.setSettings,
	setReducedMotion = Runtime.setReducedMotion,
	setReducedFlashing = Runtime.setReducedFlashing,
	setEffectIntensity = Runtime.setEffectIntensity,
	getSettings = Runtime.getSettings,
	getPoolStats = Runtime.getPoolStats,
	prewarm = Runtime.prewarm,
	cleanup = cleanup,
}
table.freeze(CombatEffects)
return CombatEffects
