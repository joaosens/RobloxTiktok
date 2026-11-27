local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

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

-- Maps every logical sound key directly to its corresponding file in assets/ambient, assets/sfx, and assets/memes.
-- Populate `assetId` (or place a Sound named `<key>` inside ReplicatedStorage.BrainrotAudio) once uploaded to Roblox Creator Hub.
local SOUND_REGISTRY: { [string]: SoundSpec } = {
	-- Ambients (assets/ambient/)
	["Kawaii-Mix"] = {
		category = "Ambient",
		file = "assets/ambient/Kawaii-Mix-1-Hour-NoCopyright.mp3",
		assetId = "",
		volume = 0.16,
		looped = true,
	},
	["Phonk-Mix"] = {
		category = "Ambient",
		file = "assets/ambient/Phonk-Mix-1-Hour-NoCopyright.mp3",
		assetId = "",
		volume = 0.20,
		looped = true,
	},

	-- HUD & Physics (assets/sfx/ & assets/memes/)
	["Arcade-UX-Up"] = {
		category = "SFX",
		file = "assets/sfx/Arcade-UX-Up.mp3",
		assetId = "",
		volume = 0.28,
		pitch = 1.12,
		fallbackId = "rbxassetid://9119713951",
	},
	["Arcade-UX-Down"] = {
		category = "SFX",
		file = "assets/sfx/Arcade-UX-Down.mp3",
		assetId = "",
		volume = 0.30,
		pitch = 0.72,
		fallbackId = "rbxassetid://9119713951",
	},
	["Respect-GTA"] = {
		category = "Memes",
		file = "assets/memes/Respect-GTA.mp3",
		assetId = "",
		volume = 0.85,
		fallbackId = "rbxassetid://9119713951",
	},
	["Cartoon-Running-Loop"] = {
		category = "SFX",
		file = "assets/sfx/Cartoon-Running-Loop.mp3",
		assetId = "",
		volume = 0.55,
		looped = true,
	},
	["SuperSayan-Aura-Loop"] = {
		category = "Memes",
		file = "assets/memes/SuperSayan-Aura-Loop.mp3",
		assetId = "",
		volume = 0.50,
		looped = true,
	},
	["AIIIIIII-Estourado"] = {
		category = "Memes",
		file = "assets/memes/AIIIIIII-Estourado.mp3",
		assetId = "",
		volume = 0.90,
	},
	["Punch"] = {
		category = "SFX",
		file = "assets/sfx/Punch.mp3",
		assetId = "",
		volume = 0.80,
		pitch = 0.82,
		fallbackId = "rbxassetid://9119713951",
	},

	-- Gift Memes (assets/memes/)
	["Tuoin"] = { category = "Memes", file = "assets/memes/Tuoin.mp3", assetId = "", volume = 0.82 },
	["RUIIII"] = { category = "Memes", file = "assets/memes/RUIIII.mp3", assetId = "", volume = 0.82 },
	["CAVALO"] = { category = "Memes", file = "assets/memes/CAVALO.mp3", assetId = "", volume = 0.85 },
	["SIUUU"] = { category = "Memes", file = "assets/memes/SIUUU.mp3", assetId = "", volume = 0.85 },
	["Muchas-Gracias-Aficion"] = { category = "Memes", file = "assets/memes/Muchas-Gracias-Aficion.mp3", assetId = "", volume = 0.82 },
	["QUE-LINDO-CARA"] = { category = "Memes", file = "assets/memes/QUE-LINDO-CARA.mp3", assetId = "", volume = 0.85 },
	["67-Estourado"] = { category = "Memes", file = "assets/memes/67-Estourado.mp3", assetId = "", volume = 0.85 },
	["20-20-20-7"] = { category = "Memes", file = "assets/memes/20-20-20-7.mp3", assetId = "", volume = 0.85 },
	["De-Copao-Na-Mao-Estourado"] = { category = "Memes", file = "assets/memes/De-Copao-Na-Mao-Estourado.mp3", assetId = "", volume = 0.85 },
	["AURA"] = { category = "Memes", file = "assets/memes/AURA.mp3", assetId = "", volume = 0.85 },
	["Dry-Fart"] = { category = "Memes", file = "assets/memes/Dry-Fart.mp3", assetId = "", volume = 0.85 },
	["Bruh"] = { category = "Memes", file = "assets/memes/Bruh.mp3", assetId = "", volume = 0.85 },
	["Arroganti-Neymar"] = { category = "Memes", file = "assets/memes/Arroganti-Neymar.mp3", assetId = "", volume = 0.85 },
	["Faah"] = { category = "Memes", file = "assets/memes/Faah.mp3", assetId = "", volume = 0.85 },
	["Vine-Boom"] = { category = "Memes", file = "assets/memes/Vine-Boom.mp3", assetId = "", volume = 0.88 },
	["AH-Echo"] = { category = "Memes", file = "assets/memes/AH-Echo.mp3", assetId = "", volume = 0.85 },
	["Auuuugh"] = { category = "Memes", file = "assets/memes/Auuuugh.mp3", assetId = "", volume = 0.85 },
	["Ai-ai-ai-Waves"] = { category = "Memes", file = "assets/memes/Ai-ai-ai-Waves.mp3", assetId = "", volume = 0.85 },
	["Burning-Memory"] = { category = "Memes", file = "assets/memes/Burning-Memory.mp3", assetId = "", volume = 0.82 },

	-- Conditional Override Memes (assets/memes/)
	["Ele-Nao-Vai-Nao"] = { category = "Memes", file = "assets/memes/Ele-Nao-Vai-Nao.mp3", assetId = "", volume = 0.90 },
	["Acaba-Pelo-Amor-De-Deus"] = { category = "Memes", file = "assets/memes/Acaba-Pelo-Amor-De-Deus.mp3", assetId = "", volume = 0.90 },
	["Sad-Chaves"] = { category = "Memes", file = "assets/memes/Sad-Chaves.mp3", assetId = "", volume = 0.88 },
	["Nao-Sobrou-Nada"] = { category = "Memes", file = "assets/memes/Nao-Sobrou-Nada.mp3", assetId = "", volume = 0.90 },
	["Foi-Quando-Gyro"] = { category = "Memes", file = "assets/memes/Foi-Quando-Gyro.mp3", assetId = "", volume = 0.88 },
	["Ele-Fez-Denovo-Incansavel"] = { category = "Memes", file = "assets/memes/Ele-Fez-Denovo-Incansavel.mp3", assetId = "", volume = 0.92 },
}

