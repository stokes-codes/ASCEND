--!strict
-- Client-only audio. Listens to existing combat, UI and animation-facing state.
-- Does not send remotes, change combat timing, or decide hits, tells or rewards.
-- Volume and mute APIs are ready for U01 to surface later.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Cues = require(script.Parent.Parent.Audio.Cues)
local Router = require(script.Parent.Parent.Audio.Router)

local REMOTE_TIMEOUT = 60
local GUI_NAME = "ASCENDSlice0"
local FOLDER_NAME = "ASCENDAudio"

local KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.ButtonR2] = "Basic",
	[Enum.KeyCode.ButtonB] = "Dodge",
	[Enum.KeyCode.F] = "Parry",
	[Enum.KeyCode.ButtonX] = "Parry",
	[Enum.KeyCode.Q] = "Block",
	[Enum.KeyCode.ButtonL1] = "Block",
	[Enum.KeyCode.E] = "Skill1",
	[Enum.KeyCode.ButtonY] = "Skill1",
}

export type Controller = {
	init: () -> (),
	start: () -> (),
	setMasterVolume: (value: number) -> number,
	setSfxVolume: (value: number) -> number,
	setUiVolume: (value: number) -> number,
	setAmbienceVolume: (value: number) -> number,
	setMuted: (bus: Router.Bus, muted: boolean) -> boolean,
	toggleMute: (bus: Router.Bus) -> boolean,
	getVolumes: () -> { volumes: Router.Volumes, mute: Router.Mute },
	setPreset: (name: string) -> boolean,
	getPreset: () -> string,
	teardown: (reason: string?) -> (),
}

type Voice = {
	sound: Sound,
	cueId: string,
	generation: number,
}

local AudioController = {}

