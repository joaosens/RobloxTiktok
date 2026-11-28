local Debris = game:GetService("Debris")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))
local SoundManager = require(script.Parent:WaitForChild("SoundManager"))

local PHYS = GameConfig.PHYSICS
local MULT = GameConfig.MULTIPLIERS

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
local isRecoveringFromRagdoll = false
local isBeingDragged = false

local ragdollToken = 0
local dragToken = 0

local activeDragConn: RBXScriptConnection? = nil
local activeDragTween: Tween? = nil
local activeDragLinearVel: LinearVelocity? = nil
local activeDragAlignOrient: AlignOrientation? = nil
local activeDragVal: NumberValue? = nil
local activeDragCleanupCb: (() -> ())? = nil

local activeRagdollConn: RBXScriptConnection? = nil
local activeRagdollForce: VectorForce? = nil
local activeRagdollCleanupCb: (() -> ())? = nil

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
local onPathCompleteCallback: ((completedStage: number, pos: Vector3) -> ())? = nil

local lastProgressPos = Vector3.zero
local lastProgressTime = os.clock()
local lastRecedeTime = 0

local SPIRAL_LOOKAHEAD_BLOCKS = PHYS.SPIRAL_LOOKAHEAD_BLOCKS
local CYCLE1_MOVE_TICK = PHYS.CYCLE1_MOVE_TICK
local RECEDE_HYSTERESIS_BLOCKS = PHYS.RECEDE_HYSTERESIS_BLOCKS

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

local function ensurePhysicsAttachment(): Attachment?
	if not rootPart then
		return nil
	end
	local att = rootPart:FindFirstChild("BrainrotPhysicsAtt")
	if att and att:IsA("Attachment") then
		return att
	end
	local newAtt = Instance.new("Attachment")
	newAtt.Name = "BrainrotPhysicsAtt"
	newAtt.Parent = rootPart
	return newAtt
end

local function getTotalCharacterMass(): number
	if not npcModel then
		return 16
	end
	local total = 0
	for _, desc in ipairs(npcModel:GetDescendants()) do
		if desc:IsA("BasePart") and not desc.Massless then
			total += desc:GetMass()
		end
	end
	if total < 2 and rootPart then
		total = rootPart.AssemblyMass
	end
	return math.max(4, total)
end

local function getActiveSpeedBonus(): number
	if os.clock() < speedAuraUntil then
		return speedAuraBonus
	end
	return 0
end

local function getActiveCycle1WalkSpeed(): number
	if isTimeFrozen or isFinishCountdownActive or isRagdolled or isBeingDragged then
		return 0
	end
	local base = if isNearMiss then GameConfig.NEAR_MISS_WALK_SPEED else GameConfig.BASE_WALK_SPEED
	return base + getActiveSpeedBonus()
end

local function getActiveCycle2WalkSpeed(): number
	if isTimeFrozen or isRagdolled or isBeingDragged then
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

