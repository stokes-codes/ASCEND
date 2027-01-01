-- ART-02 construction assertions. Loaded by tests/check_art02.py after the mock and art modules.
local Greybox = Modules.Greybox
local Theme = Modules.Theme
local Layout = Modules.Layout
local Bastion = Modules.Bastion

local failures: { string } = {}
local count = 0
local function test(name: string, body: () -> ())
	count += 1
	local ok, err = pcall(body)
	if not ok then
		table.insert(failures, name .. "\n    " .. tostring(err))
	end
end
local function equal(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(`{label or "value"}: expected {expected}, got {actual}`, 2)
	end
end
local function near(actual: number, expected: number, label: string)
	if math.abs(actual - expected) > 1e-4 then
		error(`{label}: expected {expected}, got {actual}`, 2)
	end
end

local function addLimbs(model: any, root: any)
	for _, name in { "Torso", "Head", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Chest" } do
		local part = Instance.new("Part")
		part.Name = name
		part.CFrame = root.CFrame
		part.Parent = model
	end
end

local function weldParent(part: any): any
	for _, child in part:GetChildren() do
		if child.ClassName == "Weld" or child.Name == "LookWeld" then
			return child.Part0
		end
	end
	return nil
end

local function partsNamed(model: any, name: string): { any }
	local list = {}
	for _, child in model:GetDescendants() do
		if child.Name == name then
			table.insert(list, child)
		end
	end
	return list
end

local function inVfxPool(instance: any): boolean
	local current = instance
	while current do
		if current.Name == "AscendVfxPool" then
			return true
		end
		current = current.Parent
	end
	return false
end

local function countClass(model: any, className: string): number
	local n = 0
	for _, child in model:GetDescendants() do
		if inVfxPool(child) then
			continue
		end
		if child.ClassName == className or (className == "BasePart" and child:IsA("BasePart")) then
			n += 1
		end
	end
	return n
end

local function countLights(model: any): (number, number)
	local shadowed, unshadowed = 0, 0
	for _, child in model:GetDescendants() do
		if child.ClassName == "PointLight" or child.ClassName == "SpotLight" then
			if child.Shadows then
				shadowed += 1
			else
				unshadowed += 1
			end
		end
	end
	return shadowed, unshadowed
end

test("Sanctuary keeps the greybox floor, pad, keeper and gate", function()
	Theme.resetOptions()
	local folder = Instance.new("Folder")
	local origin = Vector3.new(0, 100, 0)
	local pad = Greybox.createSanctuary(origin, folder)
	local sanctuary = folder:FindFirstChild("Sanctuary")
	assert(sanctuary, "Sanctuary model missing")
	local floor = partsNamed(sanctuary, "Floor")[1]
	equal(floor.Size.X, 40, "floor width")
	equal(floor.Size.Z, 40, "floor depth")
	near(floor.Position.Y + floor.Size.Y / 2, origin.Y, "floor top")
	equal(pad.Name, "SpawnPad")
	equal(pad.ClassName, "SpawnLocation")
	equal(pad.Size.X, 8)
	equal(pad.Size.Y, 0.4)
	equal(pad.Size.Z, 8)
	near(pad.Position.X, 0, "pad x")
	near(pad.Position.Y, 100.2, "pad y")
	near(pad.Position.Z, 10, "pad z")
	equal(pad.Neutral, true)
	equal(pad.Duration, 0)
	local keeper = partsNamed(sanctuary, "Keeper")[1]
	equal(keeper.Size.Y, 6)
	near(keeper.Position.X, -9, "keeper x")
	near(keeper.Position.Y, 103, "keeper y")
	near(keeper.Position.Z, -8, "keeper z")
	local gates = partsNamed(sanctuary, "TowerGate")
	equal(#gates, 3)
	local posts = 0
	local lintel = false
	for _, gate in gates do
		if gate.Size.Y == 11 then
			posts += 1
			equal(math.abs(gate.Position.X), 4)
			near(gate.Position.Y, 105.5, "gate post y")
			near(gate.Position.Z, -19, "gate post z")
		elseif gate.Size.X == 9.5 then
			lintel = true
			near(gate.Position.Y, 111.7, "lintel y")
		end
	end
	equal(posts, 2)
	equal(lintel, true)
end)

test("the lobby is a closed room of its own with two gates, the shop and a pad, and nothing of the campaign", function()
	Theme.resetOptions()
	local folder = Instance.new("Folder")
	local pad = Greybox.createLobby(Vector3.new(0, 100, 0), folder)
	local lobby = folder:FindFirstChild("Lobby")
	local size = Layout.lobby
	near(pad.Position.Z, 10, "pad z")
	equal(#partsNamed(lobby, "Keeper") + #partsNamed(lobby, "TowerGate"), 0, "the altar's room is in the campaign")
	equal(#partsNamed(lobby, "ModeGate"), 6)
	local floors = partsNamed(lobby, "Floor")
	equal(#floors, 1)
	equal(floors[1].Size.X, size.width)
	equal(floors[1].Size.Z, size.depth)
	near(floors[1].Position.Y + floors[1].Size.Y / 2, 100, "floor top")
	-- Nobody can fall out.
	local sides = {}
	-- A little behind the model's walls, so the two never flicker.
	local function isClose(gap: number): boolean
		return gap > 0.1 and gap < 0.3
	end
	for _, wall in partsNamed(lobby, "Wall") do
		if wall.Size.X == 2 then
			sides[`x{math.sign(wall.Position.X)}`] = wall.Size.Z >= size.depth and isClose(math.abs(wall.Position.X) - 1 - size.width / 2)
		else
			sides[`z{math.sign(wall.Position.Z)}`] = wall.Size.X >= size.width and isClose(math.abs(wall.Position.Z) - 1 - size.depth / 2)
		end
	end
	for _, side in { "x-1", "x1", "z-1", "z1" } do
		equal(sides[side], true, `wall {side}`)
	end
	-- No solid part stands on the way from the pad to a gate.
	for _, part in lobby:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and part.Position.Y > 100.5 and part.Position.Y < 106 then
			for _, x in size.gateX do
				if math.abs(part.Position.X - x) < 3 + part.Size.X / 2 and part.Position.Z < 12 and part.Position.Z > -20 then
					error(`{part.Name} stands in the gate at {x}`)
				end
			end
		end
	end
	local parts = countClass(lobby, "BasePart")
	if parts > 60 then
		error(`the lobby has {parts} parts`)
	end
	local shadowed, unshadowed = countLights(lobby)
	if shadowed > 1 or unshadowed > 5 then
		error(`lobby lights shadowed={shadowed} unshadowed={unshadowed}`)
	end
	print(`Lobby: {parts} parts, {shadowed} + {unshadowed} lights`)
end)

test("the bastion is an open terrace nobody can fall off, with every place where the numbers say", function()
	Theme.resetOptions()
	local folder = Instance.new("Folder")
	local pad = Greybox.createBastion(Vector3.new(0, 100, 0), folder)
	-- The client reads from the name which of the two lobbies this is.
	local room = folder:FindFirstChild("Bastion")
	local size = Bastion
	near(pad.Position.X, size.spawn[1], "pad x")
	near(pad.Position.Z, size.spawn[2], "pad z")
	local floor = partsNamed(room, "Floor")[1]
	equal(floor.Size.X, size.width)
	equal(floor.Size.Z, size.depth)
	near(floor.Position.Y + floor.Size.Y / 2, 100, "floor top")
	equal(#partsNamed(room, "Roof"), 0, "the sky is open")
	local sides = {}
	for _, guard in partsNamed(room, "Guard") do
		equal(guard.CanCollide, true)
		-- Seen through, so the camera may look back in from outside.
		equal(guard.Transparency, 1)
		equal(guard.Size.Y >= 40, true, "a jump goes over it")
		near(guard.Position.Y - guard.Size.Y / 2, 100, "a gap under the guard")
		if guard.Size.X == 2 then
			sides[`x{math.sign(guard.Position.X)}`] = guard.Size.Z >= size.depth and math.abs(math.abs(guard.Position.X) - 1 - size.width / 2) < 0.01
		else
			sides[`z{math.sign(guard.Position.Z)}`] = guard.Size.X >= size.width and math.abs(math.abs(guard.Position.Z) - 1 - size.depth / 2) < 0.01
		end
	end
	for _, side in { "x-1", "x1", "z-1", "z1" } do
		equal(sides[side], true, `guard {side}`)
	end
	equal(#partsNamed(room, "ModeGate"), 0, "an arch of gold in front of the artist's gate")
	equal(#partsNamed(room, "Statue"), #size.statues.x)
	equal(#partsNamed(room, "Bay"), #size.bays)
	-- As many posts at a spot as go together.
	equal(#partsNamed(room, "BayPost"), 2 * (1 + 2 + 3 + 4))
	-- Nothing solid stands on a spot, in a gate or on the pad.
	for _, part in room:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and part.Position.Y + part.Size.Y / 2 > 100.5 and part.Name ~= "Guard" then
			local function isFree(at, reach, label)
				local x = math.max(0, math.abs(part.Position.X - at[1]) - part.Size.X / 2)
				local z = math.max(0, math.abs(part.Position.Z - at[2]) - part.Size.Z / 2)
				if part.Position.Y - part.Size.Y / 2 < 106 and math.sqrt(x * x + z * z) < reach then
					error(`{part.Name} stands on {label}`)
				end
			end
			isFree(size.spawn, 6, "the pad")
			for _, gate in size.gates do
				isFree(gate.at, 3, "the way through a gate")
				-- And from the light of its portal to the terrace.
				isFree({ gate.at[1], gate.at[2] + gate.front }, 2.5, "the way into a gate")
			end
			for _, bay in size.bays do
				isFree(bay.at, size.bayReach, bay.mode)
			end
		end
	end
	local parts = countClass(room, "BasePart")
	local shadowed, unshadowed = countLights(room)
	if parts > 110 or shadowed > 0 or unshadowed > 8 then
		error(`the bastion has {parts} parts, {shadowed} + {unshadowed} lights`)
	end
	print(`Bastion: {parts} parts, {shadowed} + {unshadowed} lights`)
end)

test("Floor 1 keeps pillars, south gate, entrance and five spawns", function()
	Theme.resetOptions()
	local folder = Instance.new("Folder")
	local origin = Vector3.new(0, 100, -150)
	local arena = Greybox.createArena(origin, folder)
	equal(arena.model.Name, "CinderLanding")
	local floor = partsNamed(arena.model, "Floor")[1]
	equal(floor.Size.X, 80)
	equal(floor.Size.Z, 60)
	equal(floor.Color.r, 72)
	equal(floor.Color.g, 69)
	equal(floor.Color.b, 76)
	local pillars = partsNamed(arena.model, "Pillar")
	equal(#pillars, 2)
	for _, pillar in pillars do
		equal(pillar.Size.X, 6)
		equal(pillar.Size.Y, 4.5)
		equal(pillar.Size.Z, 6)
		equal(math.abs(pillar.Position.X), 13)
		near(pillar.Position.Y, 102.25, "pillar y")
		near(pillar.Position.Z, -150, "pillar z")
		equal(pillar.CanCollide, true)
	end
	local gates = partsNamed(arena.model, "SouthGate")
	equal(#gates, 2)
	for _, gate in gates do
		equal(math.abs(gate.Position.X), 4)
		near(gate.Position.Z, -150 + 29.7, "south gate z")
	end
	near(arena.entrance.Position.X, 0, "entrance x")
	near(arena.entrance.Position.Y, 103.5, "entrance y")
	near(arena.entrance.Position.Z, -126, "entrance z")
	equal(#arena.spawnPoints, 5)
	local expected = Layout.arena.spawnOffsets
	for index, offset in expected do
		near(arena.spawnPoints[index].X, origin.X + offset.x, "spawn x")
		near(arena.spawnPoints[index].Y, origin.Y + offset.y, "spawn y")
		near(arena.spawnPoints[index].Z, origin.Z + offset.z, "spawn z")
	end
end)

test("decorative parts never collide, query or touch", function()
	Theme.resetOptions()
	local folder = Instance.new("Folder")
	Greybox.createSanctuary(Vector3.new(0, 100, 0), folder)
	local arena = Greybox.createArena(Vector3.new(0, 100, -150), folder)
	for _, modelName in { "Sanctuary", "CinderLanding" } do
		local model = folder:FindFirstChild(modelName) or arena.model
		for _, child in model:GetDescendants() do
			if child:GetAttribute("AscendDecor") then
				equal(child.Anchored, true, child.Name .. " anchored")
				equal(child.CanCollide, false, child.Name .. " collide")
				equal(child.CanQuery, false, child.Name .. " query")
				equal(child.CanTouch, false, child.Name .. " touch")
			end
		end
	end
end)

test("the gate of the Sanctuary is a way in, closed at its end", function()
	local folder = Instance.new("Folder")
	Greybox.createSanctuary(Vector3.new(0, 100, 0), folder)
	local room = folder:FindFirstChild("Sanctuary")
	-- The solid part at a point, if there is one.
	local function at(x: number, y: number, z: number): string?
		for _, part in room:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide and math.abs(part.Position.X - x) < part.Size.X / 2
				and math.abs(part.Position.Y - 100 - y) < part.Size.Y / 2 and math.abs(part.Position.Z - z) < part.Size.Z / 2 then
				return part.Name
			end
		end
		return nil
	end
	for z = -18, -29 do
		for x = -3, 3 do
			assert(at(x, 1, z) == nil and at(x, 6, z) == nil and at(x, 10, z) == nil, `{at(x, 1, z) or at(x, 6, z) or at(x, 10, z)} in the way at {x}, {z}`)
			assert(at(x, -0.5, z), `no floor at {x}, {z}`)
		end
		if z < -20 then
			assert(at(-3.8, 5, z) and at(3.8, 5, z) and at(0, 11.5, z), `a hole in the passage at {z}`)
		end
	end
	assert(at(0, 5, -30.5) == "PassageEnd", "the passage has no end")
	assert(at(10, 5, -21) == "Wall" and at(-10, 5, -21) == "Wall" and at(0, 15, -21) == "Wall", "a hole in the wall")
end)

test("the practice targets stand in their own light", function()
	local folder = Instance.new("Folder")
	Greybox.createSanctuary(Vector3.new(0, 100, 0), folder)
	local room = folder:FindFirstChild("Sanctuary")
	local lamp = room:FindFirstChild("PracticeLight")
	assert(lamp, "no light over the targets")
	local targets = 0
	for _, child in room:GetChildren() do
		if child.Name == "Dummy" then
			targets += 1
			local from, to = child.PrimaryPart.Position, lamp.Position
			local away = math.sqrt((from.X - to.X) ^ 2 + (from.Y - to.Y) ^ 2 + (from.Z - to.Z) ^ 2)
			assert(away < 10, `a target is {away} studs from its light`)
		end
	end
	equal(targets, 2)
end)

test("Sanctuary and Floor 1 stay inside mobile budgets", function()
	Theme.resetOptions()
	local folder = Instance.new("Folder")
	Greybox.createSanctuary(Vector3.new(0, 100, 0), folder)
	local sanctuary = folder:FindFirstChild("Sanctuary")
	local arena = Greybox.createArena(Vector3.new(0, 100, -150), folder)
	local sanctuaryParts = countClass(sanctuary, "BasePart")
	local arenaParts = countClass(arena.model, "BasePart")
	if sanctuaryParts > Theme.budgets.sanctuary.baseParts then
		error(`Sanctuary BaseParts {sanctuaryParts} exceed 180`)
	end
	if arenaParts > Theme.budgets.arena.baseParts then
		error(`Arena BaseParts {arenaParts} exceed 280`)
	end
	local sShadow, sFree = countLights(sanctuary)
	local aShadow, aFree = countLights(arena.model)
	if sShadow > 1 or sFree > 3 then
		error(`Sanctuary lights shadowed={sShadow} unshadowed={sFree}`)
	end
	if aShadow > 1 or aFree > 4 then
		error(`Arena lights shadowed={aShadow} unshadowed={aFree}`)
	end
	local sanctuaryEmitters = countClass(sanctuary, "ParticleEmitter")
	local arenaEmitters = countClass(arena.model, "ParticleEmitter")
	if sanctuaryEmitters < 1 or sanctuaryEmitters > Theme.budgets.sanctuary.particleEmitters then
		error(`Sanctuary emitters {sanctuaryEmitters} outside 1..6`)
	end
	if arenaEmitters < 1 or arenaEmitters > Theme.budgets.arena.roomEmitters then
		error(`Arena room emitters {arenaEmitters} exceed {Theme.budgets.arena.roomEmitters}`)
	end
	equal(countClass(sanctuary, "Beam") + countClass(sanctuary, "Trail"), 0)
	equal(countClass(arena.model, "Beam") + countClass(arena.model, "Trail"), 0)
	print(`counts sanctuaryParts={sanctuaryParts} arenaParts={arenaParts} sanctuaryLights={sShadow}/{sFree} arenaLights={aShadow}/{aFree} sanctuaryEmitters={sanctuaryEmitters} arenaEmitters={arenaEmitters}`)
end)

test("hero landmarks exist and stay non-colliding", function()
	Theme.resetOptions()
	local folder = Instance.new("Folder")
	Greybox.createSanctuary(Vector3.new(0, 100, 0), folder)
	local arena = Greybox.createArena(Vector3.new(0, 100, -150), folder)
	local sanctuary = folder:FindFirstChild("Sanctuary")
	assert(partsNamed(sanctuary, "HeroTowerGate")[1], "Sanctuary Tower Gate landmark missing")
	assert(partsNamed(sanctuary, "HeroRunicHearth")[1], "Sanctuary runic hearth missing")
	assert(partsNamed(arena.model, "HeroCinderCrown")[1], "Floor 1 Cinder Crown missing")
	for _, name in { "HeroTowerGate", "HeroRunicHearth", "HeroCinderCrown" } do
		local model = if name == "HeroCinderCrown" then arena.model else sanctuary
		local part = partsNamed(model, name)[1]
		equal(part.Anchored, true, name .. " anchored")
		equal(part.CanCollide, false, name .. " collide")
		equal(part.CanQuery, false, name .. " query")
		equal(part.CanTouch, false, name .. " touch")
	end
end)

test("Stalker look adds a tiny aura, eyes and layered plates", function()
	Theme.resetOptions()
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.CFrame = CFrame.new(Vector3.new(0, 3, 0))
	root.Parent = model
	addLimbs(model, root)
	Modules.StalkerLook.apply(model, root, "AscendEnemies")
	assert(model:FindFirstChild("StalkerAura"), "tiny aura Highlight missing")
	equal(model:FindFirstChild("StalkerRim"), nil, "only one Stalker Highlight")
	assert(model:FindFirstChild("StalkerAuraShell"), "aura shell missing")
	local shellPart = model:FindFirstChild("StalkerAuraShell")
	if shellPart.Size.X > 1.5 or shellPart.Size.Z > 0.4 then
		error("aura shell must stay behind the torso and off the arms")
	end
	assert(model:FindFirstChild("LookEyeL"), "left eye missing")
	assert(model:FindFirstChild("LookEyeR"), "right eye missing")
	assert(model:FindFirstChild("LookPauldronL"), "pauldron missing")
	assert(model:FindFirstChild("LookHornL"), "horn missing")
	assert(model:FindFirstChild("LookClawL"), "claw missing")
	local aura = model:FindFirstChild("StalkerAura")
	if aura.FillTransparency < 0.9 then
		error("Stalker aura fill is too strong")
	end
	equal(model:FindFirstChild("StalkerAuraLight"), nil, "default aura PointLight")
	local shell = model:FindFirstChild("StalkerAuraShell")
	equal(shell.CanCollide, false)
	equal(shell.CanQuery, false)
	equal(shell.CanTouch, false)
	local wisp = shell:FindFirstChild("StalkerAuraWisp")
	assert(wisp, "aura wisp emitter missing")
	equal(weldParent(model:FindFirstChild("LookEyeL")).Name, "Head", "eye weld")
	equal(weldParent(model:FindFirstChild("LookCrest")).Name, "Head", "crest weld")
	equal(weldParent(model:FindFirstChild("LookPauldronL")).Name, "Torso", "pauldron weld")
	equal(weldParent(shell).Name, "Torso", "aura weld")
	equal(weldParent(model:FindFirstChild("LookClawL")).Name, "LeftArm", "claw weld")
	equal(weldParent(model:FindFirstChild("LookKneeL")).Name, "LeftLeg", "knee weld")
	equal(weldParent(model:FindFirstChild("LookChestRim")).Name, "Chest", "chest weld")
	equal(model:FindFirstChild("LookClawL"):GetAttribute("LookLimb"), "LeftArm", "claw limb tag")
	equal(model:FindFirstChild("LookKneeL"):GetAttribute("LookLimb"), "LeftLeg", "knee limb tag")
	equal(model:FindFirstChild("LookCrest"):GetAttribute("LookLimb"), "Head", "crest limb tag")
end)

test("a tell during spawn fade cancels tweens and restores target transparency", function()
	Theme.resetOptions()
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Transparency = 1
	root.CFrame = CFrame.new(Vector3.new(0, 3, 0))
	root.Parent = model
	local torso = Instance.new("Part")
	torso.Name = "Torso"
	torso.Transparency = 0
	torso.CFrame = root.CFrame
	torso.Parent = model
	addLimbs(model, root)
	Modules.StalkerLook.apply(model, root, "AscendEnemies")
	Modules.StalkerLook.playMaterialize(model)
	equal(torso.Transparency, 1, "fade starts invisible")
	Modules.StalkerLook.finishMaterialize(model)
	equal(torso.Transparency, 0, "tell restores torso opacity")
	local shell = model:FindFirstChild("StalkerAuraShell")
	equal(shell.Transparency, Theme.aura.shellTransparency, "tell restores aura shell")
end)

test("destroying a Stalker clears fade and idle tween tables", function()
	Theme.resetOptions()
	local folder = Instance.new("Folder")
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.CFrame = CFrame.new(Vector3.new(0, 3, 0))
	root.Parent = model
	model.Parent = folder
	addLimbs(model, root)
	Modules.StalkerLook.apply(model, root, "AscendEnemies")
	Modules.StalkerLook.playMaterialize(model)
	Modules.StalkerLook.startIdle(model)
	if Modules.StalkerLook.trackedCount() < 1 then
		error("expected tracked fade or idle tweens")
	end
	model:Destroy()
	equal(Modules.StalkerLook.trackedCount(), 0, "tween tables after destroy")
end)

test("spawn fade delay starts idle only when no tell cancelled it", function()
	Theme.resetOptions()
	local folder = Instance.new("Folder")
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.CFrame = CFrame.new(Vector3.new(0, 3, 0))
	root.Parent = model
	model.Parent = folder
	addLimbs(model, root)
	Modules.StalkerLook.apply(model, root, "AscendEnemies")
	Modules.StalkerLook.playMaterialize(model)
	flushDelayed()
	local shell = model:FindFirstChild("StalkerAuraShell")
	equal(shell.Transparency, Theme.aura.shellTransparency, "idle starts from visible shell")
	model:Destroy()
	equal(Modules.StalkerLook.trackedCount(), 0, "delay path cleanup")
end)

test("arena VFX pools are destroyed with the arena model", function()
	Theme.resetOptions()
	local folder = Instance.new("Folder")
	local arenas = {}
	for index = 1, 3 do
		arenas[index] = Greybox.createArena(Vector3.new(index * 120, 100, -150), folder)
	end
	for _, arena in arenas do
		arena.model:Destroy()
	end
	local leftover = 0
	for _, child in folder:GetDescendants() do
		if child.Name == "AscendVfxPool" then
			leftover += 1
		end
	end
	equal(leftover, 0, "leftover arena VFX pools")
end)

test("creating or closing arenas does not swap the shared Lighting preset", function()
	Theme.resetOptions()
	local folder = Instance.new("Folder")
	Greybox.createSanctuary(Vector3.new(0, 100, 0), folder)
	local lighting = game:GetService("Lighting")
	local clock = lighting.ClockTime
	local first = Greybox.createArena(Vector3.new(0, 100, -150), folder)
	local second = Greybox.createArena(Vector3.new(120, 100, -150), folder)
	equal(lighting.ClockTime, clock, "arena create lighting")
	first.model:Destroy()
	equal(lighting.ClockTime, clock, "arena close lighting")
	second.model:Destroy()
	equal(lighting.ClockTime, clock, "second arena close lighting")
end)

test("hooded Keeper is optional visual dressing around the same marker", function()
	Theme.resetOptions()
	Theme.setOptions({ keeperStyle = "hooded" })
	local folder = Instance.new("Folder")
	Greybox.createSanctuary(Vector3.new(0, 100, 0), folder)
	local sanctuary = folder:FindFirstChild("Sanctuary")
	local keeper = partsNamed(sanctuary, "Keeper")[1]
	equal(keeper.Size.X, 2)
	equal(keeper.Transparency, 1)
	assert(partsNamed(sanctuary, "KeeperHood")[1], "hooded Keeper figure missing")
	Theme.resetOptions()
end)

if #failures > 0 then
	error(`{count - #failures}/{count} passed\n` .. table.concat(failures, "\n"))
end
print(`{count} ART-02 world tests passed`)