local GIFT_SOUND_ARRAYS: { [string]: { string } } = {
	Patapim = { "Tuoin" },
	Trippi_Troppi = { "RUIIII", "CAVALO" },
	Tralalero = { "SIUUU", "Muchas-Gracias-Aficion", "QUE-LINDO-CARA" },
	Chimpanzini = { "67-Estourado", "20-20-20-7" },
	Bombardino = { "De-Copao-Na-Mao-Estourado", "AURA" },
	Ramar = { "Dry-Fart", "Bruh", "Arroganti-Neymar" },
	Boneca = { "Faah", "Vine-Boom", "Arroganti-Neymar" },
	Lirili = { "AH-Echo", "Auuuugh", "Arroganti-Neymar" },
	Bombombini = { "Ai-ai-ai-Waves", "Burning-Memory" },
	Sahur = { "AIIIIIII-Estourado" },
}

local DESESPERO_300_ARRAY = { "Ele-Nao-Vai-Nao", "Acaba-Pelo-Amor-De-Deus" }
local COMBO_DO_CAOS_ARRAY = { "Sad-Chaves", "Nao-Sobrou-Nada", "Foi-Quando-Gyro" }
local SPAMMER_ARRAY = { "Ele-Fez-Denovo-Incansavel" }

local STEP_UP_COOLDOWN = 0.045
local STEP_DOWN_COOLDOWN = 0.055

local initialized = false
local audioRootFolder: Folder? = nil
local currentBgmSound: Sound? = nil
local currentBgmKey: string = ""
local activeDragLoopSound: Sound? = nil
local activeRagdollSound: Sound? = nil
local activeRagdollAnchor: BasePart? = nil
local ragdollSoundToken = 0