local function computeTransitionDuration(blocksDelta: number): number
	return math.clamp(
		math.abs(blocksDelta) * (PHYS.TRANSITION_TIME_PER_BLOCK or 0.05),
		PHYS.TRANSITION_MIN_DURATION or 1.5,
		PHYS.TRANSITION_MAX_DURATION or 4.0
	)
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

	if isRecoveringFromRagdoll then
		if runTrack and runTrack.IsPlaying then
			runTrack:Stop(0.05)
		end
		if idleTrack then
			idleTrack.Priority = Enum.AnimationPriority.Action
			if not idleTrack.IsPlaying then
				idleTrack:Play(0.05)
			end
		end
		return
	end

	if isBeingDragged then
		if idleTrack and idleTrack.IsPlaying then
			idleTrack:Stop(0.08)
		end
		if runTrack then
			runTrack.Priority = Enum.AnimationPriority.Action
			if not runTrack.IsPlaying then
				runTrack:Play(0.05)
			end
			runTrack:AdjustSpeed(PHYS.DRAG_RUN_ANIM_SPEED or 3.2)
		end
		return
	end

	if runTrack then
		runTrack.Priority = Enum.AnimationPriority.Movement
	end
	if idleTrack then
		idleTrack.Priority = Enum.AnimationPriority.Idle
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
				socket.UpperAngle = PHYS.RAGDOLL_UPPER_ANGLE
				socket.TwistLimitsEnabled = true
				socket.TwistLowerAngle = -PHYS.RAGDOLL_TWIST_ANGLE
				socket.TwistUpperAngle = PHYS.RAGDOLL_TWIST_ANGLE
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

	if enabled then
		isRagdolled = true
		isRecoveringFromRagdoll = false

		-- CRITICAL ORDER FIX: lock Humanoid in PlatformStand + Physics BEFORE breaking Motor6D joints
		-- so legs cannot keep walking or fighting the solver ("Bonecão de Posto" bug)
		humanoid.AutoRotate = false
		humanoid.WalkSpeed = 0
		humanoid:MoveTo(rootPart.Position)
		pcall(function()
			humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Running, false)
			humanoid:SetStateEnabled(Enum.HumanoidStateType.RunningNoPhysics, false)
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
		end)
		humanoid.PlatformStand = true
		pcall(function()
			humanoid:ChangeState(Enum.HumanoidStateType.Physics)
		end)

		for _, motor in ipairs(ragdollMotors) do
			if motor.Parent then
				motor.Enabled = false
			end
		end
		for _, socket in ipairs(ragdollConstraints) do
			if socket.Parent then
				socket.Enabled = true
			end
		end
		for _, part in ipairs(npcModel:GetChildren()) do
			if part:IsA("BasePart") and part ~= rootPart then
				part.CanCollide = true
			end
		end

		updateAnimationState()
		return
	end

	-- Rebuild joints, stand upright cleanly, re-enable Humanoid states, and force Idle beat
	isRagdolled = false
	isRecoveringFromRagdoll = true

	for _, socket in ipairs(ragdollConstraints) do
		if socket.Parent then
			socket.Enabled = false
		end
	end
	for _, motor in ipairs(ragdollMotors) do
		if motor.Parent then
			motor.Enabled = true
		end
	end
	for _, part in ipairs(npcModel:GetChildren()) do
		if part:IsA("BasePart") and part ~= rootPart then
			part.CanCollide = false
		end
	end

	rootPart.AssemblyAngularVelocity = Vector3.zero
	rootPart.AssemblyLinearVelocity *= PHYS.RAGDOLL_EXIT_VEL_DAMPING

	local refCF = if activeCycle == 1
		then MapBuilder.getCFrameForBlock(currentBlock)
		else CFrame.lookAt(rootPart.Position, rootPart.Position + Vector3.new(rootPart.CFrame.LookVector.X, 0, rootPart.CFrame.LookVector.Z).Unit)
	local standPos = Vector3.new(rootPart.Position.X, math.max(rootPart.Position.Y + 0.5, refCF.Position.Y), rootPart.Position.Z)
	npcModel:PivotTo(CFrame.lookAt(standPos, standPos + Vector3.new(refCF.LookVector.X, 0, refCF.LookVector.Z)))

	pcall(function()
		humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Running, true)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.RunningNoPhysics, true)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, true)
	end)
	humanoid.PlatformStand = false
	humanoid.AutoRotate = true
	humanoid.WalkSpeed = 0
	pcall(function()
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end)

	updateAnimationState()

	local recoverToken = ragdollToken
	task.delay(PHYS.RAGDOLL_RECOVER_IDLE_SEC or 0.30, function()
		if ragdollToken ~= recoverToken or isRagdolled or not humanoid or not rootPart then
			return
		end
		isRecoveringFromRagdoll = false
		if not isTimeFrozen and not isFinishCountdownActive and not isBeingDragged then
			humanoid.WalkSpeed = if activeCycle == 1 then getActiveCycle1WalkSpeed() else getActiveCycle2WalkSpeed()
			if activeCycle == 1 then
				local lookAhead = math.min(GameConfig.CYCLE1_TOTAL_BLOCKS, currentBlock + SPIRAL_LOOKAHEAD_BLOCKS)
				humanoid:MoveTo(MapBuilder.getPositionForBlock(lookAhead))
			end
		end
		updateAnimationState()
	end)
end

local function cancelActiveDrag()
	dragToken += 1
	isBeingDragged = false
	isRecoveringFromRagdoll = false

	if activeDragConn then
		activeDragConn:Disconnect()
		activeDragConn = nil
	end
	if activeDragTween then
		activeDragTween:Cancel()
		activeDragTween = nil
	end
	if activeDragVal then
		activeDragVal:Destroy()
		activeDragVal = nil
	end
	if activeDragLinearVel then
		activeDragLinearVel:Destroy()
		activeDragLinearVel = nil
	end
	if activeDragAlignOrient then
		activeDragAlignOrient:Destroy()
		activeDragAlignOrient = nil
	end

	SoundManager.stopDragLoop()

	if humanoid then
		humanoid.AutoRotate = true
		if not isTimeFrozen and not isFinishCountdownActive and not isRagdolled then
			humanoid.WalkSpeed = if activeCycle == 1 then getActiveCycle1WalkSpeed() else getActiveCycle2WalkSpeed()
		end
	end
	updateAnimationState()

	local cb = activeDragCleanupCb
	activeDragCleanupCb = nil
	if cb then
		pcall(cb)
	end
end

