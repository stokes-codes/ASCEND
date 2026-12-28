--!strict
-- Pure reusable effect pool with generation-token guards and automatic TTL expiration.
-- Prevents runtime allocation spikes during combos and blocks stale delayed releases.

export type Handle = {
	index: number,
	generation: number,
}

export type Stats = {
	capacity: number,
	active: number,
	idle: number,
	acquiredTotal: number,
	droppedTotal: number,
	sweptTotal: number,
	closed: boolean,
}

type Slot<T> = {
	item: T,
	busy: boolean,
	generation: number,
	expiresAt: number,
}

export type Pool<T> = {
	capacity: number,
	slots: { Slot<T> },
	resetItem: (item: T) -> (),
	destroyItem: (item: T) -> (),
	activeCount: number,
	acquiredTotal: number,
	droppedTotal: number,
	sweptTotal: number,
	closed: boolean,
}

local function new<T>(
	capacity: number,
	factory: (index: number) -> T,
	resetItem: (item: T) -> (),
	destroyItem: (item: T) -> ()
): Pool<T>
	local safeCap = math.max(0, math.floor(capacity))
	local slots: { Slot<T> } = {}
	for index = 1, safeCap do
		local item = factory(index)
		resetItem(item)
		table.insert(slots, {
			item = item,
			busy = false,
			generation = 0,
			expiresAt = math.huge,
		})
	end
	return {
		capacity = safeCap,
		slots = slots,
		resetItem = resetItem,
		destroyItem = destroyItem,
		activeCount = 0,
		acquiredTotal = 0,
		droppedTotal = 0,
		sweptTotal = 0,
		closed = false,
	}
end

local function releaseSlot<T>(pool: Pool<T>, slot: Slot<T>)
	if not slot.busy then
		return
	end
	slot.busy = false
	slot.expiresAt = math.huge
	slot.generation += 1
	pool.activeCount = math.max(0, pool.activeCount - 1)
	pool.resetItem(slot.item)
end

local function sweep<T>(pool: Pool<T>, now: number): number
	if pool.closed then
		return 0
	end
	local released = 0
	for _, slot in pool.slots do
		if slot.busy and now >= slot.expiresAt then
			releaseSlot(pool, slot)
			released += 1
			pool.sweptTotal += 1
		end
	end
	return released
end

local function acquire<T>(pool: Pool<T>, now: number, ttl: number?): (T?, Handle?)
	if pool.closed then
		pool.droppedTotal += 1
		return nil, nil
	end
	-- Reclaim any expired slots first so fast combos never starve behind finished effects.
	sweep(pool, now)
	for index, slot in pool.slots do
		if not slot.busy then
			slot.busy = true
			slot.generation += 1
			local lifetime = if ttl ~= nil and ttl > 0 then ttl else math.huge
			slot.expiresAt = if lifetime == math.huge then math.huge else now + lifetime
			pool.activeCount += 1
			pool.acquiredTotal += 1
			local handle: Handle = { index = index, generation = slot.generation }
			return slot.item, handle
		end
	end
	pool.droppedTotal += 1
	return nil, nil
end

local function release<T>(pool: Pool<T>, handle: Handle?): boolean
	if pool.closed or handle == nil then
		return false
	end
	local slot: Slot<T>? = pool.slots[handle.index]
	if slot == nil or not slot.busy or slot.generation ~= handle.generation then
		return false
	end
	releaseSlot(pool, slot)
	return true
end

local function isAlive<T>(pool: Pool<T>, handle: Handle?): boolean
	if pool.closed or handle == nil then
		return false
	end
	local slot: Slot<T>? = pool.slots[handle.index]
	return slot ~= nil and slot.busy and slot.generation == handle.generation
end

local function releaseAll<T>(pool: Pool<T>): number
	local count = 0
	for _, slot in pool.slots do
		if slot.busy then
			releaseSlot(pool, slot)
			count += 1
		end
	end
	return count
end

local function destroy<T>(pool: Pool<T>)
	if pool.closed then
		return
	end
	releaseAll(pool)
	pool.closed = true
	for _, slot in pool.slots do
		pool.destroyItem(slot.item)
	end
	table.clear(pool.slots)
	pool.activeCount = 0
end

local function stats<T>(pool: Pool<T>): Stats
	local result: Stats = {
		capacity = pool.capacity,
		active = pool.activeCount,
		idle = math.max(0, #pool.slots - pool.activeCount),
		acquiredTotal = pool.acquiredTotal,
		droppedTotal = pool.droppedTotal,
		sweptTotal = pool.sweptTotal,
		closed = pool.closed,
	}
	table.freeze(result)
	return result
end

local Pool = {
	new = new,
	acquire = acquire,
	release = release,
	isAlive = isAlive,
	sweep = sweep,
	releaseAll = releaseAll,
	destroy = destroy,
	stats = stats,
}
table.freeze(Pool)
return Pool
