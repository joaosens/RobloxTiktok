local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local MapBuilder = require(ServerScriptService:WaitForChild("MapBuilder"))
local SkyManager = require(ServerScriptService:WaitForChild("SkyManager"))
local ProtagonistAI = require(ServerScriptService:WaitForChild("ProtagonistAI"))
local EffectsManager = require(ServerScriptService:WaitForChild("EffectsManager"))
local MiddlewareClient = require(ServerScriptService:WaitForChild("MiddlewareClient"))

-- Ensure RemoteEvents folder exists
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

local mapData = MapBuilder.build()
SkyManager.init()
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
	ProtagonistAI.setCycle(2)
	print("[GameLoop] Entered Cycle 2 - Boss Rush (900s)")
end

local function buildStatePayload()
	local telemetry = ProtagonistAI.getTelemetry()
	local remaining = if currentCycle == 2 then math.max(0, math.ceil(cycle2EndTime - os.clock())) else 0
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
		statusText = statusText,
	}
end

enterCycle1(1)

MiddlewareClient.startPolling(function(action)
	EffectsManager.execute(action, function(targetCycle, targetStage)
		if targetCycle == 2 then
			enterCycle2()
		else
			enterCycle1(targetStage)
		end
	end)
end)

task.spawn(function()
	while true do
		task.wait(GameConfig.STATE_REPORT_INTERVAL)
		local telemetry = ProtagonistAI.getTelemetry()

		if currentCycle == 1 then
			if telemetry.currentBlock >= GameConfig.CYCLE1_TOTAL_BLOCKS then
				if currentStage < GameConfig.CYCLE1_STAGES then
					enterCycle1(currentStage + 1)
				else
					enterCycle2()
				end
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