local consecutiveSabotageCount = 0
local lastDonorLower = ""
local consecutiveDonorCount = 0
local dragLoopToggle = false
local lastStepUpTime = 0
local lastStepDownTime = 0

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

	local sound = Instance.new("Sound")
	sound.Name = "BrainrotOneShot_" .. key
	sound.SoundId = soundId
	sound.Volume = volumeOverride or (if spec then spec.volume else 0.75)
	sound.PlaybackSpeed = pitchOverride or (if spec and spec.pitch then spec.pitch else 1.0)
	sound.Looped = false
	sound.Parent = SoundService

	local played = pcall(function()
		sound:Play()
	end)
	if not played then
		sound:Destroy()
		return
	end

	local destroyed = false
	sound.Ended:Connect(function()
		if not destroyed then
			destroyed = true
			sound:Destroy()
		end
	end)
	Debris:AddItem(sound, 8.0)
end

local function playSpatialOneShot(pos: Vector3, key: string, pitchOverride: number?, volumeOverride: number?)
	local soundId, spec = resolveSoundSpec(key)
	if not soundId then
		return
	end

	local anchor = Instance.new("Part")
	anchor.Name = "BrainrotSpatialSfx_" .. key
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = CFrame.new(pos)
	anchor.Parent = Workspace

	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = volumeOverride or (if spec then spec.volume else 0.75)
	sound.PlaybackSpeed = pitchOverride or (if spec and spec.pitch then spec.pitch else 1.0)
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 30
	sound.RollOffMaxDistance = 240
	sound.Parent = anchor

	pcall(function()
		sound:Play()
	end)
	Debris:AddItem(anchor, 4.5)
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

	SoundManager.setCycleBgm(1)
	print("[SoundManager] Audio engine initialized.")
end

function SoundManager.setCycleBgm(cycle: number)
	local targetKey = if cycle == 2 then "Phonk-Mix" else "Kawaii-Mix"
	if currentBgmKey == targetKey and currentBgmSound and currentBgmSound.IsPlaying then
		return
	end
	currentBgmKey = targetKey

	if currentBgmSound then
		local oldBgm = currentBgmSound
		currentBgmSound = nil
		TweenService:Create(oldBgm, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Volume = 0,
		}):Play()
		Debris:AddItem(oldBgm, 0.7)
	end

	local soundId, spec = resolveSoundSpec(targetKey)
	print(string.format("[SoundManager] BGM Cycle %d -> %s (hasAsset=%s)", cycle, targetKey, tostring(soundId ~= nil)))
	if not soundId then
		return
	end

	local targetVol = if spec then spec.volume else 0.16
	local bgm = Instance.new("Sound")
	bgm.Name = "BrainrotActiveBGM_" .. targetKey
	bgm.SoundId = soundId
	bgm.Volume = 0
	bgm.Looped = true
	bgm.Parent = SoundService
	currentBgmSound = bgm

	pcall(function()
		bgm:Play()
	end)
	TweenService:Create(bgm, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Volume = targetVol,
	}):Play()
end

function SoundManager.playStepUp(pos: Vector3)
	local now = os.clock()
	if now - lastStepUpTime < STEP_UP_COOLDOWN then
		return
	end
	lastStepUpTime = now
	local pitch = 1.04 + math.random() * 0.18
	playSpatialOneShot(pos, "Arcade-UX-Up", pitch)
end

function SoundManager.playStepDown(pos: Vector3)
	local now = os.clock()
	if now - lastStepDownTime < STEP_DOWN_COOLDOWN then
		return
	end
	lastStepDownTime = now
	local pitch = 0.68 + math.random() * 0.16
	playSpatialOneShot(pos, "Arcade-UX-Down", pitch)
end

function SoundManager.playPathComplete(pos: Vector3?)
	print("[SoundManager] PathComplete -> Respect-GTA")
	playGlobalOneShot("Respect-GTA", 1.0)
	if pos then
		playSpatialOneShot(pos, "Respect-GTA", 1.0, 0.35)
	end
end

