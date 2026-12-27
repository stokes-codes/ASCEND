--!strict
-- Finds the seven Stalker limbs by part name and writes only Weld.C1.
-- The server keeps Weld.C0 for tell poses.
local StalkerMotion = require("./StalkerMotion")

export type Limb = { part: any, weld: any }
export type Compose = (StalkerMotion.Offset) -> any

local function collect(model: any): { [string]: Limb }
	local limbs: { [string]: Limb } = {}
	if not model or type(model.FindFirstChild) ~= "function" then
		return limbs
	end
	local findChild = model.FindFirstChild :: (any, string) -> any
	for _, name in StalkerMotion.limbNames() do
		local part = findChild(model, name)
		if part then
			local weld = nil
			if type(part.FindFirstChildOfClass) == "function" then
				local findClass = part.FindFirstChildOfClass :: (any, string) -> any
				weld = findClass(part, "Weld")
			end
			if not weld and type(part.FindFirstChild) == "function" then
				local findPartChild = part.FindFirstChild :: (any, string) -> any
				weld = findPartChild(part, "Weld")
			end
			if weld then
				limbs[name] = { part = part, weld = weld }
			end
		end
	end
	return limbs
end

local function count(limbs: { [string]: Limb }): number
	local total = 0
	for _ in limbs do
		total += 1
	end
	return total
end

local function apply(limbs: { [string]: Limb }, offsets: { [string]: StalkerMotion.Offset }, compose: Compose)
	for name, limb in limbs do
		local offset = offsets[name]
		local weld = limb.weld
		if offset and weld then
			-- C0 stays with the server pose. Only C1 carries the added motion.
			weld.C1 = compose(offset)
		end
	end
end

local function reset(limbs: { [string]: Limb }, compose: Compose)
	local rest = StalkerMotion.identity()
	for _, limb in limbs do
		if limb.weld then
			limb.weld.C1 = compose(rest)
		end
	end
end

return table.freeze({
	collect = collect,
	count = count,
	apply = apply,
	reset = reset,
})
