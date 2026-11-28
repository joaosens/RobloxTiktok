local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

export type SoundSpec = {
	category: "Ambient" | "SFX" | "Memes",
	file: string,
	assetId: string,
	volume: number,
	looped: boolean?,
	pitch: number?,
	fallbackId: string?,
}

export type GiftSoundContext = {
	modelName: string,
	alignment: string,
	donor: string?,
	currentBlock: number?,
	cycle: number?,
	pos: Vector3?,
}

local SoundManager = {}

local AUDIO = GameConfig.AUDIO
local COOLDOWNS = AUDIO.COOLDOWNS
local THRESHOLDS = AUDIO.THRESHOLDS
local SOUND_REGISTRY: { [string]: SoundSpec } = AUDIO.SOUNDS
local GIFT_SOUND_ARRAYS: { [string]: { string } } = AUDIO.GIFT_SOUND_ARRAYS
local OVERRIDES = AUDIO.OVERRIDE_ARRAYS

local initialized = false
local audioRootFolder: Folder? = nil
local cachedBroadcastEvent: RemoteEvent? = nil
local currentBgmKey: string = ""
local activeBgmPayload: { [string]: any }? = nil
local ragdollSoundToken = 0
local localChannelSounds: { [string]: Sound } = {}
local activeMemeSound: Sound? = nil
local dynamicVolumes: { [string]: number } = {}
local lastVolumeSignature = ""

local consecutiveSabotageCount = 0
local lastDonorLower = ""
local consecutiveDonorCount = 0
local dragLoopToggle = false
local lastStepUpTime = 0
local lastStepDownTime = 0

local function normalizeVolumeKey(name: string): string
	return string.upper((string.gsub(name, "[^%w]+", "_")))
end

local function resolveEffectiveVolume(soundKey: string, category: string?, spec: SoundSpec?, explicitOverride: number?): number
	if explicitOverride ~= nil then
		return math.clamp(explicitOverride, 0, 2)
	end
	local normKey = normalizeVolumeKey(soundKey)
	local direct = dynamicVolumes[normKey]
	if direct ~= nil then
		return math.clamp(direct, 0, 2)
	end
	if category then
		local normCat = normalizeVolumeKey(category)
		local groupVol = dynamicVolumes[normCat]
		if groupVol ~= nil then
			return math.clamp(groupVol, 0, 2)
		end
	end
	if spec and spec.volume ~= nil then
		return math.clamp(spec.volume, 0, 2)
	end
	if category and AUDIO.DEFAULT_VOLUMES then
		local defVol = AUDIO.DEFAULT_VOLUMES[normalizeVolumeKey(category)]
		if defVol ~= nil then
			return math.clamp(defVol, 0, 2)
		end
	end
	return 1.0
end

local function getBroadcastEvent(): RemoteEvent?
	if cachedBroadcastEvent and cachedBroadcastEvent.Parent then
		return cachedBroadcastEvent
	end
	local remotes = ReplicatedStorage:FindFirstChild("BrainrotRemotes")
	if not remotes then
		return nil
	end
	local ev = remotes:FindFirstChild("BroadcastEvent")
	if ev and ev:IsA("RemoteEvent") then
		cachedBroadcastEvent = ev
		return ev
	end
	return nil
end

local function ensureLocalClientFolder(): Folder
	local existing = SoundService:FindFirstChild("BrainrotClientAudio")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "BrainrotClientAudio"
	folder.Parent = SoundService
	return folder
end

local function stopActiveMemeSound()
	if activeMemeSound then
		local prev = activeMemeSound
		activeMemeSound = nil
		pcall(function()
			prev:Stop()
		end)
		if prev.Parent then
			prev:Destroy()
		end
	end
end

local function playLocalClientOneShot(soundId: string, volume: number, pitch: number, isMeme: boolean?)
	if type(soundId) ~= "string" or soundId == "" then
		return
	end
	if isMeme == true then
		stopActiveMemeSound()
	end
	local folder = ensureLocalClientFolder()
	local sound = Instance.new("Sound")
	sound.Name = if isMeme == true then "ClientMemeOneShot" else "ClientOneShot"
	sound.SoundId = soundId
	sound.Volume = math.clamp(volume, 0, 2)
	sound.PlaybackSpeed = math.clamp(pitch, 0.25, 3.0)
	sound.Looped = false
	sound.Parent = folder

	if isMeme == true then
		activeMemeSound = sound
		pcall(function()
			sound:Play()
		end)
	else
		local ok = pcall(function()
			SoundService:PlayLocalSound(sound)
		end)
		if not ok then
			pcall(function()
				sound:Play()
			end)
		end
	end

	local destroyed = false
	sound.Ended:Once(function()
		if activeMemeSound == sound then
			activeMemeSound = nil
		end
		if not destroyed then
			destroyed = true
			sound:Destroy()
		end
	end)
	task.delay(12.0, function()
		if activeMemeSound == sound then
			activeMemeSound = nil
		end
	end)
	Debris:AddItem(sound, 12.0)