local function cancelActiveRagdoll()
	ragdollToken += 1
	isRecoveringFromRagdoll = false

	if activeRagdollConn then
		activeRagdollConn:Disconnect()
		activeRagdollConn = nil
	end
	if activeRagdollForce then
		activeRagdollForce:Destroy()
		activeRagdollForce = nil
	end

	SoundManager.stopRagdollFall()

	if isRagdolled then
		setRagdollEnabled(false)
	end

	local cb = activeRagdollCleanupCb
	activeRagdollCleanupCb = nil
	if cb then
		pcall(cb)
	end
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

	-- Remove default Animate/Health scripts so ProtagonistAI controls R15 Sprint + Drag + Ragdoll cleanly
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
	humanoid.JumpPower = PHYS.JUMP_POWER
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

	npcModel:PivotTo(spawnCFrame)
	npcModel.Parent = Workspace

	ensurePhysicsAttachment()
	setupRagdollRig()
	attachAvatarHud()
	setupAnimations()

	print(string.format("[ProtagonistAI] Real R15 Avatar spawned (UserId: %d).", targetUserId))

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

function ProtagonistAI.setPathCompleteHandler(callback: ((completedStage: number, pos: Vector3) -> ())?)
	onPathCompleteCallback = callback
end

function ProtagonistAI.isFinishCountdownActive(): boolean
	return isFinishCountdownActive
end

function ProtagonistAI.grantSpeedAura(bonusSpeed: number, durationSec: number)
	speedAuraBonus = math.max(speedAuraBonus, bonusSpeed)
	speedAuraUntil = math.max(speedAuraUntil, os.clock() + durationSec)
	if humanoid and not isTimeFrozen and not isFinishCountdownActive and not isRagdolled and not isBeingDragged then
		humanoid.WalkSpeed = if activeCycle == 1 then getActiveCycle1WalkSpeed() else getActiveCycle2WalkSpeed()
		updateAnimationState()
	end
end

function ProtagonistAI.startFinishCountdown(stageOverride: number?)
	if activeCycle ~= 1 or isFinishCountdownActive or isTimeFrozen or isRagdolled or isBeingDragged or not rootPart or not humanoid then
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

		-- Full 12 seconds survived unbroken -> trigger Holy-Pillar + Respect-GTA and complete stage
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

		if onPathCompleteCallback and rootPart then
			onPathCompleteCallback(stageNum, rootPart.Position)
		end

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
	if activeCycle ~= 1 or not rootPart or isFinishCountdownActive or isTimeFrozen or isBeingDragged then
		return
	end
	if os.clock() - lastRecedeTime < PHYS.RECEDE_COOLDOWN_SEC then
		return
	end

	local contBlock = MapBuilder.getContinuousBlockFromPosition(rootPart.Position)
	local forwardBlock = math.clamp(math.floor(contBlock + 0.35), 0, GameConfig.CYCLE1_TOTAL_BLOCKS)

	if forwardBlock > currentBlock and not isRagdolled then
		currentBlock = forwardBlock
		MapBuilder.lightBlocksUpTo(currentBlock)
		SoundManager.playStepUp(rootPart.Position)
		if currentBlock >= GameConfig.CYCLE1_TOTAL_BLOCKS then
			ProtagonistAI.startFinishCountdown(currentStage)
			return
		end
	elseif contBlock < currentBlock - RECEDE_HYSTERESIS_BLOCKS then
		local loweredBlock = math.clamp(math.floor(contBlock + 0.25), 0, GameConfig.CYCLE1_TOTAL_BLOCKS)
		if loweredBlock < currentBlock then
			currentBlock = loweredBlock
			MapBuilder.resetBlocksAheadOf(currentBlock)
			SoundManager.playStepDown(rootPart.Position)
		end
	end
end

local function handlePlateTouched(blockIndex: number)
	if activeCycle ~= 1 or isTimeFrozen or isFinishCountdownActive or isRagdolled or isBeingDragged or not rootPart then
		return
	end
	if os.clock() - lastRecedeTime < PHYS.PLATE_TOUCH_COOLDOWN_SEC then
		return
	end

	local contBlock = MapBuilder.getContinuousBlockFromPosition(rootPart.Position)
	if math.abs(blockIndex - contBlock) > 3.0 then
		return
	end

	if blockIndex > currentBlock then
		currentBlock = blockIndex
		MapBuilder.lightBlocksUpTo(currentBlock)
		SoundManager.playStepUp(rootPart.Position)
		if currentBlock >= GameConfig.CYCLE1_TOTAL_BLOCKS then
			ProtagonistAI.startFinishCountdown(currentStage)
		end
	elseif blockIndex == currentBlock then
		MapBuilder.lightBlock(blockIndex, false)
	end
end

