--!strict
-- Client copy of the Stalker Pose attribute names. The server writes the attribute;
-- this module only accepts the known presentation strings.
local KNOWN: { [string]: boolean } = {
	spawn = true,
	idle = true,
	chase = true,
	windup = true,
	attack = true,
	hit = true,
	death = true,
}

local function read(value: any): string
	if type(value) == "string" and KNOWN[value] then
		return value
	end
	return "idle"
end

return table.freeze({ read = read })
