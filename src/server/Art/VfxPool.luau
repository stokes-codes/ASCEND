--!strict
-- Precreated combat / Stalker VFX. Hit sparks last under 0.25 s. Death is ash and a light collapse, no gore.
-- Presentation only: never applies damage, grants, or clears.

local Theme = require("./Theme")

export type Pool = {
	folder: Folder,
	size: number,
	playHitSpark: (position: Vector3) -> (),
	playDeathAsh: (position: Vector3) -> (),
	playSpawnAsh: (position: Vector3) -> (),
	aliveCount: () -> number,
}

type Slot = { part: Part, busy: boolean }

local function colorOf(rgb: Theme.Rgb): Color3
	return Color3.fromRGB(rgb.r, rgb.g, rgb.b)
end

local function makeSlot(folder: Folder): Slot
	local part = Instance.new("Part")
	part.Name = "VfxSlot"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Size = Vector3.new(0.25, 0.25, 0.25)
	part.Transparency = 1
	part.Parent = folder
	return { part = part, busy = false }
end

local function create(parent: Instance, size: number): Pool
	local folder = Instance.new("Folder")
	folder.Name = "AscendVfxPool"
	folder.Parent = parent
	local slots: { Slot } = {}
	for _ = 1, size do
		table.insert(slots, makeSlot(folder))
	end

	local function acquire(): Slot?
		for _, slot in slots do
			if not slot.busy then
				slot.busy = true
				return slot
			end
		end
		return nil
	end

	local function releaseLater(slot: Slot, lifetime: number)
		task.delay(lifetime, function()
			slot.part.Transparency = 1
			slot.busy = false
		end)
	end

	local function play(position: Vector3, color: Color3, size: Vector3, lifetime: number)
		if Theme.getOptions().reducedEffects then
			return
		end
		local slot = acquire()
		if not slot then
			return
		end
		slot.part.Color = color
		slot.part.Size = size
		slot.part.CFrame = CFrame.new(position)
		slot.part.Transparency = 0.15
		releaseLater(slot, lifetime)
	end

	return {
		folder = folder,
		size = size,
		playHitSpark = function(position: Vector3)
			play(position, colorOf(Theme.palette.ember), Vector3.new(0.35, 0.35, 0.35), Theme.hitSparkSeconds)
		end,
		playDeathAsh = function(position: Vector3)
			play(position, colorOf(Theme.palette.slateMid), Vector3.new(1.6, 0.4, 1.6), Theme.deathFadeSeconds)
		end,
		playSpawnAsh = function(position: Vector3)
			play(position + Vector3.new(0, 0.4, 0), colorOf(Theme.palette.violetAccent), Vector3.new(1.1, 1.4, 1.1), 0.35)
		end,
		aliveCount = function(): number
			local n = 0
			for _, slot in slots do
				if slot.busy then
					n += 1
				end
			end
			return n
		end,
	}
end

return table.freeze({ create = create })