local function moveAlongPath(destination: Vector3)
	if not humanoid or not rootPart or isTimeFrozen or isRagdolled or isBeingDragged then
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
			if isTimeFrozen or isRagdolled or isBeingDragged or activeCycle == 1 then
				return
			end
			local wp = pts[i]
			if wp.Action == Enum.PathWaypointAction.Jump then
				humanoid.Jump = true
			end
			humanoid:MoveTo(wp.Position)
			humanoid.MoveToFinished:Wait()
			if isTimeFrozen or isRagdolled or isBeingDragged or activeCycle == 1 then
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
	if not humanoid or not rootPart or isTimeFrozen or isFinishCountdownActive or isRagdolled or isBeingDragged then
		return
	end

	syncCycle1BlockProgress()
	if isFinishCountdownActive then
		return
	end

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
			if isTimeFrozen or isFinishCountdownActive or isRagdolled or isRecoveringFromRagdoll or isBeingDragged or not rootPart or not humanoid then
				task.wait(0.08)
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
					humanoid.WalkSpeed = 0
					statusLabel.Text = string.format("💥 RAGDOLL! %d/%d", currentBlock, GameConfig.CYCLE1_TOTAL_BLOCKS)
				elseif isBeingDragged then
					humanoid.WalkSpeed = 0
					statusLabel.Text = string.format("⚡ ARRASTADO! %d/%d", currentBlock, GameConfig.CYCLE1_TOTAL_BLOCKS)
					hpFill.Size = UDim2.fromScale(math.clamp(currentBlock / GameConfig.CYCLE1_TOTAL_BLOCKS, 0.04, 1), 1)
					hpFill.BackgroundColor3 = Color3.fromRGB(95, 255, 175)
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

			-- Anti-stuck 8s check (paused during TimeFreeze, Ragdoll, Recovery, Drag & 12s summit countdown)
			if not isTimeFrozen and not isFinishCountdownActive and not isRagdolled and not isRecoveringFromRagdoll and not isBeingDragged then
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
	cancelActiveDrag()
	cancelActiveRagdoll()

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
		humanoid:MoveTo(startCF.Position)
		MapBuilder.resetBlocksAheadOf(0)
	else
		arenaWaypointIndex = 1
		humanoid.MaxHealth = GameConfig.PROTAGONIST_MAX_HP
		humanoid.Health = GameConfig.PROTAGONIST_MAX_HP
		humanoid.WalkSpeed = getActiveCycle2WalkSpeed()
		local arenaCenter = MapBuilder.getArenaCenter()
		teleportRootToCFrame(CFrame.new(arenaCenter))
		humanoid:MoveTo(arenaCenter)
	end
	updateAnimationState()
	lastProgressPos = rootPart.Position
	lastProgressTime = os.clock()
end

