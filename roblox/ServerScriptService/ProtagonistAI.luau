local Debris = game:GetService("Debris")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))

local ProtagonistAI = {}

local npcModel: Model
local humanoid: Humanoid
local rootPart: BasePart
local highlight: Highlight
local statusLabel: TextLabel
local hpFill: Frame

local runTrack: AnimationTrack? = nil
local idleTrack: AnimationTrack? = nil
local ragdollConstraints: { BallSocketConstraint } = {}
local ragdollMotors: { Motor6D } = {}

local activeCycle: number = 1
local currentStage: number = 1
local skyWaypoints: { Vector3 } = {}
local arenaPatrolPoints: { Vector3 } = {}
local arenaWaypointIndex = 1
local currentBlock = 0
local pendingOverflowBlocks = 0

local isTimeFrozen = false
local isNearMiss = false
local isRagdolled = false
local ragdollToken = 0
local speedAuraBonus = 0
local speedAuraUntil = 0
local clutchUsed = false
local clutchUntil = 0

-- 12-second summit finish countdown state
local isFinishCountdownActive = false
local finishCountdownRemaining = 0
local finishCountdownToken = 0
local onCountdownCompleteCallback: ((completedStage: number, overflowBlocks: number) -> ())? = nil
local onStageChangeCallback: ((newStage: number, enteredCycle2: boolean) -> ())? = nil

local lastProgressPos = Vector3.zero
local lastProgressTime = os.clock()
local lastRecedeTime = 0

local SPIRAL_LOOKAHEAD_BLOCKS = 3.2
local CYCLE1_MOVE_TICK = 0.08
local RECEDE_HYSTERESIS_BLOCKS = 0.85

local function getBroadcastEvent(): RemoteEvent?
	local remotes = ReplicatedStorage:FindFirstChild("BrainrotRemotes")
	if not remotes then
		return nil
	end
	return remotes:FindFirstChild("BroadcastEvent") :: RemoteEvent?
end

local function fireBroadcastEvent(eventName: string, payload: { [string]: any })
	local ev = getBroadcastEvent()
	if ev then
		ev:FireAllClients(eventName, payload)
	end
end

local function getActiveSpeedBonus(): number
	if os.clock() < speedAuraUntil then
		return speedAuraBonus
	end
	return 0
end

local function getActiveCycle1WalkSpeed(): number
	if isTimeFrozen or isFinishCountdownActive or isRagdolled then
		return 0
	end
	local base = if isNearMiss then GameConfig.NEAR_MISS_WALK_SPEED else GameConfig.BASE_WALK_SPEED
	return base + getActiveSpeedBonus()
end

local function getActiveCycle2WalkSpeed(): number
	if isTimeFrozen or isRagdolled then
		return 0
	end
	return GameConfig.CYCLE2_WALK_SPEED + getActiveSpeedBonus()
end

local function teleportRootToCFrame(targetCF: CFrame)
	if not rootPart or not npcModel then
		return
	end
	rootPart.AssemblyLinearVelocity = Vector3.zero
	rootPart.AssemblyAngularVelocity = Vector3.zero
	npcModel:PivotTo(targetCF)
end

local function updateAnimationState()
	if not humanoid then
		return
	end

	if isRagdolled then
		if runTrack and runTrack.IsPlaying then
			runTrack:Stop(0.05)
		end
		if idleTrack and idleTrack.IsPlaying then
			idleTrack:Stop(0.05)
		end
		return
	end

	if isTimeFrozen or isFinishCountdownActive or humanoid.WalkSpeed <= 0.5 then
		if runTrack and runTrack.IsPlaying then
			runTrack:Stop(0.15)
		end
		if idleTrack and not idleTrack.IsPlaying then
			idleTrack:Play(0.15)
		end
	else
		if idleTrack and idleTrack.IsPlaying then
			idleTrack:Stop(0.12)
		end
		if runTrack then
			if not runTrack.IsPlaying then
				runTrack:Play(0.12)
			end
			runTrack:AdjustSpeed(math.clamp(humanoid.WalkSpeed / 16, 1.0, 2.8))
		end
	end
end

local function setupAnimations()
	if not humanoid then
		return
	end

	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	runTrack = nil
	idleTrack = nil

	local runAnim = Instance.new("Animation")
	runAnim.AnimationId = GameConfig.R15_RUN_ANIM_ID
	local okRun, loadedRun = pcall(function()
		return (animator :: Animator):LoadAnimation(runAnim)
	end)
	if okRun and loadedRun then
		loadedRun.Priority = Enum.AnimationPriority.Movement
		loadedRun.Looped = true
		runTrack = loadedRun
	end

	local idleAnim = Instance.new("Animation")
	idleAnim.AnimationId = GameConfig.R15_IDLE_ANIM_ID
	local okIdle, loadedIdle = pcall(function()
		return (animator :: Animator):LoadAnimation(idleAnim)
	end)
	if okIdle and loadedIdle then
		loadedIdle.Priority = Enum.AnimationPriority.Idle
		loadedIdle.Looped = true
		idleTrack = loadedIdle
	end

	updateAnimationState()
end

