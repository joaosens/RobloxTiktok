local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- Ensure RemoteEvents folder exists before requiring modules that reference it
local remotes = ReplicatedStorage:FindFirstChild("BrainrotRemotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "BrainrotRemotes"
	remotes.Parent = ReplicatedStorage
end
if not remotes:FindFirstChild("BroadcastEvent") then
	local ev = Instance.new("RemoteEvent")
	ev.Name = "BroadcastEvent"
	ev.Parent = remotes
end
local simulateGiftEvent = remotes:FindFirstChild("SimulateGiftEvent") :: RemoteEvent?
if not simulateGiftEvent then
	local simEv = Instance.new("RemoteEvent")
	simEv.Name = "SimulateGiftEvent"
	simEv.Parent = remotes
	simulateGiftEvent = simEv
end

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local MapBuilder = require(ServerScriptService:WaitForChild("MapBuilder"))
local SkyManager = require(ServerScriptService:WaitForChild("SkyManager"))
local SoundManager = require(ServerScriptService:WaitForChild("SoundManager"))
local ProtagonistAI = require(ServerScriptService:WaitForChild("ProtagonistAI"))
local EffectsManager = require(ServerScriptService:WaitForChild("EffectsManager"))
local MiddlewareClient = require(ServerScriptService:WaitForChild("MiddlewareClient"))

local mapData = MapBuilder.build()
EffectsManager.ensureVfxTemplates()
SkyManager.init()
SoundManager.init()
ProtagonistAI.init(mapData)

local currentCycle: number = 1
local currentStage = 1
local cycle2EndTime = 0
local currentWinner: "none" | "ia" | "chat" = "none"
local statusText = "Subindo até os céus!"

local function enterCycle1(stage: number)
	currentCycle = 1
	currentStage = math.clamp(stage, 1, GameConfig.CYCLE1_STAGES)
	currentWinner = "none"
	statusText = "Ciclo 1: Caminho aos Céus!"
	SkyManager.applyStage(currentStage, false)
	SoundManager.setCycleBgm(1)
	ProtagonistAI.setStage(currentStage)
	ProtagonistAI.setCycle(1)
	print(string.format("[GameLoop] Entered Cycle 1 - Stage %d (%s)", currentStage, SkyManager.getStageName(currentStage)))
end

local function enterCycle2()
	currentCycle = 2
	currentStage = GameConfig.CYCLE1_STAGES
	currentWinner = "none"
	cycle2EndTime = os.clock() + GameConfig.CYCLE2_DURATION_SECONDS
	statusText = "Ciclo 2: Tente Me Derrotar (15 min)!"
	SkyManager.applyBossArenaTheme()
	SoundManager.setCycleBgm(2)
	ProtagonistAI.setCycle(2)
	print("[GameLoop] Entered Cycle 2 - Boss Rush (900s)")
end

-- Divine Holy-Pillar VFX + Respect-GTA audio every time a 1,500-block stage path is completed
ProtagonistAI.setPathCompleteHandler(function(_completedStage: number, pos: Vector3)
	EffectsManager.spawnHolyPillar(ProtagonistAI.getRootPart())
	SoundManager.playPathComplete(pos)
end)

-- Sync sky & stage when ProtagonistAI overflows (+) or regresses (-) across the 5 sky paths
ProtagonistAI.setStageChangeHandler(function(newStage: number, enteredCycle2: boolean)
	if enteredCycle2 then
		enterCycle2()
		return
	end
	currentCycle = 1
	currentStage = math.clamp(newStage, 1, GameConfig.CYCLE1_STAGES)
	currentWinner = "none"
	statusText = "Ciclo 1: Caminho aos Céus!"
	SkyManager.applyStage(currentStage, false)
	print(string.format("[GameLoop] Multi-stage transition -> Cycle 1 - Stage %d (%s)", currentStage, SkyManager.getStageName(currentStage)))
end)

-- Advance stage ONLY when the full 12-second summit countdown completes unbroken
ProtagonistAI.setFinishCountdownCompleteHandler(function(completedStage: number, overflowBlocks: number?)
	if currentCycle ~= 1 or completedStage ~= currentStage then
		return
	end
	if currentStage < GameConfig.CYCLE1_STAGES then
		enterCycle1(currentStage + 1)
		if overflowBlocks and overflowBlocks > 0 then
			ProtagonistAI.dragBlocks(overflowBlocks, "Transbordo", {
				duration = math.clamp(0.8 + overflowBlocks * 0.0018, 0.8, 3.0),
			})
		end
	else
		enterCycle2()
	end
end)

local function buildStatePayload()
	local telemetry = ProtagonistAI.getTelemetry()
	local remaining = if currentCycle == 2 then math.max(0, math.ceil(cycle2EndTime - os.clock())) else 0
	local activeStatusText = statusText
	if currentCycle == 1 and telemetry.isFinishCountdownActive then
		activeStatusText = string.format("⏳ CONTAGEM FINAL: %ds — SABOTEM!", telemetry.finishCountdownRemaining)
	end
	return {
		cycle = currentCycle,
		stage = currentStage,
		totalStages = GameConfig.CYCLE1_STAGES,
		skyName = if currentCycle == 1 then SkyManager.getStageName(currentStage) else "Boss Rush",
		progressPct = telemetry.progressPct,
		currentBlock = telemetry.currentBlock,
		totalBlocks = telemetry.totalBlocks,
		hp = telemetry.hp,
		maxHp = telemetry.maxHp,
		timeRemainingSec = remaining,
		isNearMiss = telemetry.isNearMiss,
		isTimeFrozen = telemetry.isTimeFrozen,
		winner = currentWinner,
		statusText = activeStatusText,
	}
end

enterCycle1(1)

local function handleForceCycle(targetCycle: number, targetStage: number)
	if targetCycle == 2 then
		enterCycle2()
	else
		enterCycle1(targetStage)
	end
end

-- Local Studio Keyboard Gift Simulator (works offline without Node.js)
local simRemote = simulateGiftEvent :: RemoteEvent
simRemote.OnServerEvent:Connect(function(player: Player, giftId: unknown, donorOverride: unknown)
	if type(giftId) ~= "string" then
		return
	end
	local entry = GameConfig.GIFT_CATALOG[giftId]
	if not entry then
		return
	end

	local donorName = if type(donorOverride) == "string" and donorOverride ~= ""
		then donorOverride
		else player.Name

	print(string.format("[GiftSimulator] %s triggered '%s' (%s, %+d passos)", donorName, giftId, tostring(entry.modelName or entry.brainrotName), entry.blocksDelta))
	EffectsManager.execute({
		action = entry.action,
		user = donorName,
		giftId = entry.id,
		giftLabel = entry.brainrotName,
		alignment = entry.alignment,
		blocksDelta = entry.blocksDelta,
		hpDelta = entry.hpDelta,
		timeFreezeMs = entry.timeFreezeMs,
		epic = (entry.timeFreezeMs or 0) > 0,
	}, handleForceCycle)
end)

MiddlewareClient.startPolling(function(action)
	EffectsManager.execute(action, handleForceCycle)
end)

task.spawn(function()
	while true do
		task.wait(GameConfig.STATE_REPORT_INTERVAL)
		local telemetry = ProtagonistAI.getTelemetry()

		if currentCycle == 1 then
			-- Safety fallback: trigger 12s summit countdown if at top and not yet counting down or TimeFrozen
			if
				telemetry.currentBlock >= GameConfig.CYCLE1_TOTAL_BLOCKS
				and not telemetry.isFinishCountdownActive
				and not telemetry.isTimeFrozen
			then
				ProtagonistAI.startFinishCountdown(currentStage)
			end
		elseif currentCycle == 2 then
			if telemetry.hp <= 0 then
				currentWinner = "chat"
				statusText = "O Chat derrotou a IA!"
				MiddlewareClient.reportState(buildStatePayload())
				task.wait(4.5)
				enterCycle1(1)
				continue
			elseif os.clock() >= cycle2EndTime then
				currentWinner = "ia"
				statusText = "A IA sobreviveu 15 minutos e venceu!"
				MiddlewareClient.reportState(buildStatePayload())
				task.wait(4.5)
				enterCycle1(1)
				continue
			end
		end

		MiddlewareClient.reportState(buildStatePayload())
	end
end)

print("[GameLoopManager] Brainrot Auto-Live server loop started.")