-- Smooth physical drag up the spiral using LinearVelocity + TweenService (ZERO CFrame teleports for gifts!)
function ProtagonistAI.dragBlocks(
	delta: number,
	donor: string?,
	options: {
		skipCountdown: boolean?,
		duration: number?,
		onStep: ((floatBlock: number, rootPos: Vector3) -> ())?,
		onDone: (() -> ())?,
	}?
)
	if not rootPart or not humanoid or activeCycle ~= 1 or delta <= 0 then
		if options and options.onDone then
			options.onDone()
		end
		return
	end

	cancelActiveRagdoll()
	cancelActiveDrag()

	local skipCountdown = options ~= nil and options.skipCountdown == true
	local blocksPerStage = GameConfig.CYCLE1_TOTAL_BLOCKS
	local totalStages = GameConfig.CYCLE1_STAGES
	local totalDuration = math.clamp(
		(options and options.duration) or computeTransitionDuration(delta),
		PHYS.TRANSITION_MIN_DURATION or 1.5,
		PHYS.TRANSITION_MAX_DURATION or 4.0
	)

	if skipCountdown and isFinishCountdownActive then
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
	elseif isFinishCountdownActive then
		-- At top waiting out 12s countdown: buffer extra blocks without moving past 1500
		pendingOverflowBlocks += delta
		if options and options.onDone then
			options.onDone()
		end
		return
	end

	isBeingDragged = true
	local myToken = dragToken
	activeDragCleanupCb = if options then options.onDone else nil

	local rootAtt = ensurePhysicsAttachment()
	if not rootAtt then
		cancelActiveDrag()
		return
	end

	rootPart.Anchored = false
	humanoid.PlatformStand = false
	humanoid.AutoRotate = false
	humanoid.WalkSpeed = 0
	updateAnimationState()

	local lv = Instance.new("LinearVelocity")
	lv.Name = "BrainrotDragLinearVelocity"
	lv.Attachment0 = rootAtt
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.ForceLimitMode = Enum.ForceLimitMode.Magnitude
	lv.MaxForce = PHYS.DRAG_MAX_FORCE
	lv.VectorVelocity = Vector3.zero
	lv.Parent = rootPart
	activeDragLinearVel = lv

	local ao = Instance.new("AlignOrientation")
	ao.Name = "BrainrotDragAlignOrient"
	ao.Attachment0 = rootAtt
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.RigidityEnabled = false
	ao.MaxTorque = PHYS.DRAG_ALIGN_MAX_TORQUE
	ao.Responsiveness = PHYS.DRAG_ALIGN_RESPONSIVENESS
	ao.CFrame = rootPart.CFrame
	ao.Parent = rootPart
	activeDragAlignOrient = ao

	local function finishDrag(overflowForCountdown: number?, enterCountdownAtSummit: boolean)
		if dragToken ~= myToken then
			return
		end
		local cleanup = activeDragCleanupCb
		activeDragCleanupCb = nil

		if activeDragConn then
			activeDragConn:Disconnect()
			activeDragConn = nil
		end
		if activeDragTween then
			activeDragTween:Cancel()
			activeDragTween = nil
		end
		if activeDragVal then
			activeDragVal:Destroy()
			activeDragVal = nil
		end
		if activeDragLinearVel then
			activeDragLinearVel:Destroy()
			activeDragLinearVel = nil
		end
		if activeDragAlignOrient then
			activeDragAlignOrient:Destroy()
			activeDragAlignOrient = nil
		end

		isBeingDragged = false
		SoundManager.stopDragLoop()

		if rootPart then
			local tangent = MapBuilder.getCFrameForBlock(currentBlock).LookVector
			rootPart.AssemblyLinearVelocity = tangent * GameConfig.BASE_WALK_SPEED
			rootPart.AssemblyAngularVelocity = Vector3.zero
			lastProgressPos = rootPart.Position
			lastProgressTime = os.clock()
		end
		if humanoid then
			humanoid.AutoRotate = true
			humanoid.WalkSpeed = getActiveCycle1WalkSpeed()
			if not enterCountdownAtSummit and rootPart then
				local lookAhead = math.min(blocksPerStage, currentBlock + SPIRAL_LOOKAHEAD_BLOCKS)
				humanoid:MoveTo(MapBuilder.getPositionForBlock(lookAhead))
			end
		end
		updateAnimationState()

		if cleanup then
			pcall(cleanup)
		end

		if enterCountdownAtSummit then
			pendingOverflowBlocks = math.max(0, overflowForCountdown or 0)
			if not isFinishCountdownActive and not isTimeFrozen then
				ProtagonistAI.startFinishCountdown(currentStage)
			end
		end
	end

	local function runDragSegment(fromBlock: number, toBlock: number, segDuration: number): boolean
		if dragToken ~= myToken or activeCycle ~= 1 then
			return false
		end
		local val = Instance.new("NumberValue")
		val.Name = "BrainrotDragBlockProgress"
		val.Value = fromBlock
		activeDragVal = val

		local completed = false
		local tween = TweenService:Create(
			val,
			TweenInfo.new(math.max(0.18, segDuration), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ Value = toBlock }
		)
		activeDragTween = tween

		if activeDragConn then
			activeDragConn:Disconnect()
		end
		activeDragConn = RunService.Heartbeat:Connect(function()
			if dragToken ~= myToken or not rootPart or not activeDragLinearVel or not activeDragAlignOrient then
				return
			end
			local curFloat = val.Value
			local desiredCF = MapBuilder.getCFrameForBlock(curFloat)
			local liftPos = desiredCF.Position + Vector3.new(0, PHYS.DRAG_LIFT_OFFSET_Y, 0)
			local vel = (liftPos - rootPart.Position) * PHYS.DRAG_GAIN
			if vel.Magnitude > PHYS.DRAG_MAX_VELOCITY then
				vel = vel.Unit * PHYS.DRAG_MAX_VELOCITY
			end
			activeDragLinearVel.VectorVelocity = vel
			activeDragAlignOrient.CFrame = desiredCF

			local floorBlock = math.clamp(math.floor(curFloat + 0.35), 0, blocksPerStage)
			if floorBlock > currentBlock then
				currentBlock = floorBlock
				MapBuilder.lightBlocksUpTo(currentBlock)
				SoundManager.playStepUp(rootPart.Position)
			end

			if options and options.onStep then
				options.onStep(curFloat, rootPart.Position)
			end
			if runTrack and not runTrack.IsPlaying then
				runTrack.Priority = Enum.AnimationPriority.Action
				runTrack:Play(0.05)
				runTrack:AdjustSpeed(PHYS.DRAG_RUN_ANIM_SPEED or 3.2)
			end
		end)

		tween.Completed:Connect(function()
			completed = true
		end)
		tween:Play()

		while not completed and dragToken == myToken do
			task.wait(0.03)
		end

		if activeDragConn then
			activeDragConn:Disconnect()
			activeDragConn = nil
		end
		if val.Parent then
			val:Destroy()
		end
		activeDragVal = nil
		activeDragTween = nil

		return dragToken == myToken and completed
	end

	task.spawn(function()
		local startBlock = math.max(currentBlock, MapBuilder.getContinuousBlockFromPosition(rootPart.Position))
		startBlock = math.clamp(startBlock, 0, blocksPerStage)

		if not skipCountdown then
			local rawTarget = currentBlock + delta
			local segTarget = math.min(blocksPerStage, rawTarget)
			local ok = runDragSegment(startBlock, segTarget, totalDuration)
			if not ok then
				return
			end
			currentBlock = math.clamp(math.floor(segTarget), 0, blocksPerStage)
			MapBuilder.lightBlocksUpTo(currentBlock)
			local hitSummit = (rawTarget >= blocksPerStage)
			finishDrag(rawTarget - blocksPerStage, hitSummit)
			return
		end

		-- VIP / skipCountdown drag: can smoothly span across multiple 1500-block sky stages!
		local remaining = delta
		local curStart = startBlock
		while remaining > 0 and dragToken == myToken and activeCycle == 1 do
			local roomInStage = blocksPerStage - curStart
			local stepBlocks = math.min(remaining, math.max(0, roomInStage))
			local segFraction = math.clamp(stepBlocks / math.max(1, delta), 0.15, 1.0)
			local segDuration = math.max(0.45, totalDuration * segFraction)

			if stepBlocks > 0 then
				local ok = runDragSegment(curStart, curStart + stepBlocks, segDuration)
				if not ok then
					return
				end
				remaining -= stepBlocks
			end

			local reachedBlock = curStart + stepBlocks
			if reachedBlock >= blocksPerStage - 0.5 then
				currentBlock = blocksPerStage
				MapBuilder.lightBlocksUpTo(blocksPerStage)
				if onPathCompleteCallback and rootPart then
					onPathCompleteCallback(currentStage, rootPart.Position)
				end

				if currentStage >= totalStages then
					finishDrag(0, false)
					if onStageChangeCallback then
						onStageChangeCallback(totalStages, true)
					end
					return
				end

				-- Stage wrap boundary: transition lighting cleanly to next sky stage & continue dragging overflow
				local nextStage = currentStage + 1
				currentStage = nextStage
				currentBlock = 0
				MapBuilder.resetBlocksAheadOf(0)
				if onStageChangeCallback then
					onStageChangeCallback(nextStage, false)
				end

				-- Move seamlessly across the virtual sky-stage boundary from summit to next stage base
				if remaining > 0 then
					task.wait(PHYS.DRAG_STAGE_WRAP_PAUSE_SEC)
					if dragToken ~= myToken then
						return
					end
					teleportRootToCFrame(MapBuilder.getCFrameForBlock(0))
					curStart = 0
				else
					teleportRootToCFrame(MapBuilder.getCFrameForBlock(0))
					break
				end
			else
				currentBlock = math.clamp(math.floor(reachedBlock), 0, blocksPerStage)
				MapBuilder.lightBlocksUpTo(currentBlock)
				break
			end
		end

		finishDrag(0, false)
	end)