local function setupRagdollRig()
	table.clear(ragdollConstraints)
	table.clear(ragdollMotors)
	if not npcModel then
		return
	end

	for _, desc in ipairs(npcModel:GetDescendants()) do
		if desc:IsA("Accessory") then
			for _, part in ipairs(desc:GetDescendants()) do
				if part:IsA("BasePart") then
					part.CanCollide = false
					part.Massless = true
				end
			end
		elseif desc:IsA("Motor6D") and desc.Part0 and desc.Part1 then
			if desc.Name ~= "Root" and desc.Name ~= "RootJoint" and desc.Part0.Name ~= "HumanoidRootPart" then
				local att0 = Instance.new("Attachment")
				att0.Name = "RagdollAtt0_" .. desc.Name
				att0.CFrame = desc.C0
				att0.Parent = desc.Part0

				local att1 = Instance.new("Attachment")
				att1.Name = "RagdollAtt1_" .. desc.Name
				att1.CFrame = desc.C1
				att1.Parent = desc.Part1

				local socket = Instance.new("BallSocketConstraint")
				socket.Name = "RagdollSocket_" .. desc.Name
				socket.Attachment0 = att0
				socket.Attachment1 = att1
				socket.LimitsEnabled = true
				socket.UpperAngle = 55
				socket.TwistLimitsEnabled = true
				socket.TwistLowerAngle = -35
				socket.TwistUpperAngle = 35
				socket.Enabled = false
				socket.Parent = desc.Part0

				table.insert(ragdollMotors, desc)
				table.insert(ragdollConstraints, socket)
			end
		end
	end
end

local function setRagdollEnabled(enabled: boolean)
	if not npcModel or not humanoid or not rootPart then
		return
	end

	isRagdolled = enabled
	for _, motor in ipairs(ragdollMotors) do
		if motor.Parent then
			motor.Enabled = not enabled
		end
	end
	for _, socket in ipairs(ragdollConstraints) do
		if socket.Parent then
			socket.Enabled = enabled
		end
	end

	for _, part in ipairs(npcModel:GetChildren()) do
		if part:IsA("BasePart") and part ~= rootPart then
			part.CanCollide = enabled
		end
	end

	if enabled then
		humanoid.WalkSpeed = 0
		humanoid.PlatformStand = true
		pcall(function()
			humanoid:ChangeState(Enum.HumanoidStateType.Physics)
		end)
	else
		humanoid.PlatformStand = false
		pcall(function()
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end)
		humanoid.WalkSpeed = if activeCycle == 1 then getActiveCycle1WalkSpeed() else getActiveCycle2WalkSpeed()
	end

	updateAnimationState()
end

local function attachAvatarHud()
	if not npcModel or not rootPart then
		return
	end

	local existingHl = npcModel:FindFirstChildOfClass("Highlight")
	if existingHl then
		existingHl:Destroy()
	end
	highlight = Instance.new("Highlight")
	highlight.FillTransparency = 0.85
	highlight.OutlineColor = Color3.fromRGB(0, 255, 255)
	highlight.Enabled = false
	highlight.Parent = npcModel

	local head = npcModel:FindFirstChild("Head") :: BasePart?
	local attachTarget: BasePart = head or rootPart
	local oldGui = attachTarget:FindFirstChild("BrainrotStatusGui")
	if oldGui then
		oldGui:Destroy()
	end

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "BrainrotStatusGui"
	billboard.Size = UDim2.new(0, 190, 0, 54)
	billboard.StudsOffset = Vector3.new(0, 3.2, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = attachTarget

	local container = Instance.new("Frame")
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundColor3 = Color3.fromRGB(15, 18, 30)
	container.BackgroundTransparency = 0.25
	container.BorderSizePixel = 0
	container.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = container

	statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, -8, 0.55, 0)
	statusLabel.Position = UDim2.new(0, 4, 0, 2)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.GothamBold
	statusLabel.TextScaled = true
	statusLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	statusLabel.Text = "BRAINROT IA"
	statusLabel.Parent = container

	local hpBg = Instance.new("Frame")
	hpBg.Size = UDim2.new(0.9, 0, 0.26, 0)
	hpBg.Position = UDim2.new(0.05, 0, 0.65, 0)
	hpBg.BackgroundColor3 = Color3.fromRGB(50, 50, 65)
	hpBg.BorderSizePixel = 0
	hpBg.Parent = container

	hpFill = Instance.new("Frame")
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = Color3.fromRGB(45, 230, 125)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpBg
end

local function buildFallbackHumanoidDescription(): HumanoidDescription
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = Color3.fromRGB(255, 210, 155)
	desc.TorsoColor = Color3.fromRGB(0, 170, 255)
	desc.LeftArmColor = Color3.fromRGB(255, 210, 155)
	desc.RightArmColor = Color3.fromRGB(255, 210, 155)
	desc.LeftLegColor = Color3.fromRGB(35, 45, 70)
	desc.RightLegColor = Color3.fromRGB(35, 45, 70)
	return desc
end

local function resolveTargetUserId(): (number, boolean)
	if GameConfig.PROTAGONIST_USER_ID and GameConfig.PROTAGONIST_USER_ID > 0 then
		return GameConfig.PROTAGONIST_USER_ID, true
	end
	local firstPlayer = Players:GetPlayers()[1]
	if firstPlayer and firstPlayer.UserId > 0 then
		return firstPlayer.UserId, true
	end
	return GameConfig.FALLBACK_HUMANOID_USER_ID, false
