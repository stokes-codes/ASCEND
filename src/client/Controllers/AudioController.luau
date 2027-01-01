--!strict
-- Client-only audio. Listens to existing combat, UI and animation-facing state.
-- Does not send remotes, change combat timing, or decide hits, tells or rewards.
-- Volume and mute APIs are ready for U01 to surface later.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Cues = require(script.Parent.Parent.Audio.Cues)
local Layers = require(script.Parent.Parent.Audio.Layers)
local Router = require(script.Parent.Parent.Audio.Router)
local Team = require(script.Parent.Team)

local REMOTE_TIMEOUT = 60
local GUI_PREFIX = "ASCEND"
local FOLDER_NAME = "ASCENDAudio"
local FETCH_AT_ONCE = 10
local SKIP_BUTTONS: { [string]: boolean } = {
	Shade = true,
	SettingsShade = true,
	Cover = true,
	Backdrop = true,
}

export type Controller = {
	init: () -> (),
	start: () -> (),
	enterPortal: () -> (),
	-- An action the player starts. CombatController calls it, so a tap, a held button and a changed key all sound.
	act: (actionId: string) -> (),
	setMasterVolume: (value: number) -> number,
	setSfxVolume: (value: number) -> number,
	setUiVolume: (value: number) -> number,
	setAmbienceVolume: (value: number) -> number,
	setMuted: (bus: Router.Bus, muted: boolean) -> boolean,
	toggleMute: (bus: Router.Bus) -> boolean,
	getVolumes: () -> { volumes: Router.Volumes, mute: Router.Mute },
	teardown: (reason: string?) -> (),
}

type Voice = {
	sound: Sound,
	cueId: string,
	family: string,
	generation: number,
}

-- One cue played as several store sounds. It ends by the clock: a layer that did not load is left out.
type Part = { sound: Sound, layer: Layers.Layer, begun: boolean }
type Mix = {
	cueId: string,
	bus: Cues.Bus,
	family: string,
	generation: number,
	startedAt: number,
	span: number,
	-- The same small pitch change for every layer, or they would drift apart.
	shift: number,
	parts: { Part },
}

local AudioController = {}