function AudioController.new(): Controller
	local state = Router.new()
	local folder: Folder? = nil
	local voices: { Voice } = {}
	local idle: { [string]: { Sound } } = {}
	local ambientSounds: { [string]: Sound } = {}
	local connections: { RBXScriptConnection } = {}
	local boundButtons: { [GuiButton]: boolean } = {}
	local boundPanels: { [GuiObject]: boolean } = {}
	local fighting = false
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

	local function stopAmbient()
		for _, sound in ambientSounds do
			destroySound(sound)
		end
		table.clear(ambientSounds)
		fade = nil
	end

	local function cleanupInstances()
		stopVoices()
		stopAmbient()
		local current = folder
		folder = nil
		if current then
			current:Destroy()
		end
	end

	local function applyVolumes()
		local snap = Router.snapshotVolumes(state)
		for _, voice in voices do
			local cue = Cues.get(voice.cueId)
			if cue then
				voice.sound.Volume = Router.effectiveVolume(state, voice.cueId)
			end
		end
		for cueId, sound in ambientSounds do
			sound.Volume = Router.effectiveVolume(state, cueId)
		end
		-- Keep master mute silent even if a bed is mid-crossfade.
		if snap.mute.master or snap.mute.ambience or snap.volumes.master <= 0 or snap.volumes.ambience <= 0 then
			for _, sound in ambientSounds do
				sound.Volume = 0
			end
		end
	end

	local function recycle(voice: Voice)
		Router.route(state, { kind = "VoiceEnded", cueId = voice.cueId, generation = voice.generation }, os.clock())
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
			Router.route(state, { kind = "LoadFailed", cueId = play.cueId }, os.clock())
			return
		end
		local sound = takeSound(play.cueId)
		local cue = Cues.get(play.cueId)
		sound.SoundId = play.assetId
		sound.Looped = play.looped
		sound.Volume = play.volume
		-- Router already chose a bounded PlaybackSpeed, including reduced-repetition cycling.
		sound.PlaybackSpeed = if type(play.playbackSpeed) == "number" and play.playbackSpeed == play.playbackSpeed
			then play.playbackSpeed
			elseif cue then Cues.playbackRate(cue, 0)
			else 1
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		local ok = pcall(function()
			sound:Play()
		end)
		if not ok then
			Router.route(state, { kind = "LoadFailed", cueId = play.cueId }, os.clock())
			sound.Volume = 0
			local bucket = idle[play.cueId]
			if bucket == nil then
				bucket = {}
				idle[play.cueId] = bucket
			end
			table.insert(bucket, sound)
			return
		end
		local voice: Voice = { sound = sound, cueId = play.cueId, generation = play.generation }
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
						Router.route(state, { kind = "LoadFailed", cueId = play.cueId }, os.clock())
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
				pcall(function()
					sound:Play()
				end)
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
			pcall(function()
				incoming:Play()
			end)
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
			fromSound.Volume = Router.effectiveVolume(state, current.fromId :: string) * fromWeight
		end
		if toSound then
			toSound.Volume = Router.effectiveVolume(state, current.toId :: string) * toWeight
		end
		if toWeight >= 1 then
			if fromSound then
				pcall(function()
					fromSound:Stop()
				end)
				fromSound.Volume = 0
			end
			fade = nil
		end
	end

	local function dispatch(event: any)
		if closed then
			return
		end
		local result = Router.route(state, event, os.clock())
		fighting = state.fighting
		if result.cleanup then
			cleanupInstances()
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
		if result.ambientChanged or event.kind == "Run" then
			startAmbient(result.ambient)
		end
		applyVolumes()
	end

	local function bindButton(button: GuiButton)
		if boundButtons[button] then
			return
		end
		boundButtons[button] = true
		track(button.MouseEnter:Connect(function()
			dispatch({ kind = "Ui", action = "hover" })
		end))
		track(button.SelectionGained:Connect(function()
			dispatch({ kind = "Ui", action = "hover" })
		end))
		track(button.Activated:Connect(function()
			dispatch({ kind = "Ui", action = "click" })
		end))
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
		if not gui:IsA("ScreenGui") or gui.Name ~= GUI_NAME then
			return
		end
		for _, descendant in gui:GetDescendants() do
			if descendant:IsA("GuiButton") then
				bindButton(descendant)
			elseif descendant:IsA("GuiObject") and (descendant.Name == "Result" or descendant.Name == "Sanctuary") then
				bindPanel(descendant)
			end
		end
		track(gui.DescendantAdded:Connect(function(descendant)
			if descendant:IsA("GuiButton") then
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
				dispatch({ kind = "Run", snapshot = snapshot })
			end))
		end)
		withRemote("CombatTell", function(event)
			track(event.OnClientEvent:Connect(function(snapshot: any)
				dispatch({ kind = "Tell", snapshot = snapshot })
			end))
		end)

		track(UserInputService.InputBegan:Connect(function(input, processed)
			if processed or not fighting or UserInputService:GetFocusedTextBox() then
				return
			end
			local actionId = if input.UserInputType == Enum.UserInputType.MouseButton1 then "Basic" else KEYS[input.KeyCode]
			if actionId then
				dispatch({ kind = "LocalAction", actionId = actionId })
			end
		end))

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
			local previous = currentCharacter
			if previous ~= nil then
				local existing: Model = previous
				if character ~= existing then
					dispatch({ kind = "CharacterRespawn" })
				end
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
		startAmbient(state.ambient)
	end

	local controller: Controller = {
		init = init,
		start = start,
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
		setPreset = function(name: string): boolean
			local applied = Router.applyPreset(state, name)
			if applied then
				applyVolumes()
			end
			return applied
		end,
		getPreset = function(): string
			return Router.currentPreset(state)
		end,
		teardown = function(reason: string?)
			dispatch({ kind = reason or "PlayerLeave" })
			for _, connection in connections do
				connection:Disconnect()
			end
			table.clear(connections)
			cleanupInstances()
			closed = true
		end,
	}
	return controller
end

return table.freeze(AudioController)