end

local function stopLocalClientChannel(channel: string, fadeOut: number?)
	local existing = localChannelSounds[channel]
	if not existing then
		return
	end
	localChannelSounds[channel] = nil
	if existing.Parent then
		local dur = math.max(0.05, fadeOut or 0.25)
		TweenService:Create(existing, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Volume = 0,
		}):Play()
		Debris:AddItem(existing, dur + 0.08)
	end
end

local function startLocalClientChannel(
	channel: string,
	soundId: string,
	volume: number,
	pitch: number,
	looped: boolean,
	fadeIn: number?
)
	if type(soundId) ~= "string" or soundId == "" then
		stopLocalClientChannel(channel, fadeIn)
		return
	end
	stopLocalClientChannel(channel, 0.15)
	local targetVol = math.clamp(volume, 0, 2)
	local fadeDur = tonumber(fadeIn) or 0
	local sound = Instance.new("Sound")
	sound.Name = "ClientChannel_" .. channel
	sound.SoundId = soundId
	sound.PlaybackSpeed = math.clamp(pitch, 0.25, 3.0)
	sound.Looped = looped
	sound.Volume = if fadeDur > 0 then 0 else targetVol
	sound.Parent = ensureLocalClientFolder()
	localChannelSounds[channel] = sound
	pcall(function()
		sound:Play()
	end)
	if fadeDur > 0 then
		TweenService:Create(sound, TweenInfo.new(fadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Volume = targetVol,
		}):Play()
	end
end

local function fireAudioEvent(eventName: string, payload: { [string]: any })
	if RunService:IsServer() then
		local ev = getBroadcastEvent()
		if ev then
			ev:FireAllClients(eventName, payload)
		end
	else
		if eventName == "PlaySound" then
			playLocalClientOneShot(
				tostring(payload.soundId or ""),
				tonumber(payload.volume) or 0.75,
				tonumber(payload.pitch) or 1.0,
				payload.isMeme == true
			)
		elseif eventName == "StartLoopSound" then
			startLocalClientChannel(
				tostring(payload.channel or "sfx"),
				tostring(payload.soundId or ""),
				tonumber(payload.volume) or 0.55,
				tonumber(payload.pitch) or 1.0,
				payload.looped == true,
				tonumber(payload.fadeIn)
			)
		elseif eventName == "StopLoopSound" then
			stopLocalClientChannel(tostring(payload.channel or "sfx"), tonumber(payload.fadeOut))
		elseif eventName == "SetChannelVolume" then
			local ch = tostring(payload.channel or "")
			local existing = localChannelSounds[ch]
			if existing and existing.Parent then
				existing.Volume = math.clamp(tonumber(payload.volume) or 1.0, 0, 2)
			end
		end
	end
end

local function isValidRobloxSoundId(id: string?): boolean
	if type(id) ~= "string" then
		return false
	end
	local digits = string.match(id, "^rbxassetid://(%d+)$")
	return digits ~= nil and digits ~= "0"
end

local function ensureAudioFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild("BrainrotAudio")
	if existing and existing:IsA("Folder") then
		audioRootFolder = existing
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "BrainrotAudio"
	folder.Parent = ReplicatedStorage
	audioRootFolder = folder
	return folder
end

local BrainrotAudio: Folder = if RunService:IsServer()
	then ensureAudioFolder()
	else (ReplicatedStorage:WaitForChild("BrainrotAudio") :: Folder)

local function isDescendantOfMemes(inst: Instance): boolean
	local memesFolder = BrainrotAudio:FindFirstChild("Memes")
	return memesFolder ~= nil and inst:IsDescendantOf(memesFolder)
end