function AudioController.new(): Controller
	local state = Router.new()
	local folder: Folder? = nil
	local voices: { Voice } = {}
	local idle: { [string]: { Sound } } = {}
	local mixes: { Mix } = {}
	-- Fetched store sounds that wait for their next use. They outlive a respawn.
	local clips: { [string]: { Sound } } = {}
	local ready: { [string]: boolean } = {}
	-- The further layers of a looped bed, beside its first one in ambientSounds.
	local bedLayers: { [string]: { { sound: Sound, gain: number } } } = {}
	local ambientSounds: { [string]: Sound } = {}
	local connections: { RBXScriptConnection } = {}
	-- With their listeners. A button that is destroyed takes them along.
	local boundButtons: { [GuiButton]: { RBXScriptConnection } } = {}
	local boundPanels: { [GuiObject]: boolean } = {}
	local fade: { fromId: string?, toId: string?, startedAt: number }? = nil
	local started = false
	local closed = false
	local currentCharacter: Model? = nil

	local function track(connection: RBXScriptConnection)
		table.insert(connections, connection)
	end

	local function getFolder(): Folder
		local current = folder
		if current and current.Parent then
			return current
		end
		local created = Instance.new("Folder")
		created.Name = FOLDER_NAME
		created.Parent = SoundService
		folder = created
		return created
	end

	local function destroySound(sound: Sound)
		pcall(function()
			sound:Stop()
		end)
		sound:Destroy()
	end

	local function stopVoices()
		for _, voice in voices do
			destroySound(voice.sound)
		end
		table.clear(voices)
		for _, list in idle do
			for _, sound in list do
				destroySound(sound)
			end
		end
		table.clear(idle)
	end

	local function takeClip(assetId: string): Sound
		local bucket = clips[assetId]
		if bucket ~= nil and #bucket > 0 then
			return table.remove(bucket) :: Sound
		end
		local sound = Instance.new("Sound")
		sound.Name = "Layer"
		sound.SoundId = assetId
		sound.Volume = 0
		sound.Parent = getFolder()
		return sound
	end

	local function keepClip(sound: Sound)
		local bucket = clips[sound.SoundId]
		if bucket == nil then
			bucket = {}
			clips[sound.SoundId] = bucket
		end
		table.insert(bucket, sound)
	end

	local function endMix(mix: Mix)
		for _, entry in mix.parts do
			local sound = entry.sound
			pcall(function()
				sound:Stop()
			end)
			sound.Volume = 0
			keepClip(sound)
		end
	end

	local function stopMixes()
		for _, mix in mixes do
			endMix(mix)
		end
		table.clear(mixes)
	end

	-- Starts each layer in its turn and moves its level. Once per frame, and at once for a new mix.
	local function stepMix(mix: Mix, now: number)
		local since = now - mix.startedAt
		local volume = Router.busVolume(state, mix.bus)
		for _, entry in mix.parts do
			local layer, sound = entry.layer, entry.sound
			if not entry.begun and since >= layer.delay then
				entry.begun = true
				if sound.IsLoaded or ready[layer.assetId] then
					sound.PlaybackSpeed = layer.speed * mix.shift
					sound.TimePosition = layer.from
					pcall(function()
						sound:Play()
					end)
				end
			end
			sound.Volume = volume * layer.gain * Layers.level(layer, since)
			if sound.IsPlaying and since >= layer.delay + layer.length then
				sound:Stop()
			end
		end
	end

	local function stepMixes()
		local now = os.clock()
		for index = #mixes, 1, -1 do
			local mix = mixes[index]
			if now - mix.startedAt >= mix.span then
				table.remove(mixes, index)
				endMix(mix)
				Router.route(state, { kind = "VoiceEnded", cueId = mix.cueId, family = mix.family, generation = mix.generation }, now)
			else
				stepMix(mix, now)
			end
		end
	end

	local function playMix(play: Router.Play, layers: { Layers.Layer })
		local unit = if play.pitchJitter > 0 then (math.random() * 2 - 1) else 0
		local cue = Cues.get(play.cueId)
		local mix: Mix = {
			cueId = play.cueId,
			bus = play.bus,
			family = play.family,
			generation = play.generation,
			startedAt = os.clock(),
			span = Layers.span(play.cueId),
			shift = if cue then Cues.playbackRate(cue, unit) / Cues.playbackRate(cue, 0) else 1,
			parts = {},
		}
		for _, layer in layers do
			table.insert(mix.parts, { sound = takeClip(layer.assetId), layer = layer, begun = false })
		end
		table.insert(mixes, mix)
		stepMix(mix, mix.startedAt)
	end

	-- A sound that is fetched when it is needed comes too late, so all of them are fetched behind the loading screen.
	local function fetchClips()
		task.spawn(function()
			local wanted = Layers.clips()
			for first = 1, #wanted, FETCH_AT_ONCE do
				local batch: { Sound } = {}
				for index = first, math.min(first + FETCH_AT_ONCE - 1, #wanted) do
					table.insert(batch, takeClip(wanted[index]))
				end
				pcall(function()
					ContentProvider:PreloadAsync(batch)
				end)
				if closed then
					for _, sound in batch do
						destroySound(sound)
					end
					return
				end
				for _, sound in batch do
					ready[sound.SoundId] = sound.IsLoaded
					keepClip(sound)
				end
			end
		end)
	end

	local function stopAmbient()
		for _, sound in ambientSounds do
			destroySound(sound)
		end
		for _, layers in bedLayers do
			for _, entry in layers do
				destroySound(entry.sound)
			end
		end
		table.clear(bedLayers)
		table.clear(ambientSounds)
		fade = nil
	end

	local function cleanupInstances(forGood: boolean)
		stopVoices()
		stopMixes()
		stopAmbient()
		if not forGood then
			return
		end
		table.clear(clips)
		table.clear(ready)
		local current = folder
		folder = nil
		if current then
			current:Destroy()
		end
	end

	local function furtherLayers(cueId: string): { { sound: Sound, gain: number } }
		local layers = bedLayers[cueId]
		if layers ~= nil then
			return layers
		end
		return {}
	end

	-- weight: 0 to 1, how far a bed is faded in.
	local function setBedVolume(cueId: string, sound: Sound, weight: number)
		local layers = Layers.get(cueId)
		local cue = Cues.get(cueId)
		if layers == nil or cue == nil then
			sound.Volume = Router.effectiveVolume(state, cueId) * weight
			return
		end
		local volume = Router.busVolume(state, cue.bus) * weight
		sound.Volume = volume * layers[1].gain
		for _, entry in furtherLayers(cueId) do
			entry.sound.Volume = volume * entry.gain
		end
	end

	local function playBed(cueId: string, sound: Sound)
		pcall(function()
			sound:Play()
			for _, entry in furtherLayers(cueId) do
				entry.sound:Play()
			end
		end)
	end

	local function applyVolumes()
		for _, voice in voices do
			local cue = Cues.get(voice.cueId)
			if cue then
				voice.sound.Volume = Router.effectiveVolume(state, voice.cueId)
			end
		end
		-- A crossfade sets its own two beds every frame, muted or not.
		if fade == nil then
			for cueId, sound in ambientSounds do
				setBedVolume(cueId, sound, 1)
			end
		end
	end

	local function recycle(voice: Voice)
		Router.route(state, { kind = "VoiceEnded", cueId = voice.cueId, family = voice.family, generation = voice.generation }, os.clock())
		local sound = voice.sound
		pcall(function()
			sound:Stop()
		end)
		sound.Volume = 0
		local bucket = idle[voice.cueId]
		if bucket == nil then
			bucket = {}
			idle[voice.cueId] = bucket
		end
		table.insert(bucket, sound)
	end

	local function takeSound(cueId: string): Sound
		local bucket = idle[cueId]
		if bucket ~= nil and #bucket > 0 then
			return table.remove(bucket) :: Sound
		end
		local sound = Instance.new("Sound")
		sound.Name = cueId
		sound.Parent = getFolder()
		return sound
	end

	local function playCue(play: Router.Play)
		if closed or not Cues.assetPlayable(play.assetId) then
			Router.route(state, { kind = "LoadFailed", cueId = play.cueId, family = play.family }, os.clock())
			return
		end
		local layers = Layers.get(play.cueId)
		if layers ~= nil then
			playMix(play, layers)
			return
		end
		local sound = takeSound(play.cueId)
		local cue = Cues.get(play.cueId)
		sound.SoundId = play.assetId
		sound.Looped = play.looped
		sound.Volume = play.volume
		-- Runtime jitter is cosmetic. Headless tests pass a fixed unit into Cues.playbackRate.
		local unit = if play.pitchJitter > 0 then (math.random() * 2 - 1) else 0
		sound.PlaybackSpeed = if cue then Cues.playbackRate(cue, unit) else play.playbackSpeed
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		local ok = pcall(function()
			sound:Play()
		end)
		if not ok then
			Router.route(state, { kind = "LoadFailed", cueId = play.cueId, family = play.family }, os.clock())
			sound.Volume = 0
			local bucket = idle[play.cueId]
			if bucket == nil then
				bucket = {}
				idle[play.cueId] = bucket
			end
			table.insert(bucket, sound)
			return
		end
		local voice: Voice = { sound = sound, cueId = play.cueId, family = play.family, generation = play.generation }
		table.insert(voices, voice)
		task.delay(0.05, function()
			if sound.Parent == nil then
				return
			end
			-- Unloadable IDs never start. Recycle instead of leaving a stuck voice.
			if not sound.IsPlaying and not sound.IsLoaded and sound.TimeLength == 0 then
				for index, current in voices do
					if current == voice then
						table.remove(voices, index)
						recycle(voice)
						Router.route(state, { kind = "LoadFailed", cueId = play.cueId, family = play.family }, os.clock())
						return
					end
				end
			end
		end)
		sound.Ended:Once(function()
			for index, current in voices do
				if current == voice then
					table.remove(voices, index)
					recycle(voice)
					return
				end
			end
		end)
	end

	local function ensureAmbient(cueId: string): Sound?
		local existing = ambientSounds[cueId]
		if existing and existing.Parent then
			return existing
		end
		local cue = Cues.get(cueId)
		if cue == nil then
			return nil
		end
		local sound = Instance.new("Sound")
		sound.Name = cueId
		sound.Looped = true
		sound.Volume = 0
		sound.PlaybackSpeed = Cues.playbackRate(cue, 0)
		if Cues.assetPlayable(cue.assetId) then
			sound.SoundId = cue.assetId
		end
		sound.Parent = getFolder()
		ambientSounds[cueId] = sound
		local layers = Layers.get(cueId)
		if layers ~= nil then
			sound.SoundId = layers[1].assetId
			sound.PlaybackSpeed = layers[1].speed
			local further = {}
			for index = 2, #layers do
				local layer = layers[index]
				local other = Instance.new("Sound")
				other.Name = cueId
				other.Looped = true
				other.Volume = 0
				other.SoundId = layer.assetId
				other.PlaybackSpeed = layer.speed
				other.Parent = getFolder()
				table.insert(further, { sound = other, gain = layer.gain })
			end
			bedLayers[cueId] = further
		end
		return sound
	end

	local function startAmbient(ambient: Router.AmbientId)
		local nextCue = Router.ambientCue(ambient)
		local previous = fade and fade.toId or nil
		if previous == nil then
			for cueId, sound in ambientSounds do
				if sound.IsPlaying then
					previous = cueId
					break
				end
			end
		end
		if nextCue == previous then
			local sound = if nextCue then ensureAmbient(nextCue) else nil
			if sound and Cues.assetPlayable(sound.SoundId) and not sound.IsPlaying then
				playBed(nextCue :: string, sound)
			end
			applyVolumes()
			return
		end
		if nextCue then
			ensureAmbient(nextCue)
		end
		fade = { fromId = previous, toId = nextCue, startedAt = os.clock() }
		local incoming = if nextCue then ambientSounds[nextCue] else nil
		if incoming and Cues.assetPlayable(incoming.SoundId) and not incoming.IsPlaying then
			playBed(nextCue :: string, incoming)
		end
	end

	local function stepFade()
		local current = fade
		if current == nil then
			applyVolumes()
			return
		end
		local fromWeight, toWeight = Router.crossfade(os.clock() - current.startedAt, Router.CROSSFADE_SECONDS)
		local fromSound = if current.fromId then ambientSounds[current.fromId] else nil
		local toSound = if current.toId then ambientSounds[current.toId] else nil
		if fromSound then
			setBedVolume(current.fromId :: string, fromSound, fromWeight)
		end
		if toSound then
			setBedVolume(current.toId :: string, toSound, toWeight)
		end
		if toWeight >= 1 then
			if fromSound then
				pcall(function()
					fromSound:Stop()
					for _, entry in furtherLayers(current.fromId :: string) do
						entry.sound:Stop()
					end
				end)
				setBedVolume(current.fromId :: string, fromSound, 0)
			end
			fade = nil
		end
	end

	local function dispatch(event: any)
		if closed then
			return
		end
		if event.unit == nil then
			event.unit = math.random()
		end
		local result = Router.route(state, event, os.clock())
		if result.cleanup then
			cleanupInstances(state.closed)
			if state.closed then
				closed = true
				return
			end
			-- Respawn and arena teardown keep the client alive, so rebuild the bed.
			startAmbient(result.ambient)
			return
		end
		for _, play in result.plays do
			playCue(play)
		end
		for _, pending in result.pending do
			local cueId = pending.cueId
			local delaySeconds = pending.delay
			local generation = result.generation
			task.delay(delaySeconds, function()
				if closed or state.generation ~= generation then
					return
				end
				dispatch({ kind = "Attack", cueId = cueId, generation = generation })
			end)
		end
		if result.ambientChanged or event.kind == "Run" then
			startAmbient(result.ambient)
		end
		applyVolumes()
	end

	local function act(id: string)
		-- Keep the real action id so Router can pick the power's own skill cue.
		dispatch({ kind = "LocalAction", actionId = id })
	end

	local function bindButton(button: GuiButton)
		if boundButtons[button] then
			return
		end
		boundButtons[button] = {
			button.MouseEnter:Connect(function()
				dispatch({ kind = "Ui", action = "hover" })
			end),
			button.SelectionGained:Connect(function()
				dispatch({ kind = "Ui", action = "hover" })
			end),
			button.Activated:Connect(function()
				dispatch({ kind = "Ui", action = "click" })
			end),
			button.Destroying:Connect(function()
				boundButtons[button] = nil
			end),
		}
	end

	local function bindPanel(panel: GuiObject)
		if boundPanels[panel] then
			return
		end
		boundPanels[panel] = true
		local wasVisible = panel.Visible
		track(panel:GetPropertyChangedSignal("Visible"):Connect(function()
			if wasVisible and not panel.Visible then
				dispatch({ kind = "Ui", action = "close" })
			end
			wasVisible = panel.Visible
		end))
	end

	local function watchGui(gui: Instance)
		if not gui:IsA("ScreenGui") or string.sub(gui.Name, 1, #GUI_PREFIX) ~= GUI_PREFIX then
			return
		end
		for _, descendant in gui:GetDescendants() do
			if descendant:IsA("GuiButton") and not SKIP_BUTTONS[descendant.Name] then
				bindButton(descendant)
			elseif descendant:IsA("GuiObject") and (descendant.Name == "Result" or descendant.Name == "Sanctuary") then
				bindPanel(descendant)
			end
		end
		track(gui.DescendantAdded:Connect(function(descendant)
			if descendant:IsA("GuiButton") and not SKIP_BUTTONS[descendant.Name] then
				bindButton(descendant)
			elseif descendant:IsA("GuiObject") and (descendant.Name == "Result" or descendant.Name == "Sanctuary") then
				bindPanel(descendant)
			end
		end))
	end

	local function withRemote(name: string, handle: (RemoteEvent) -> ())
		task.spawn(function()
			while not closed do
				local ascend = ReplicatedStorage:WaitForChild("ASCEND", REMOTE_TIMEOUT)
				local network = ascend and ascend:WaitForChild("Network", REMOTE_TIMEOUT)
				local event = network and network:WaitForChild(name, REMOTE_TIMEOUT)
				if event and event:IsA("RemoteEvent") then
					handle(event)
					return
				end
				task.wait(5)
			end
		end)
	end

	local function init()
		getFolder()
		startAmbient(state.ambient)
	end

	local function start()
		if started then
			return
		end
		started = true
		local player = Players.LocalPlayer
		withRemote("StateChanged", function(event)
			track(event.OnClientEvent:Connect(function(snapshot: any)
				dispatch({ kind = "State", snapshot = snapshot })
			end))
		end)
		withRemote("RunChanged", function(event)
			track(event.OnClientEvent:Connect(function(snapshot: any)
				dispatch({ kind = "Run", snapshot = snapshot, isGone = Team.isGone })
			end))
		end)
		withRemote("CombatTell", function(event)
			track(event.OnClientEvent:Connect(function(snapshot: any)
				dispatch({ kind = "Tell", snapshot = snapshot })
			end))
		end)

		local function attachGui(playerGui: Instance)
			for _, child in playerGui:GetChildren() do
				watchGui(child)
			end
			track(playerGui.ChildAdded:Connect(watchGui))
		end
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		if playerGui then
			attachGui(playerGui)
		else
			-- start() must not yield; Lifecycle rejects a yielding callback.
			task.spawn(function()
				local waited = player:WaitForChild("PlayerGui", 10)
				if waited and not closed then
					attachGui(waited)
				end
			end)
		end

		-- Wave gaps can empty Enemies while Floor 1 is still live. Teardown waits until
		-- Workspace removes the folder, the player leaves, or the character respawns.
		track(Workspace.ChildRemoved:Connect(function(child)
			if child.Name == "Enemies" then
				dispatch({ kind = "ArenaTeardown" })
			end
		end))

		currentCharacter = player.Character
		track(player.CharacterAdded:Connect(function(character: Model)
			if currentCharacter ~= nil and character ~= currentCharacter then
				dispatch({ kind = "CharacterRespawn" })
			end
			currentCharacter = character
			startAmbient(state.ambient)
		end))
		track(Players.PlayerRemoving:Connect(function(leaving)
			if leaving == player then
				dispatch({ kind = "PlayerLeave" })
			end
		end))
		track(RunService.Heartbeat:Connect(stepFade))
		track(RunService.Heartbeat:Connect(stepMixes))
		fetchClips()
		startAmbient(state.ambient)
	end

	local controller: Controller = {
		init = init,
		start = start,
		act = act,
		enterPortal = function()
			dispatch({ kind = "Portal" })
		end,
		setMasterVolume = function(value: number): number
			local nextValue = Router.setVolume(state, "master", value)
			applyVolumes()
			return nextValue
		end,
		setSfxVolume = function(value: number): number
			local nextValue = Router.setVolume(state, "sfx", value)
			applyVolumes()
			return nextValue
		end,
		setUiVolume = function(value: number): number
			local nextValue = Router.setVolume(state, "ui", value)
			applyVolumes()
			return nextValue
		end,
		setAmbienceVolume = function(value: number): number
			local nextValue = Router.setVolume(state, "ambience", value)
			applyVolumes()
			return nextValue
		end,
		setMuted = function(bus: Router.Bus, muted: boolean): boolean
			local flag = Router.setMuted(state, bus, muted)
			applyVolumes()
			return flag
		end,
		toggleMute = function(bus: Router.Bus): boolean
			local flag = Router.toggleMute(state, bus)
			applyVolumes()
			return flag
		end,
		getVolumes = function()
			return Router.snapshotVolumes(state)
		end,
		teardown = function(reason: string?)
			dispatch({ kind = reason or "PlayerLeave" })
			for _, connection in connections do
				connection:Disconnect()
			end
			table.clear(connections)
			for _, listeners in boundButtons do
				for _, listener in listeners do
					listener:Disconnect()
				end
			end
			table.clear(boundButtons)
			cleanupInstances(true)
			closed = true
		end,
	}
	return controller
end

return table.freeze(AudioController)