end

local function applyRealDescriptionToExistingRig(userId: number)
	if not humanoid then
		return
	end
	local okDesc, desc = pcall(function()
		return Players:GetHumanoidDescriptionFromUserId(userId)
	end)
	if okDesc and desc then
		local okApply = pcall(function()
			humanoid:ApplyDescriptionAsync(desc)
		end)
		if okApply then
			setupRagdollRig()
			attachAvatarHud()
			print(string.format("[ProtagonistAI] Applied real R15 HumanoidDescription for UserId %d.", userId))
		end
	end
end

local function spawnRealAvatar(spawnCFrame: CFrame)
	local existing = Workspace:FindFirstChild("BrainrotProtagonist")
	if existing then
		existing:Destroy()
	end

	local targetUserId, wasExplicitOrPlayer = resolveTargetUserId()
	local loadedDesc: HumanoidDescription? = nil

	local okDesc, descResult = pcall(function()
		return Players:GetHumanoidDescriptionFromUserId(targetUserId)
	end)
	if okDesc and descResult then
		loadedDesc = descResult
	else
		warn(string.format("[ProtagonistAI] Falha ao buscar HumanoidDescription (UserId %d), usando fallback R15 humanoide.", targetUserId))
		loadedDesc = buildFallbackHumanoidDescription()
	end

	local okModel, modelResult = pcall(function()
		return Players:CreateHumanoidModelFromDescription(loadedDesc :: HumanoidDescription, Enum.HumanoidRigType.R15)
	end)
	if not okModel or not modelResult then
		modelResult = Players:CreateHumanoidModelFromDescription(buildFallbackHumanoidDescription(), Enum.HumanoidRigType.R15)
	end

	npcModel = modelResult :: Model
	npcModel.Name = "BrainrotProtagonist"

	-- Remove default Animate/Health scripts so ProtagonistAI controls R15 Sprint + Ragdoll cleanly
	for _, child in ipairs(npcModel:GetChildren()) do
		if child:IsA("Script") or child:IsA("LocalScript") then
			child:Destroy()
		end
	end

	humanoid = npcModel:WaitForChild("Humanoid") :: Humanoid
	rootPart = npcModel:WaitForChild("HumanoidRootPart") :: BasePart
	npcModel.PrimaryPart = rootPart

	humanoid.MaxHealth = GameConfig.PROTAGONIST_MAX_HP
	humanoid.Health = GameConfig.PROTAGONIST_MAX_HP
	humanoid.WalkSpeed = GameConfig.BASE_WALK_SPEED
	humanoid.JumpPower = 55
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

	npcModel:PivotTo(spawnCFrame)
	npcModel.Parent = Workspace

	setupRagdollRig()
	attachAvatarHud()
	setupAnimations()

	print(string.format("[ProtagonistAI] Real R15 Avatar spawned (UserId: %d).", targetUserId))

	-- If PROTAGONIST_USER_ID == 0 and no player was connected yet at server boot, swap to connecting player's real avatar
	if not wasExplicitOrPlayer then
		Players.PlayerAdded:Once(function(player: Player)
			if player.UserId > 0 and GameConfig.PROTAGONIST_USER_ID == 0 then
				task.spawn(function()
					applyRealDescriptionToExistingRig(player.UserId)
				end)
			end
		end)
	end

	lastProgressPos = spawnCFrame.Position
	lastProgressTime = os.clock()
end

local function spawnLightningVfx(targetPos: Vector3)
	local bolt = Instance.new("Part")
	bolt.Name = "AntiStuckLightning"
	bolt.Anchored = true
	bolt.CanCollide = false
	bolt.Material = Enum.Material.Neon
	bolt.Color = Color3.fromRGB(115, 235, 255)
	bolt.Size = Vector3.new(1.8, 55, 1.8)
	bolt.CFrame = CFrame.new(targetPos + Vector3.new(0, 27, 0))
	bolt.Parent = Workspace
	Debris:AddItem(bolt, 0.35)
end

function ProtagonistAI.setStage(stage: number)
	currentStage = math.clamp(stage, 1, GameConfig.CYCLE1_STAGES)
end

function ProtagonistAI.getCurrentStage(): number
	return currentStage
end

function ProtagonistAI.setStageChangeHandler(callback: ((newStage: number, enteredCycle2: boolean) -> ())?)
	onStageChangeCallback = callback
end

function ProtagonistAI.setFinishCountdownCompleteHandler(callback: ((completedStage: number, overflowBlocks: number) -> ())?)
	onCountdownCompleteCallback = callback
end

function ProtagonistAI.isFinishCountdownActive(): boolean
	return isFinishCountdownActive
end

function ProtagonistAI.grantSpeedAura(bonusSpeed: number, durationSec: number)
	speedAuraBonus = math.max(speedAuraBonus, bonusSpeed)
	speedAuraUntil = math.max(speedAuraUntil, os.clock() + durationSec)
	if humanoid and not isTimeFrozen and not isFinishCountdownActive and not isRagdolled then
		humanoid.WalkSpeed = if activeCycle == 1 then getActiveCycle1WalkSpeed() else getActiveCycle2WalkSpeed()
		updateAnimationState()
	end
