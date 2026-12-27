--!strict
-- Logical Sound voice pool. Counts live voices so tests can prove one-shots reuse
-- slots and teardown releases every voice. No Roblox Instances.

export type Pool = {
	live: { [string]: number },
	created: number,
	released: number,
	destroyed: number,
	generation: number,
}

local function new(): Pool
	return {
		live = {},
		created = 0,
		released = 0,
		destroyed = 0,
		generation = 1,
	}
end

local function liveCount(pool: Pool, cueId: string?): number
	if cueId ~= nil then
		return pool.live[cueId] or 0
	end
	local total = 0
	for _, count in pool.live do
		total += count
	end
	return total
end

-- Reserve a voice. Returns false when the cue is already at maxVoices.
local function acquire(pool: Pool, cueId: string, maxVoices: number): boolean
	if type(cueId) ~= "string" or cueId == "" then
		return false
	end
	local cap = if type(maxVoices) == "number" and maxVoices > 0 then math.floor(maxVoices) else 1
	local current = pool.live[cueId] or 0
	if current >= cap then
		return false
	end
	pool.live[cueId] = current + 1
	pool.created += 1
	return true
end

local function release(pool: Pool, cueId: string): boolean
	local current = pool.live[cueId] or 0
	if current <= 0 then
		return false
	end
	if current == 1 then
		pool.live[cueId] = nil
	else
		pool.live[cueId] = current - 1
	end
	pool.released += 1
	return true
end

-- Drop every live voice. Safe to call twice. Generation bumps so stale Ended
-- callbacks from a previous arena cannot resurrect a released slot.
local function teardown(pool: Pool): number
	local dropped = liveCount(pool)
	table.clear(pool.live)
	pool.destroyed += dropped
	pool.generation += 1
	return dropped
end

return table.freeze({
	new = new,
	liveCount = liveCount,
	acquire = acquire,
	release = release,
	teardown = teardown,
})
