--!strict
-- What is solid in the Bastion, as the artist's list has it (assets/blender/lobby_c/lobby_collisions.json of ART-12C), and
-- a little more where a model is wider than its box. Studs from the middle of the floor. The models cover them.
export type Block = { name: string, at: { number }, size: { number } }

local blocks: { Block } = {
	-- The gatehouse of the campaign.
	{ name = "GateWall", at = { -46.5, 11, -28 }, size = { 3, 22, 12 } },
	{ name = "GateWall", at = { -33.5, 11, -28 }, size = { 3, 22, 12 } },
	{ name = "GateWall", at = { -40, 11, -33 }, size = { 16, 22, 2 } },
	{ name = "GateWall", at = { -40, 18, -23 }, size = { 10, 8, 2 } },
	{ name = "GateWall", at = { -48.4, 13, -28 }, size = { 4.4, 26, 12 } },
	{ name = "GateWall", at = { -31.6, 13, -28 }, size = { 4.4, 26, 12 } },
	-- The observatory of Limitless. Its dome is round, and wider than the gate.
	{ name = "GateWall", at = { 33.5, 11, -28 }, size = { 3, 22, 12 } },
	{ name = "GateWall", at = { 46.5, 11, -28 }, size = { 3, 22, 12 } },
	{ name = "GateWall", at = { 40, 11, -33 }, size = { 16, 22, 2 } },
	{ name = "GateWall", at = { 40, 18, -23 }, size = { 10, 8, 2 } },
	{ name = "GateWall", at = { 31, 6, -28 }, size = { 2.4, 12, 9 } },
	{ name = "GateWall", at = { 49, 6, -28 }, size = { 2.4, 12, 9 } },
	{ name = "GateWall", at = { 40, 6, -36 }, size = { 11, 12, 4 } },
	-- The shop's stall. It opens to the south.
	{ name = "ShopWall", at = { -52, 4.2, 20.5 }, size = { 11.2, 8, 0.5 } },
	{ name = "ShopWall", at = { -57.4, 4.2, 24 }, size = { 0.5, 8, 7.2 } },
	{ name = "ShopWall", at = { -52, 1.3, 26.4 }, size = { 10, 1.8, 1.6 } },
	{ name = "Board", at = { -24, 1.8, -4 }, size = { 2.6, 3.6, 1.6 } },
	{ name = "Board", at = { 24, 2.4, -4 }, size = { 2.6, 4.8, 1.4 } },
	{ name = "BellPost", at = { 8.8, 4.8, 8 }, size = { 1.6, 9.6, 1.6 } },
	{ name = "BellPost", at = { 15.2, 4.8, 8 }, size = { 1.6, 9.6, 1.6 } },
}
-- Round the training ground.
local RING, POSTS = 7.4, 8
for index = 0, POSTS - 1 do
	local angle = index * 2 * math.pi / POSTS
	table.insert(blocks, { name = "RingPost", at = { 48 + math.cos(angle) * RING, 1.5, 24 + math.sin(angle) * RING }, size = { 0.4, 3, 0.4 } })
end

return table.freeze(blocks)