end

function ProtagonistAI.startFinishCountdown(stageOverride: number?)
	if activeCycle ~= 1 or isFinishCountdownActive or isTimeFrozen or isRagdolled or not rootPart or not humanoid then
		return
	end

	local stageNum = stageOverride or currentStage
	currentStage = stageNum
	isFinishCountdownActive = true
	isNearMiss = true
	finishCountdownRemaining = GameConfig.FINISH_COUNTDOWN_SECONDS
	finishCountdownToken += 1
	local myToken = finishCountdownToken

	currentBlock = GameConfig.CYCLE1_TOTAL_BLOCKS
	MapBuilder.lightBlocksUpTo(GameConfig.CYCLE1_TOTAL_BLOCKS)

	local summitCF = MapBuilder.getCFrameForBlock(GameConfig.CYCLE1_TOTAL_BLOCKS)
	teleportRootToCFrame(summitCF)
	rootPart.Anchored = true
	humanoid.WalkSpeed = 0
	humanoid:MoveTo(summitCF.Position)
	updateAnimationState()

	if highlight then
		highlight.Enabled = true
		highlight.OutlineColor = Color3.fromRGB(255, 215, 0)
	end
	if statusLabel then
		statusLabel.Text = string.format("⏳ TOPO! %ds", finishCountdownRemaining)
	end
	if hpFill then
		hpFill.Size = UDim2.fromScale(1, 1)
		hpFill.BackgroundColor3 = Color3.fromRGB(255, 210, 50)
	end

	lastProgressPos = summitCF.Position
	lastProgressTime = os.clock()

	fireBroadcastEvent("CountdownUpdate", {
		active = true,
		remaining = finishCountdownRemaining,
		total = GameConfig.FINISH_COUNTDOWN_SECONDS,
		stage = stageNum,
	})

	task.spawn(function()
		for sec = GameConfig.FINISH_COUNTDOWN_SECONDS - 1, 0, -1 do
			task.wait(1.0)
			if finishCountdownToken ~= myToken or not isFinishCountdownActive or activeCycle ~= 1 then
				return
			end
			finishCountdownRemaining = sec
			if statusLabel then
				statusLabel.Text = string.format("⏳ TOPO! %ds", sec)
			end
			fireBroadcastEvent("CountdownUpdate", {
				active = true,
				remaining = sec,
				total = GameConfig.FINISH_COUNTDOWN_SECONDS,
				stage = stageNum,
			})
		end

		if finishCountdownToken ~= myToken or not isFinishCountdownActive or activeCycle ~= 1 then
			return
		end

		-- Full 12 seconds survived unbroken -> complete stage (carrying over any buffered overflow)
		local overflow = pendingOverflowBlocks
		pendingOverflowBlocks = 0
		isFinishCountdownActive = false
		finishCountdownRemaining = 0
		if highlight then
			highlight.Enabled = false
		end
		if rootPart and not isTimeFrozen then
			rootPart.Anchored = false
		end
		if humanoid and not isTimeFrozen then
			humanoid.WalkSpeed = getActiveCycle1WalkSpeed()
		end
		updateAnimationState()

		fireBroadcastEvent("CountdownComplete", {
			stage = stageNum,
		})

		if onCountdownCompleteCallback then
			onCountdownCompleteCallback(stageNum, overflow)
		end
	end)
end

function ProtagonistAI.cancelFinishCountdown(donor: string?, dropBlocks: number?, keepFrozen: boolean?): boolean
	if not isFinishCountdownActive then
		return false
	end

	pendingOverflowBlocks = 0
	isFinishCountdownActive = false
	finishCountdownRemaining = 0
	finishCountdownToken += 1

	if highlight then
		highlight.Enabled = false
	end

	local shouldRemainFrozen = (keepFrozen == true) or isTimeFrozen
	if rootPart then
		rootPart.Anchored = shouldRemainFrozen
	end
	if humanoid then
		humanoid.WalkSpeed = if shouldRemainFrozen then 0 else getActiveCycle1WalkSpeed()
	end
	updateAnimationState()

	local dropAmount = math.max(
		math.abs(dropBlocks or GameConfig.COUNTDOWN_BREAK_MIN_DROP_BLOCKS),
		GameConfig.COUNTDOWN_BREAK_MIN_DROP_BLOCKS
	)
	fireBroadcastEvent("CountdownBroken", {
		donor = donor or "Chat",
		drop = dropAmount,
	})

	lastProgressTime = os.clock()
	return true
end

