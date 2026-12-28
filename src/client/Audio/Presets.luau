--!strict
-- Named client mix presets. Values use the existing master / sfx / ui / ambience
-- bus model. These are starting points for Studio audition, not measured mixes.

export type Volumes = { master: number, sfx: number, ui: number, ambience: number }
export type Preset = {
	id: string,
	volumes: Volumes,
	note: string,
}

local function volumes(master: number, sfx: number, ui: number, ambience: number): Volumes
	return {
		master = master,
		sfx = sfx,
		ui = ui,
		ambience = ambience,
	}
end

local LIST: { Preset } = {
	{
		id = "Default",
		volumes = volumes(1, 1, 0.85, 0.7),
		note = "Matches the original AudioController bus defaults.",
	},
	{
		id = "CombatFocus",
		volumes = volumes(1, 1, 0.7, 0.35),
		note = "Keeps swings, tells and impacts forward; pulls the bed down.",
	},
	{
		id = "LowAmbience",
		volumes = volumes(1, 0.9, 0.85, 0.25),
		note = "Lowers Sanctuary / Floor 1 beds for quieter listening.",
	},
	{
		id = "CutsceneDuck",
		volumes = volumes(1, 0.35, 0.9, 0.2),
		note = "Ducks combat and ambience so a future cutscene or Keeper line can sit on top.",
	},
}

local BY_ID: { [string]: Preset } = {}
local IDS: { string } = {}
for _, entry in LIST do
	BY_ID[entry.id] = entry
	table.insert(IDS, entry.id)
end
table.freeze(LIST)
table.freeze(BY_ID)
table.freeze(IDS)

local DEFAULT_ID = "Default"

local function get(id: string): Preset?
	return BY_ID[id]
end

local function ids(): { string }
	return IDS
end

local function defaultId(): string
	return DEFAULT_ID
end

local function copyVolumes(source: Volumes): Volumes
	return volumes(source.master, source.sfx, source.ui, source.ambience)
end

return table.freeze({
	get = get,
	ids = ids,
	defaultId = defaultId,
	copyVolumes = copyVolumes,
	list = LIST,
})
