local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

local consecutiveSabotageCount = 0
local lastDonorLower = ""
local consecutiveDonorCount = 0
local dragLoopToggle = false
local lastStepUpTime = 0
local lastStepDownTime = 0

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

local function fireAudioEvent(eventName: string, payload: { [string]: any })
	local ev = getBroadcastEvent()
	if ev then
		ev:FireAllClients(eventName, payload)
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

local function resolveSoundSpec(key: string): (string?, SoundSpec?)
	local spec = SOUND_REGISTRY[key]
	local folder = audioRootFolder or ReplicatedStorage:FindFirstChild("BrainrotAudio")
	if folder then
		local candidate = folder:FindFirstChild(key, true)
		if not candidate then
			local lowerTarget = string.lower(key)
			for _, desc in ipairs(folder:GetDescendants()) do
				if desc:IsA("Sound") then
					local nameLower = string.lower(desc.Name)
					if nameLower == lowerTarget or nameLower == (lowerTarget .. ".mp3") then
						candidate = desc
						break
					end
				end
			end
		end
		if candidate and candidate:IsA("Sound") and isValidRobloxSoundId(candidate.SoundId) then
			return candidate.SoundId, spec
		end
	end

	if spec then
		if isValidRobloxSoundId(spec.assetId) then
			return spec.assetId, spec
		end
		if isValidRobloxSoundId(spec.fallbackId) then
			return spec.fallbackId, spec
		end
	end
	return nil, spec
end

local function playGlobalOneShot(key: string, pitchOverride: number?, volumeOverride: number?)
	local soundId, spec = resolveSoundSpec(key)
	if not soundId then
		return
	end

	fireAudioEvent("PlaySound", {
		key = key,
		soundId = soundId,
		volume = volumeOverride or (if spec then spec.volume else 0.75),
		pitch = pitchOverride or (if spec and spec.pitch then spec.pitch else 1.0),
	})
end

local function playSpatialOneShot(_pos: Vector3?, key: string, pitchOverride: number?, volumeOverride: number?)
	-- Route to Client local sound so Scriptable broadcast camera always hears steps & impacts clearly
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
	print("[SoundManager] Audio engine initialized (Client-routed).")
end

function SoundManager.setCycleBgm(cycle: number)
	local targetKey = if cycle == 2 then "Phonk-Mix" else "Kawaii-Mix"
	if currentBgmKey == targetKey and activeBgmPayload ~= nil then
		return
	end
	currentBgmKey = targetKey

	local soundId, spec = resolveSoundSpec(targetKey)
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
		volume = if spec then spec.volume else 0.16,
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
	print("[SoundManager] PathComplete -> Respect-GTA")
	playGlobalOneShot("Respect-GTA", 1.0)
end

function SoundManager.playPunchImpact(pos: Vector3)
	playSpatialOneShot(pos, "Punch")
end

function SoundManager.startDragLoop(_parentPart: BasePart?)
	dragLoopToggle = not dragLoopToggle
	local chosenKey = if dragLoopToggle then "Cartoon-Running-Loop" else "SuperSayan-Aura-Loop"
	print(string.format("[SoundManager] DragLoop=%s", chosenKey))

	local soundId, spec = resolveSoundSpec(chosenKey)
	if not soundId then
		return
	end

	fireAudioEvent("StartLoopSound", {
		channel = "drag",
		key = chosenKey,
		soundId = soundId,
		volume = if spec then spec.volume else 0.50,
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

	local soundId, spec = resolveSoundSpec("AIIIIIII-Estourado")
	print(string.format("[SoundManager] RagdollFall=AIIIIIII-Estourado hasAsset=%s", tostring(soundId ~= nil)))
	if not soundId then
		return
	end

	fireAudioEvent("StartLoopSound", {
		channel = "ragdoll",
		key = "AIIIIIII-Estourado",
		soundId = soundId,
		volume = if spec then spec.volume else 0.85,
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
	if ctx.alignment == "sabotage" then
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

	if ctx.alignment == "sabotage" and consecutiveSabotageCount >= THRESHOLDS.COMBO_CAOS_CONSECUTIVE_SABOTAGES then
		consecutiveSabotageCount = 0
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
		"[SoundManager] Gift=%s Donor=%s Rule=%s Sound=%s Spammer=%s",
		tostring(ctx.modelName),
		donorName,
		selectedRule,
		chosenKey,
		if isSpammer then ("true(" .. spammerKey .. ")") else "false"
	))

	return {
		soundKey = chosenKey,
		rule = selectedRule,
		isSpammer = isSpammer,
	}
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