local function syncCycle1BlockProgress()
	if activeCycle ~= 1 or not rootPart or isFinishCountdownActive or isTimeFrozen then
		return
	end
	if os.clock() - lastRecedeTime < 0.2 then
		return
	end

	local contBlock = MapBuilder.getContinuousBlockFromPosition(rootPart.Position)
	local forwardBlock = math.clamp(math.floor(contBlock + 0.35), 0, GameConfig.CYCLE1_TOTAL_BLOCKS)

	if forwardBlock > currentBlock and not isRagdolled then
		currentBlock = forwardBlock
		MapBuilder.lightBlocksUpTo(currentBlock)
		if currentBlock >= GameConfig.CYCLE1_TOTAL_BLOCKS then
			ProtagonistAI.startFinishCountdown(currentStage)
			return
		end
	elseif contBlock < currentBlock - RECEDE_HYSTERESIS_BLOCKS then
		local loweredBlock = math.clamp(math.floor(contBlock + 0.25), 0, GameConfig.CYCLE1_TOTAL_BLOCKS)
		if loweredBlock < currentBlock then
			currentBlock = loweredBlock
			MapBuilder.resetBlocksAheadOf(currentBlock)
		end
	end
end

local function handlePlateTouched(blockIndex: number)
	if activeCycle ~= 1 or isTimeFrozen or isFinishCountdownActive or isRagdolled or not rootPart then
		return
	end
	if os.clock() - lastRecedeTime < 0.25 then
		return
	end

	local contBlock = MapBuilder.getContinuousBlockFromPosition(rootPart.Position)
	-- Ignore stale physics Touched callbacks far from current helical position
	if math.abs(blockIndex - contBlock) > 3.0 then
		return
	end

	if blockIndex > currentBlock then
		currentBlock = blockIndex
		MapBuilder.lightBlocksUpTo(currentBlock)
		if currentBlock >= GameConfig.CYCLE1_TOTAL_BLOCKS then
			ProtagonistAI.startFinishCountdown(currentStage)
		end
	elseif blockIndex == currentBlock then
		MapBuilder.lightBlock(blockIndex, true)
	end
end

local function moveAlongPath(destination: Vector3)
	if not humanoid or not rootPart or isTimeFrozen or isRagdolled then
		return
	end

	local path = PathfindingService:CreatePath({
		AgentRadius = 1.8,
		AgentHeight = 5.5,
		AgentCanJump = true,
	})

	local ok = pcall(function()
		path:ComputeAsync(rootPart.Position, destination)
	end)

	if ok and path.Status == Enum.PathStatus.Success then
		local pts = path:GetWaypoints()
		for i = 2, #pts do
			if isTimeFrozen or isRagdolled or activeCycle == 1 then
				return
			end
			local wp = pts[i]
			if wp.Action == Enum.PathWaypointAction.Jump then
				humanoid.Jump = true
			end
			humanoid:MoveTo(wp.Position)
			humanoid.MoveToFinished:Wait()
			if isTimeFrozen or isRagdolled or activeCycle == 1 then
				return
			end
			if (rootPart.Position - destination).Magnitude < 6 then
				break
			end
		end
	else
		humanoid:MoveTo(destination)
		task.wait(0.8)
	end
end

local function stepCycle1SpiralSprint()
	if not humanoid or not rootPart or isTimeFrozen or isFinishCountdownActive or isRagdolled then
		return
	end

	syncCycle1BlockProgress()
	if isFinishCountdownActive then
		return
	end

	-- Stream continuous carrot target along the helix centerline ahead of the protagonist
	local contBlock = MapBuilder.getContinuousBlockFromPosition(rootPart.Position)
	local targetBlockFloat = math.min(
		GameConfig.CYCLE1_TOTAL_BLOCKS,
		math.max(contBlock, currentBlock) + SPIRAL_LOOKAHEAD_BLOCKS
	)
	local targetPos = MapBuilder.getPositionForBlock(targetBlockFloat)
	humanoid:MoveTo(targetPos)
end