function SoundManager.playPunchImpact(pos: Vector3)
	playSpatialOneShot(pos, "Punch")
end

function SoundManager.startDragLoop(parentPart: BasePart?)
	SoundManager.stopDragLoop()
	dragLoopToggle = not dragLoopToggle
	local chosenKey = if dragLoopToggle then "Cartoon-Running-Loop" else "SuperSayan-Aura-Loop"
	print(string.format("[SoundManager] DragLoop=%s", chosenKey))

	local soundId, spec = resolveSoundSpec(chosenKey)
	if not soundId then
		return
	end

	local loopSound = Instance.new("Sound")
	loopSound.Name = "BrainrotDragLoop_" .. chosenKey
	loopSound.SoundId = soundId
	loopSound.Volume = if spec then spec.volume else 0.52
	loopSound.Looped = true
	loopSound.RollOffMode = Enum.RollOffMode.InverseTapered
	loopSound.RollOffMinDistance = 20
	loopSound.RollOffMaxDistance = 180
	loopSound.Parent = parentPart or SoundService
	activeDragLoopSound = loopSound

	pcall(function()
		loopSound:Play()
	end)
end

function SoundManager.stopDragLoop()
	local loopSound = activeDragLoopSound
	if not loopSound then
		return
	end
	activeDragLoopSound = nil
	if loopSound.Parent then
		TweenService:Create(loopSound, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Volume = 0,
		}):Play()
		Debris:AddItem(loopSound, 0.25)
	end
end

function SoundManager.stopRagdollFall()
	ragdollSoundToken += 1
	local snd = activeRagdollSound
	local anchor = activeRagdollAnchor
	activeRagdollSound = nil
	activeRagdollAnchor = nil

	if snd and snd.Parent then
		TweenService:Create(snd, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Volume = 0,
		}):Play()
	end
	if anchor and anchor.Parent then
		Debris:AddItem(anchor, 0.35)
	end
end

function SoundManager.playRagdollFall(originPos: Vector3)
	SoundManager.stopRagdollFall()
	local myToken = ragdollSoundToken

	local soundId, spec = resolveSoundSpec("AIIIIIII-Estourado")
	print(string.format("[SoundManager] RagdollFall=AIIIIIII-Estourado hasAsset=%s", tostring(soundId ~= nil)))
	if not soundId then
		return
	end

	local anchor = Instance.new("Part")
	anchor.Name = "BrainrotRagdollScreamAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = CFrame.new(originPos)
	anchor.Parent = Workspace

	local snd = Instance.new("Sound")
	snd.Name = "RagdollScream"
	snd.SoundId = soundId
	snd.Volume = if spec then spec.volume else 0.90
	snd.RollOffMode = Enum.RollOffMode.InverseTapered
	snd.RollOffMinDistance = 12
	snd.RollOffMaxDistance = 120
	snd.Parent = anchor

	activeRagdollAnchor = anchor
	activeRagdollSound = snd

	pcall(function()
		snd:Play()
	end)

	task.delay(4.5, function()
		if ragdollSoundToken == myToken and activeRagdollAnchor == anchor then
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

	if ctx.alignment == "sabotage" and consecutiveSabotageCount >= 4 then
		consecutiveSabotageCount = 0
		pool = COMBO_DO_CAOS_ARRAY
		selectedRule = "COMBO_DO_CAOS"
	elseif
		(ctx.cycle or 1) == 1
		and (GameConfig.CYCLE1_TOTAL_BLOCKS - (ctx.currentBlock or 0)) < 300
		and (ctx.modelName == "Ramar" or ctx.modelName == "Boneca" or ctx.modelName == "Lirili")
	then
		pool = DESESPERO_300_ARRAY
		selectedRule = "DESESPERO_300"
	end

	local chosenKey = if pool and #pool > 0 then pickRandom(pool) else "Tuoin"
	local isSpammer = consecutiveDonorCount > 2

	playGlobalOneShot(chosenKey)

	local spammerKey = ""
	if isSpammer then
		spammerKey = pickRandom(SPAMMER_ARRAY)
		task.delay(0.16, function()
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