local function PlaySound(soundName: string, parentPart: Instance?): Sound?
	local targetParent = parentPart or SoundService
	local lowerTarget = string.lower(soundName)
	for _, item in ipairs(BrainrotAudio:GetDescendants()) do
		if item:IsA("Sound") and (item.Name == soundName or string.lower(item.Name) == lowerTarget or string.lower(item.Name) == (lowerTarget .. ".mp3")) then
			if isValidRobloxSoundId(item.SoundId) then
				local isMeme = isDescendantOfMemes(item)
				local resolvedCategory = if isMeme
					then "Memes"
					elseif item.Parent and item.Parent.Name == "Ambient" then "Ambient"
					else "SFX"
				if isMeme then
					stopActiveMemeSound()
				end
				local clone = item:Clone()
				clone.Volume = resolveEffectiveVolume(item.Name, resolvedCategory, SOUND_REGISTRY[soundName] or SOUND_REGISTRY[item.Name])
				clone.Parent = targetParent
				if isMeme then
					activeMemeSound = clone
				end
				pcall(function()
					clone:Play()
				end)
				local cleaned = false
				clone.Ended:Once(function()
					if activeMemeSound == clone then
						activeMemeSound = nil
					end
					if not cleaned then
						cleaned = true
						clone:Destroy()
					end
				end)
				Debris:AddItem(clone, 10.0)
				return clone
			end
		end
	end
	return nil
end
SoundManager.PlaySound = PlaySound

local function resolveSoundSpec(key: string): (string?, SoundSpec?, string?)
	local spec = SOUND_REGISTRY[key]
	local folder = BrainrotAudio or ReplicatedStorage:FindFirstChild("BrainrotAudio")
	if folder then
		local lowerTarget = string.lower(key)
		for _, desc in ipairs(folder:GetDescendants()) do
			if desc:IsA("Sound") then
				local nameLower = string.lower(desc.Name)
				if desc.Name == key or nameLower == lowerTarget or nameLower == (lowerTarget .. ".mp3") then
					if isValidRobloxSoundId(desc.SoundId) then
						local resolvedCategory = if isDescendantOfMemes(desc)
							then "Memes"
							elseif desc.Parent and desc.Parent.Name == "Ambient" then "Ambient"
							else "SFX"
						return desc.SoundId, spec, resolvedCategory
					end
				end
			end
		end
	end

	if spec then
		if isValidRobloxSoundId(spec.assetId) then
			return spec.assetId, spec, spec.category
		end
		if isValidRobloxSoundId(spec.fallbackId) then
			return spec.fallbackId, spec, spec.category
		end
	end
	return nil, spec, nil
end

local function playGlobalOneShot(key: string, pitchOverride: number?, volumeOverride: number?)
	if not RunService:IsServer() then
		local played = PlaySound(key, SoundService)
		if played then
			return
		end
	end

	local soundId, spec, category = resolveSoundSpec(key)
	if not soundId then
		return
	end

	fireAudioEvent("PlaySound", {
		key = key,
		soundId = soundId,
		volume = resolveEffectiveVolume(key, category, spec, volumeOverride),
		pitch = pitchOverride or (if spec and spec.pitch then spec.pitch else 1.0),
		isMeme = (category == "Memes"),
	})
end

local function playSpatialOneShot(_pos: Vector3?, key: string, pitchOverride: number?, volumeOverride: number?)
	playGlobalOneShot(key, pitchOverride, volumeOverride)
end