function ProtagonistAI.init(mapData: { skyWaypoints: { Vector3 }, arenaPatrolPoints: { Vector3 } })
	skyWaypoints = mapData.skyWaypoints
	arenaPatrolPoints = mapData.arenaPatrolPoints
	spawnRealAvatar(MapBuilder.getCFrameForBlock(0))
	MapBuilder.setOnPlateTouched(handlePlateTouched)

	-- Continuous movement loop (Cycle 1 fluid spiral sprint, Cycle 2 PathfindingService arena patrol)
	task.spawn(function()
		while true do
			if isTimeFrozen or isFinishCountdownActive or isRagdolled or not rootPart or not humanoid then
				task.wait(0.12)
				continue
			end

			if activeCycle == 1 then
				stepCycle1SpiralSprint()
				task.wait(CYCLE1_MOVE_TICK)
			else
				local target = arenaPatrolPoints[math.clamp(arenaWaypointIndex, 1, #arenaPatrolPoints)]
				if target then
					moveAlongPath(target)
					arenaWaypointIndex = (arenaWaypointIndex % #arenaPatrolPoints) + 1
				end
				task.wait(0.1)
			end
		end
	end)

	-- Telemetry, Animation sync, Near-Miss & Anti-Stuck 8s watchdog loop
	task.spawn(function()
		while true do
			task.wait(0.25)
			if not rootPart or not humanoid then
				continue
			end

			if activeCycle == 1 then
				if isFinishCountdownActive then
					isNearMiss = true
					humanoid.WalkSpeed = 0
					statusLabel.Text = string.format("⏳ TOPO! %ds", finishCountdownRemaining)
					hpFill.Size = UDim2.fromScale(1, 1)
					hpFill.BackgroundColor3 = Color3.fromRGB(255, 210, 50)
				elseif isRagdolled then
					syncCycle1BlockProgress()
					humanoid.WalkSpeed = 0
					statusLabel.Text = string.format("💥 RAGDOLL! %d/%d", currentBlock, GameConfig.CYCLE1_TOTAL_BLOCKS)
				else
					syncCycle1BlockProgress()
					if not isFinishCountdownActive then
						local pct = currentBlock / GameConfig.CYCLE1_TOTAL_BLOCKS
						if pct >= GameConfig.NEAR_MISS_CLIMB_MIN and pct < GameConfig.NEAR_MISS_CLIMB_MAX then
							isNearMiss = true
							humanoid.WalkSpeed = getActiveCycle1WalkSpeed()
							statusLabel.Text = "⚠️ QUASE LÁ!"
						else
							isNearMiss = false
							humanoid.WalkSpeed = getActiveCycle1WalkSpeed()
							statusLabel.Text = string.format("FASE %d • %d/%d", currentStage, currentBlock, GameConfig.CYCLE1_TOTAL_BLOCKS)
						end
						hpFill.Size = UDim2.fromScale(math.clamp(pct, 0.04, 1), 1)
						hpFill.BackgroundColor3 = Color3.fromRGB(55, 205, 255)
					end
				end
			else
				local hpPct = math.clamp(humanoid.Health / math.max(1, humanoid.MaxHealth), 0, 1)
				if os.clock() < clutchUntil then
					isNearMiss = true
					highlight.Enabled = true
					highlight.OutlineColor = Color3.fromRGB(255, 45, 45)
					statusLabel.Text = "🔥 1% HP CLUTCH!"
				else
					isNearMiss = hpPct <= 0.15 and humanoid.Health > 0
					highlight.Enabled = isNearMiss
					statusLabel.Text = string.format("HP: %d/%d", math.ceil(humanoid.Health), humanoid.MaxHealth)
				end
				humanoid.WalkSpeed = getActiveCycle2WalkSpeed()
				hpFill.Size = UDim2.fromScale(math.max(0.02, hpPct), 1)
				hpFill.BackgroundColor3 = if hpPct <= 0.2
					then Color3.fromRGB(255, 55, 55)
					else Color3.fromRGB(45, 230, 125)
			end

			updateAnimationState()

			-- Anti-stuck 8s check (PLAN.md §3) — paused during TimeFreeze, Ragdoll & 12s summit countdown
			if not isTimeFrozen and not isFinishCountdownActive and not isRagdolled then
				local moved = (rootPart.Position - lastProgressPos).Magnitude
				if moved >= GameConfig.ANTI_STUCK_MIN_DISTANCE then
					lastProgressPos = rootPart.Position
					lastProgressTime = os.clock()
				elseif os.clock() - lastProgressTime >= GameConfig.ANTI_STUCK_SECONDS then
					spawnLightningVfx(rootPart.Position)
					if activeCycle == 1 then
						local nextBlock = math.min(
							GameConfig.CYCLE1_TOTAL_BLOCKS,
							currentBlock + GameConfig.ANTI_STUCK_DASH_BLOCKS
						)
						currentBlock = nextBlock
						teleportRootToCFrame(MapBuilder.getCFrameForBlock(nextBlock))
						MapBuilder.lightBlocksUpTo(nextBlock)
						if nextBlock >= GameConfig.CYCLE1_TOTAL_BLOCKS then
							ProtagonistAI.startFinishCountdown(currentStage)
						end
					else
						local dashTarget = arenaPatrolPoints[math.random(1, #arenaPatrolPoints)]
						teleportRootToCFrame(CFrame.new(dashTarget))
					end
					lastProgressPos = rootPart.Position
					lastProgressTime = os.clock()
				end
			else
				lastProgressTime = os.clock()
			end
		end
	end)
end

function ProtagonistAI.setCycle(cycle: number)
	-- Abort any active summit countdown cleanly when changing cycle/stage
	if isFinishCountdownActive then
		isFinishCountdownActive = false
		finishCountdownRemaining = 0
		finishCountdownToken += 1
		fireBroadcastEvent("CountdownUpdate", {
			active = false,
			remaining = 0,
			total = GameConfig.FINISH_COUNTDOWN_SECONDS,
			stage = currentStage,
		})
	end

	pendingOverflowBlocks = 0
	ragdollToken += 1
	if isRagdolled then
		setRagdollEnabled(false)
	end

	activeCycle = cycle
	isNearMiss = false
	clutchUsed = false
	clutchUntil = 0
	if highlight then
		highlight.Enabled = false
	end
	if rootPart then
		rootPart.Anchored = isTimeFrozen
	end

	if cycle == 1 then
		currentBlock = 0
		lastRecedeTime = os.clock()
		humanoid.MaxHealth = GameConfig.PROTAGONIST_MAX_HP
		humanoid.Health = GameConfig.PROTAGONIST_MAX_HP
		humanoid.WalkSpeed = getActiveCycle1WalkSpeed()
		local startCF = MapBuilder.getCFrameForBlock(0)
		teleportRootToCFrame(startCF)
		-- Cancel any in-flight MoveTo (e.g. BossArena MoveToFinished:Wait()) and clear stale targets
		humanoid:MoveTo(startCF.Position)
		MapBuilder.resetBlocksAheadOf(0)
	else
		arenaWaypointIndex = 1
		humanoid.MaxHealth = GameConfig.PROTAGONIST_MAX_HP
		humanoid.Health = GameConfig.PROTAGONIST_MAX_HP
		humanoid.WalkSpeed = getActiveCycle2WalkSpeed()
		local arenaCenter = MapBuilder.getArenaCenter()
		teleportRootToCFrame(CFrame.new(arenaCenter))
		-- Clear any stale Cycle 1 spiral MoveTo target while Path:ComputeAsync runs
		humanoid:MoveTo(arenaCenter)
	end
	updateAnimationState()
	lastProgressPos = rootPart.Position
	lastProgressTime = os.clock()
end

function ProtagonistAI.pushBlocks(
	delta: number,
	donor: string?,
	options: { skipCountdown: boolean?, fromRagdoll: boolean? }?
)
	if not rootPart or activeCycle ~= 1 then
		return
	end

	local skipCountdown = options ~= nil and options.skipCountdown == true
	local blocksPerStage = GameConfig.CYCLE1_TOTAL_BLOCKS
	local totalStages = GameConfig.CYCLE1_STAGES

	if delta > 0 then
		if skipCountdown then
			-- Gigachad VIP (+3000): cross path boundaries immediately without 12s wait
			if isFinishCountdownActive then
				isFinishCountdownActive = false
				finishCountdownRemaining = 0
				finishCountdownToken += 1
				fireBroadcastEvent("CountdownComplete", { stage = currentStage })
				if highlight then
					highlight.Enabled = false
				end
				if rootPart and not isTimeFrozen then
					rootPart.Anchored = false
				end
			end
			pendingOverflowBlocks = 0

			local totalGlobal = (currentStage - 1) * blocksPerStage + currentBlock + delta
			local maxGlobal = totalStages * blocksPerStage
			if totalGlobal >= maxGlobal then
				currentBlock = blocksPerStage
				MapBuilder.lightBlocksUpTo(blocksPerStage)
				if onStageChangeCallback then
					onStageChangeCallback(totalStages, true)
				end
				return
			end

			local newStage = math.floor(totalGlobal / blocksPerStage) + 1
			local newBlock = totalGlobal % blocksPerStage
			if newStage ~= currentStage then
				currentStage = newStage
				if onStageChangeCallback then
					onStageChangeCallback(newStage, false)
				end
				MapBuilder.resetBlocksAheadOf(0)
			end

			currentBlock = newBlock
			local targetCF = MapBuilder.getCFrameForBlock(newBlock)
			teleportRootToCFrame(targetCF)
			MapBuilder.lightBlocksUpTo(newBlock)
			lastProgressPos = targetCF.Position
			lastProgressTime = os.clock()

			if humanoid and not isTimeFrozen and not isRagdolled then
				humanoid.WalkSpeed = getActiveCycle1WalkSpeed()
				local lookAhead = math.min(blocksPerStage, newBlock + SPIRAL_LOOKAHEAD_BLOCKS)
				humanoid:MoveTo(MapBuilder.getPositionForBlock(lookAhead))
				updateAnimationState()
			end
			return
		end

		-- Standard positive push: if crossing 1500, buffer overflow and hold for 12s summit countdown
		local rawTarget = currentBlock + delta
		if rawTarget >= blocksPerStage then
			pendingOverflowBlocks = math.max(0, rawTarget - blocksPerStage)
			currentBlock = blocksPerStage
			local summitCF = MapBuilder.getCFrameForBlock(blocksPerStage)
			teleportRootToCFrame(summitCF)
			MapBuilder.lightBlocksUpTo(blocksPerStage)
			lastProgressPos = summitCF.Position
			lastProgressTime = os.clock()
			if not isFinishCountdownActive and not isTimeFrozen then
				ProtagonistAI.startFinishCountdown(currentStage)
			end
			return
		end

		currentBlock = rawTarget
		local targetCF = MapBuilder.getCFrameForBlock(rawTarget)
		teleportRootToCFrame(targetCF)
		MapBuilder.lightBlocksUpTo(rawTarget)
		lastProgressPos = targetCF.Position
		lastProgressTime = os.clock()

		if humanoid and not isTimeFrozen and not isFinishCountdownActive and not isRagdolled then
			local lookAhead = math.min(blocksPerStage, rawTarget + SPIRAL_LOOKAHEAD_BLOCKS)
			humanoid:MoveTo(MapBuilder.getPositionForBlock(lookAhead))
		end
		return
	end

	-- Negative push (Sabotage / Multi-stage regression)
	local effectiveDelta = delta
	if effectiveDelta < 0 and isFinishCountdownActive then
		effectiveDelta = math.min(effectiveDelta, -GameConfig.COUNTDOWN_BREAK_MIN_DROP_BLOCKS)
		ProtagonistAI.cancelFinishCountdown(donor, math.abs(effectiveDelta), false)
	end
	pendingOverflowBlocks = 0

	local prevStage = currentStage
	local totalGlobal = math.max(0, (currentStage - 1) * blocksPerStage + currentBlock + effectiveDelta)
	local newStage = math.clamp(math.floor(totalGlobal / blocksPerStage) + 1, 1, totalStages)
	local newBlock = totalGlobal % blocksPerStage

	lastRecedeTime = os.clock()

	if newStage ~= prevStage then
		currentStage = newStage
		if onStageChangeCallback then
			onStageChangeCallback(newStage, false)
		end
		-- Revert path LEDs cleanly to match regression position on the previous sky stage
		MapBuilder.resetBlocksAheadOf(0)
		if newBlock > 0 then
			MapBuilder.lightBlocksUpTo(newBlock)
		end
	else
		MapBuilder.resetBlocksAheadOf(newBlock)
	end

	currentBlock = newBlock
	local targetCF = MapBuilder.getCFrameForBlock(newBlock)
	teleportRootToCFrame(targetCF)
	lastProgressPos = targetCF.Position
	lastProgressTime = os.clock()

	if humanoid and not isTimeFrozen and not isFinishCountdownActive and not isRagdolled then
		humanoid.WalkSpeed = getActiveCycle1WalkSpeed()
		local lookAhead = math.min(blocksPerStage, newBlock + SPIRAL_LOOKAHEAD_BLOCKS)
		humanoid:MoveTo(MapBuilder.getPositionForBlock(lookAhead))
		updateAnimationState()
	end
end

function ProtagonistAI.applySabotageImpact(
	blocksDelta: number,
	donor: string?,
	ragdollDuration: number?,
	impulseSpeed: number?
)
	if not rootPart or not humanoid then
		return
	end

	local dropDur = math.clamp(ragdollDuration or 0.85, 0.35, 2.2)
	local speed = math.clamp(impulseSpeed or 70, 30, 160)

	if activeCycle == 1 and isFinishCountdownActive then
		ProtagonistAI.cancelFinishCountdown(donor, math.max(math.abs(blocksDelta), GameConfig.COUNTDOWN_BREAK_MIN_DROP_BLOCKS), false)
	end

	ragdollToken += 1
	local myToken = ragdollToken

	local refCF = if activeCycle == 1
		then MapBuilder.getCFrameForBlock(currentBlock)
		else rootPart.CFrame
	local backwardDir = -refCF.LookVector

	setRagdollEnabled(true)
	rootPart.Anchored = false
	rootPart.AssemblyLinearVelocity = backwardDir * speed + Vector3.new(0, 24, 0)
	rootPart.AssemblyAngularVelocity = Vector3.new(
		math.random(-7, 7),
		math.random(-5, 5),
		math.random(-7, 7)
	)

	task.delay(dropDur, function()
		if ragdollToken ~= myToken then
			return
		end
		setRagdollEnabled(false)
		if activeCycle == 1 then
			ProtagonistAI.pushBlocks(blocksDelta, donor, { fromRagdoll = true })
		end
	end)
end

function ProtagonistAI.applyDamage(amount: number)
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	if rootPart:FindFirstChildOfClass("ForceField") then
		return
	end

	local nextHp = humanoid.Health - math.abs(amount)
	if os.clock() < clutchUntil then
		humanoid.Health = math.max(1, nextHp)
		return
	end

	if nextHp <= 0 and not clutchUsed then
		clutchUsed = true
		clutchUntil = os.clock() + GameConfig.NEAR_MISS_CLUTCH_DURATION
		humanoid.Health = 1
		return
	end

	humanoid.Health = math.max(0, nextHp)
end

function ProtagonistAI.heal(amount: number, grantShield: boolean?)
	if not humanoid or not rootPart then
		return
	end
	humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + math.abs(amount))
	if grantShield then
		local ff = Instance.new("ForceField")
		ff.Visible = true
		ff.Parent = rootPart
		Debris:AddItem(ff, 6)
	end
end

function ProtagonistAI.setFrozen(frozen: boolean)
	isTimeFrozen = frozen
	local shouldStayFrozen = frozen or isFinishCountdownActive
	if rootPart then
		rootPart.Anchored = shouldStayFrozen
	end
	if humanoid then
		humanoid.WalkSpeed = if shouldStayFrozen
			then 0
			elseif activeCycle == 1 then getActiveCycle1WalkSpeed()
			else getActiveCycle2WalkSpeed()
	end
	updateAnimationState()
end

function ProtagonistAI.getRootPart(): BasePart
	return rootPart
end

function ProtagonistAI.getModel(): Model
	return npcModel
end

function ProtagonistAI.getTelemetry()
	return {
		cycle = activeCycle,
		stage = currentStage,
		currentBlock = currentBlock,
		totalBlocks = GameConfig.CYCLE1_TOTAL_BLOCKS,
		progressPct = math.round((currentBlock / GameConfig.CYCLE1_TOTAL_BLOCKS) * 100),
		hp = if humanoid then math.ceil(humanoid.Health) else 0,
		maxHp = if humanoid then humanoid.MaxHealth else GameConfig.PROTAGONIST_MAX_HP,
		isNearMiss = isNearMiss or isFinishCountdownActive,
		isTimeFrozen = isTimeFrozen,
		isFinishCountdownActive = isFinishCountdownActive,
		finishCountdownRemaining = finishCountdownRemaining,
	}
end

return ProtagonistAI