end

-- Kept for internal callers (e.g. CountdownComplete overflow forwarding): delegates to physical drag / roll
function ProtagonistAI.pushBlocks(
	delta: number,
	donor: string?,
	options: { skipCountdown: boolean?, fromRagdoll: boolean? }?
)
	if not rootPart or activeCycle ~= 1 or delta == 0 then
		return
	end
	if delta > 0 then
		ProtagonistAI.dragBlocks(delta, donor, {
			skipCountdown = if options then options.skipCountdown else false,
			duration = computeTransitionDuration(delta),
		})
	else
		ProtagonistAI.applySabotageImpact(delta, donor, computeTransitionDuration(delta), 85)
	end
end

-- Real R15 Ragdoll + PlatformStand = true + VectorForce downhill roll (exinguishes LEDs in real time!)
function ProtagonistAI.applySabotageImpact(
	blocksDelta: number,
	donor: string?,
	ragdollDuration: number?,
	impulseSpeed: number?,
	onStep: ((floatBlock: number, rootPos: Vector3) -> ())?,
	onDone: (() -> ())?
)
	if not rootPart or not humanoid then
		if onDone then
			onDone()
		end
		return
	end

	cancelActiveDrag()
	cancelActiveRagdoll()

	if activeCycle == 1 and isFinishCountdownActive then
		ProtagonistAI.cancelFinishCountdown(
			donor,
			math.max(math.abs(blocksDelta), GameConfig.COUNTDOWN_BREAK_MIN_DROP_BLOCKS),
			false
		)
	end

	local myToken = ragdollToken
	activeRagdollCleanupCb = onDone

	local dropDur = math.clamp(
		ragdollDuration or computeTransitionDuration(blocksDelta),
		PHYS.TRANSITION_MIN_DURATION or 1.5,
		PHYS.TRANSITION_MAX_DURATION or 4.0
	)
	local scaledImpulse = (impulseSpeed or 80) * (MULT.KNOCKBACK_IMPULSE or 1.0)
	local initialSpeed = math.clamp(scaledImpulse, 25, 260)
	local totalMass = getTotalCharacterMass()

	setRagdollEnabled(true)
	rootPart.Anchored = false
	SoundManager.playRagdollFall(rootPart.Position)

	local rootAtt = ensurePhysicsAttachment()
	if not rootAtt then
		cancelActiveRagdoll()
		return
	end

	local vf = Instance.new("VectorForce")
	vf.Name = "BrainrotKnockbackForce"
	vf.Attachment0 = rootAtt
	vf.RelativeTo = Enum.ActuatorRelativeTo.World
	vf.ApplyAtCenterOfMass = true
	vf.Force = Vector3.zero
	vf.Parent = rootPart
	activeRagdollForce = vf

	if activeCycle ~= 1 then
		-- Cycle 2 BossArena physical VectorForce knockback & recover in place
		local knockDir = -rootPart.CFrame.LookVector
		rootPart.AssemblyLinearVelocity = knockDir * initialSpeed + Vector3.new(0, PHYS.RAGDOLL_UPWARD_POP, 0)
		rootPart.AssemblyAngularVelocity = Vector3.new(math.random(-10, 10), math.random(-6, 6), math.random(-10, 10))
		vf.Force = knockDir * (totalMass * initialSpeed * 2.2) + Vector3.new(0, totalMass * 12, 0)

		task.delay(0.28, function()
			if ragdollToken == myToken and activeRagdollForce then
				activeRagdollForce.Force = Vector3.zero
			end
		end)

		task.delay(math.min(dropDur, 1.15), function()
			if ragdollToken ~= myToken then
				return
			end
			if activeRagdollForce then
				activeRagdollForce:Destroy()
				activeRagdollForce = nil
			end
			SoundManager.stopRagdollFall()
			if rootPart then
				rootPart.AssemblyLinearVelocity *= 0.15
				rootPart.AssemblyAngularVelocity = Vector3.zero
			end
			setRagdollEnabled(false)
			local cleanup = activeRagdollCleanupCb
			activeRagdollCleanupCb = nil
			if cleanup then
				pcall(cleanup)
			end
		end)
		return
	end

	-- Cycle 1 Helical Downhill Ragdoll Roll
	local blocksPerStage = GameConfig.CYCLE1_TOTAL_BLOCKS
	local totalStages = GameConfig.CYCLE1_STAGES
	local effectiveDrop = math.max(1, math.abs(blocksDelta))

	local totalGlobal = math.max(0, (currentStage - 1) * blocksPerStage + currentBlock - effectiveDrop)
	local targetStage = math.clamp(math.floor(totalGlobal / blocksPerStage) + 1, 1, totalStages)
	local targetBlock = totalGlobal % blocksPerStage

	local startCF = MapBuilder.getCFrameForBlock(currentBlock)
	local avgNeededSpeed = (effectiveDrop * GameConfig.BLOCK_STEP_DEPTH) / math.max(0.5, dropDur)
	local launchSpeed = math.clamp(avgNeededSpeed * 1.05, PHYS.RAGDOLL_MIN_SPEED, math.min(initialSpeed, PHYS.RAGDOLL_MAX_SPEED))
	rootPart.AssemblyLinearVelocity = -startCF.LookVector * launchSpeed + Vector3.new(0, PHYS.RAGDOLL_UPWARD_POP, 0)
	rootPart.AssemblyAngularVelocity = startCF.RightVector * PHYS.RAGDOLL_SPIN_SPEED + Vector3.new(math.random(-5, 5), 0, math.random(-5, 5))

	local startTime = os.clock()
	local targetEndTime = startTime + dropDur
	local hardDeadline = startTime + dropDur + PHYS.RAGDOLL_HARD_DEADLINE_GRACE_SEC
	local reachedBottomHoldUntil = 0

	local function finishCycle1Ragdoll()
		if ragdollToken ~= myToken then
			return
		end
		local cleanup = activeRagdollCleanupCb
		activeRagdollCleanupCb = nil

		if activeRagdollConn then
			activeRagdollConn:Disconnect()
			activeRagdollConn = nil
		end
		if activeRagdollForce then
			activeRagdollForce:Destroy()
			activeRagdollForce = nil
		end
		SoundManager.stopRagdollFall()

		if rootPart then
			local finalCont = MapBuilder.getContinuousBlockFromPosition(rootPart.Position)
			currentBlock = math.clamp(math.floor(finalCont + 0.25), 0, blocksPerStage)
			lastRecedeTime = os.clock()
			MapBuilder.resetBlocksAheadOf(currentBlock)
			rootPart.AssemblyLinearVelocity *= PHYS.RAGDOLL_EXIT_VEL_DAMPING
			rootPart.AssemblyAngularVelocity = Vector3.zero
			lastProgressPos = rootPart.Position
			lastProgressTime = os.clock()
		end

		setRagdollEnabled(false)

		if cleanup then
			pcall(cleanup)
		end
	end

	activeRagdollConn = RunService.Heartbeat:Connect(function()
		if ragdollToken ~= myToken or not rootPart or not activeRagdollForce or activeCycle ~= 1 then
			return
		end

		local now = os.clock()
		local actualContBlock = MapBuilder.getContinuousBlockFromPosition(rootPart.Position)

		-- Real-time LED extinguishing while rolling downhill!
		local floorBlock = math.clamp(math.floor(actualContBlock + 0.25), 0, blocksPerStage)
		if floorBlock < currentBlock then
			currentBlock = floorBlock
			lastRecedeTime = now
			MapBuilder.resetBlocksAheadOf(currentBlock)
			SoundManager.playStepDown(rootPart.Position)
		end

		if onStep then
			onStep(actualContBlock, rootPart.Position)
		end

		-- Regress across lower sky stage boundary if push crosses 0
		if currentStage > targetStage and actualContBlock <= 2.5 then
			local lowerStage = currentStage - 1
			currentStage = lowerStage
			currentBlock = blocksPerStage - 2
			targetEndTime = math.max(targetEndTime, now + PHYS.RAGDOLL_WRAP_TARGET_EXTEND_SEC)
			hardDeadline = math.max(hardDeadline, now + PHYS.RAGDOLL_WRAP_DEADLINE_EXTEND_SEC)
			if onStageChangeCallback then
				onStageChangeCallback(lowerStage, false)
			end
			MapBuilder.lightBlocksUpTo(blocksPerStage - 2)
			local wrapCF = MapBuilder.getCFrameForBlock(blocksPerStage - 2)
			local prevAng = rootPart.AssemblyAngularVelocity
			npcModel:PivotTo(wrapCF)
			rootPart.AssemblyLinearVelocity = -wrapCF.LookVector * math.max(initialSpeed, 220) + Vector3.new(0, 6, 0)
			rootPart.AssemblyAngularVelocity = prevAng
			return
		end

		-- Check arrival at target block (or safety deadline)
		local arrivedAtTarget = (currentStage == targetStage and actualContBlock <= targetBlock + PHYS.RAGDOLL_ARRIVAL_TOLERANCE_BLOCKS)
		if arrivedAtTarget then
			if targetBlock == 0 and now < targetEndTime - 0.15 and reachedBottomHoldUntil == 0 then
				reachedBottomHoldUntil = math.min(targetEndTime, now + 0.35)
			end
			if reachedBottomHoldUntil == 0 or now >= reachedBottomHoldUntil then
				finishCycle1Ragdoll()
				return
			end
		elseif now >= hardDeadline then
			finishCycle1Ragdoll()
			return
		end

		local trackCF = MapBuilder.getCFrameForBlock(actualContBlock)
		local downhillDir = (-trackCF.LookVector - Vector3.new(0, 0.08, 0)).Unit
		local vel = rootPart.AssemblyLinearVelocity
		local curDownhillSpeed = vel:Dot(downhillDir)

		local remainingBlocks = if currentStage > targetStage
			then (currentStage - targetStage - 1) * blocksPerStage + actualContBlock + (blocksPerStage - targetBlock)
			else math.max(0, actualContBlock - targetBlock)

		local timeRem = math.max(0.16, targetEndTime - now)
		local neededSpeed = (remainingBlocks * GameConfig.BLOCK_STEP_DEPTH) / timeRem
		local desiredSpeed = if arrivedAtTarget then 0 else math.clamp(neededSpeed, PHYS.RAGDOLL_MIN_SPEED, PHYS.RAGDOLL_MAX_SPEED)

		local downhillForce = downhillDir * ((desiredSpeed - curDownhillSpeed) * totalMass * PHYS.RAGDOLL_DOWNHILL_GAIN)

		-- Radial centering inside the 24-stud wide spiral ribbon around turns
		local toCenter = trackCF.Position - rootPart.Position
		local radialErr = toCenter:Dot(trackCF.RightVector)
		local radialVel = vel:Dot(trackCF.RightVector)
		local centerForce = trackCF.RightVector * (radialErr * totalMass * PHYS.RAGDOLL_CENTER_SPRING - radialVel * totalMass * PHYS.RAGDOLL_CENTER_DAMPING)

		-- Vertical floor & guardrail height envelope
		local dy = trackCF.Position.Y - rootPart.Position.Y
		local vertForce = Vector3.zero
		if dy > 1.5 then
			vertForce = Vector3.new(0, dy * totalMass * PHYS.RAGDOLL_FLOOR_LIFT_GAIN, 0)
		elseif dy < -4.5 then
			vertForce = Vector3.new(0, dy * totalMass * PHYS.RAGDOLL_CEILING_HOLD_GAIN, 0)
		end

		activeRagdollForce.Force = downhillForce + centerForce + vertForce

		if remainingBlocks > 2 and rootPart.AssemblyAngularVelocity.Magnitude < 8 then
			rootPart.AssemblyAngularVelocity = trackCF.RightVector * PHYS.RAGDOLL_SPIN_SPEED + Vector3.new(0, math.sin(now * 9) * 4, 0)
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
		Debris:AddItem(ff, PHYS.SHIELD_DURATION_SEC)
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