local function pickRandom(arr: { string }): string
	return arr[math.random(1, #arr)]
end

function SoundManager.init()
	if initialized then
		return
	end
	initialized = true

	if not RunService:IsServer() then
		ensureLocalClientFolder()
		return
	end

	ensureAudioFolder()

	for key, spec in pairs(SOUND_REGISTRY) do
		local catFolder = (audioRootFolder :: Folder):FindFirstChild(spec.category)
		if not catFolder then
			catFolder = Instance.new("Folder")
			catFolder.Name = spec.category
			catFolder.Parent = audioRootFolder
		end
		local existing = catFolder:FindFirstChild(key)
		if not existing then
			local placeholder = Instance.new("Sound")
			placeholder.Name = key
			placeholder.SoundId = if isValidRobloxSoundId(spec.assetId) then spec.assetId else ""
			placeholder.Volume = spec.volume
			placeholder.Looped = spec.looped == true
			placeholder.PlaybackSpeed = spec.pitch or 1.0
			placeholder:SetAttribute("AssetSourceFile", spec.file)
			placeholder.Parent = catFolder
		end
	end

	Players.PlayerAdded:Connect(function(player: Player)
		if activeBgmPayload then
			local ev = getBroadcastEvent()
			if ev then
				ev:FireClient(player, "StartLoopSound", activeBgmPayload)
			end
		end
	end)

	SoundManager.setCycleBgm(1)
	print("[SoundManager] ReplicatedStorage dual-context audio engine initialized.")
end

function SoundManager.setCycleBgm(cycle: number)
	local targetKey = if cycle == 2 then "Phonk-Mix" else "Kawaii-Mix"
	if currentBgmKey == targetKey and activeBgmPayload ~= nil then
		return
	end
	currentBgmKey = targetKey

	local soundId, spec, category = resolveSoundSpec(targetKey)
	print(string.format("[SoundManager] BGM Cycle %d -> %s (hasAsset=%s)", cycle, targetKey, tostring(soundId ~= nil)))
	if not soundId then
		activeBgmPayload = nil
		fireAudioEvent("StopLoopSound", {
			channel = "bgm",
			fadeOut = COOLDOWNS.BGM_FADE_OUT_SEC,
		})
		return
	end

	activeBgmPayload = {
		channel = "bgm",
		key = targetKey,
		soundId = soundId,
		volume = resolveEffectiveVolume(targetKey, category or "Ambient", spec),
		pitch = if spec and spec.pitch then spec.pitch else 1.0,
		looped = true,
		fadeIn = COOLDOWNS.BGM_FADE_IN_SEC,
	}
	fireAudioEvent("StartLoopSound", activeBgmPayload :: { [string]: any })
end

function SoundManager.playStepUp(pos: Vector3)
	local now = os.clock()
	if now - lastStepUpTime < COOLDOWNS.STEP_UP_SEC then
		return
	end
	lastStepUpTime = now
	local pitch = 1.08 + math.random() * 0.22
	playSpatialOneShot(pos, "Arcade-UX-Up", pitch)
end

function SoundManager.playStepDown(pos: Vector3)
	local now = os.clock()
	if now - lastStepDownTime < COOLDOWNS.STEP_DOWN_SEC then
		return
	end
	lastStepDownTime = now
	local pitch = 0.66 + math.random() * 0.16
	playSpatialOneShot(pos, "Arcade-UX-Down", pitch)
end

function SoundManager.playPathComplete(_pos: Vector3?)
	print("[SoundManager] PathComplete -> Fatality")
	playGlobalOneShot("Fatality", 1.0)
end

function SoundManager.playPowerUp(_pos: Vector3?)
	print("[SoundManager] Portal Crossed -> PowerUp")
	playGlobalOneShot("PowerUp", 1.0)
end

function SoundManager.playPunchImpact(pos: Vector3)
	playSpatialOneShot(pos, "Punch")
end

function SoundManager.startDragLoop(_parentPart: BasePart?)
	dragLoopToggle = not dragLoopToggle
	local chosenKey = if dragLoopToggle then "Cartoon-Running-Loop" else "SuperSayan-Aura-Loop"
	print(string.format("[SoundManager] DragLoop=%s", chosenKey))

	local soundId, spec, category = resolveSoundSpec(chosenKey)
	if not soundId then
		return
	end

	fireAudioEvent("StartLoopSound", {
		channel = "drag",
		key = chosenKey,
		soundId = soundId,
		volume = resolveEffectiveVolume(chosenKey, category, spec),
		pitch = if spec and spec.pitch then spec.pitch else 1.45,
		looped = true,
		fadeIn = 0.05,
	})
end

function SoundManager.stopDragLoop()
	fireAudioEvent("StopLoopSound", {
		channel = "drag",
		fadeOut = 0.22,
	})
end

function SoundManager.stopRagdollFall()
	ragdollSoundToken += 1
	fireAudioEvent("StopLoopSound", {
		channel = "ragdoll",
		fadeOut = 0.25,
	})
end

function SoundManager.playRagdollFall(_originPos: Vector3)
	SoundManager.stopRagdollFall()
	local myToken = ragdollSoundToken

	local soundId, spec, category = resolveSoundSpec("AIIIIIII-Estourado")
	print(string.format("[SoundManager] RagdollFall=AIIIIIII-Estourado hasAsset=%s", tostring(soundId ~= nil)))
	if not soundId then
		return
	end

	fireAudioEvent("StartLoopSound", {
		channel = "ragdoll",
		key = "AIIIIIII-Estourado",
		soundId = soundId,
		volume = resolveEffectiveVolume("AIIIIIII-Estourado", category, spec),
		pitch = if spec and spec.pitch then spec.pitch else 0.65,
		looped = if spec and spec.looped ~= nil then spec.looped else false,
		fadeIn = 0.02,
	})

	task.delay(COOLDOWNS.RAGDOLL_FALL_MAX_SEC, function()
		if ragdollSoundToken == myToken then
			SoundManager.stopRagdollFall()
		end
	end)
end

function SoundManager.playGiftSound(ctx: GiftSoundContext): { soundKey: string, rule: string, isSpammer: boolean }
	local alignLower = string.lower(tostring(ctx.alignment or ""))
	local isSabotage = (alignLower == "sabotage" or alignLower == "mal")
	if isSabotage then
		consecutiveSabotageCount += 1
	else
		consecutiveSabotageCount = 0
	end

	local donorName = tostring(ctx.donor or "Anon")
	local donorLower = string.lower(donorName)
	if donorLower ~= "" and donorLower == lastDonorLower then
		consecutiveDonorCount += 1
	else
		lastDonorLower = donorLower
		consecutiveDonorCount = 1
	end

	local selectedRule = "DEFAULT"
	local pool: { string }? = GIFT_SOUND_ARRAYS[ctx.modelName]

	if isSabotage and consecutiveSabotageCount >= THRESHOLDS.COMBO_CAOS_CONSECUTIVE_SABOTAGES then
		pool = OVERRIDES.COMBO_DO_CAOS
		selectedRule = "COMBO_DO_CAOS"
	elseif
		(ctx.cycle or 1) == 1
		and (GameConfig.CYCLE1_TOTAL_BLOCKS - (ctx.currentBlock or 0)) < THRESHOLDS.DESESPERO_REMAINING_BLOCKS
		and OVERRIDES.DESESPERO_MODELS[ctx.modelName] == true
	then
		pool = OVERRIDES.DESESPERO_300
		selectedRule = "DESESPERO_300"
	end

	local chosenKey = if pool and #pool > 0 then pickRandom(pool) else "Tuoin"
	local isSpammer = consecutiveDonorCount >= THRESHOLDS.SPAMMER_MIN_CONSECUTIVE_GIFTS

	playGlobalOneShot(chosenKey)

	local spammerKey = ""
	if isSpammer then
		spammerKey = pickRandom(OVERRIDES.SPAMMER)
		task.delay(COOLDOWNS.SPAMMER_OVERLAY_DELAY_SEC, function()
			playGlobalOneShot(spammerKey)
		end)
	end

	print(string.format(
		"[SoundManager] Gift=%s Donor=%s Rule=%s Combo=%d Sound=%s Spammer=%s",
		tostring(ctx.modelName),
		donorName,
		selectedRule,
		consecutiveSabotageCount,
		chosenKey,
		if isSpammer then ("true(" .. spammerKey .. ")") else "false"
	))

	return {
		soundKey = chosenKey,
		rule = selectedRule,
		isSpammer = isSpammer,
	}
end

function SoundManager.applyDynamicVolumes(volumes: { [string]: any }?)
	if type(volumes) ~= "table" then
		return
	end

	local nextMap: { [string]: number } = {}
	local keys: { string } = {}
	for rawKey, rawVal in pairs(volumes) do
		local num = tonumber(rawVal)
		if type(rawKey) == "string" and num ~= nil then
			local normKey = normalizeVolumeKey(rawKey)
			if normKey ~= "" then
				nextMap[normKey] = math.clamp(num, 0, 2)
				table.insert(keys, normKey)
			end
		end
	end
	table.sort(keys)

	local sigParts: { string } = {}
	for _, k in ipairs(keys) do
		table.insert(sigParts, string.format("%s=%.3f", k, nextMap[k]))
	end
	local signature = table.concat(sigParts, ",")
	if signature == lastVolumeSignature then
		return
	end

	lastVolumeSignature = signature
	dynamicVolumes = nextMap
	print(string.format("[SoundManager] Dynamic volumes synced from .env (%s)", signature))

	if activeBgmPayload ~= nil then
		local bgmKey = tostring(activeBgmPayload.key or currentBgmKey)
		local newVol = resolveEffectiveVolume(bgmKey, "Ambient", SOUND_REGISTRY[bgmKey])
		if math.abs((tonumber(activeBgmPayload.volume) or 0) - newVol) > 0.001 then
			activeBgmPayload.volume = newVol
			fireAudioEvent("SetChannelVolume", {
				channel = "bgm",
				volume = newVol,
			})
		end
	end
end

function SoundManager.resetHistory()
	consecutiveSabotageCount = 0
	lastDonorLower = ""
	consecutiveDonorCount = 0
end

function SoundManager.getRegistry(): { [string]: SoundSpec }
	return SOUND_REGISTRY
end

return SoundManager