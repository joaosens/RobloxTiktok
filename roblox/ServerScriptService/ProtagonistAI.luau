local Debris = game:GetService("Debris")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))

local ProtagonistAI = {}

local npcModel: Model
local humanoid: Humanoid
local rootPart: Part
local highlight: Highlight
local statusLabel: TextLabel
local hpFill: Frame

local activeCycle: number = 1
local skyWaypoints: { Vector3 } = {}
local arenaPatrolPoints: { Vector3 } = {}
local waypointIndex = 1
local currentBlock = 0
local isTimeFrozen = false
local isNearMiss = false
local clutchUsed = false
local clutchUntil = 0

local lastProgressPos = Vector3.zero
local lastProgressTime = os.clock()

local function weldPart(base: BasePart, target: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = base
	weld.Part1 = target
	weld.Parent = base
end

local function createLimb(
	parent: Model,
	name: string,
	size: Vector3,
	offset: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = rootPart.CFrame * CFrame.new(offset)
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	weldPart(rootPart, part)
	return part
end

local function spawnModel(spawnPos: Vector3)
	local existing = Workspace:FindFirstChild("BrainrotProtagonist")
	if existing then
		existing:Destroy()
	end

	npcModel = Instance.new("Model")
	npcModel.Name = "BrainrotProtagonist"

	rootPart = Instance.new("Part")
	rootPart.Name = "HumanoidRootPart"
	rootPart.Size = Vector3.new(2.2, 2.2, 1.4)
	rootPart.Position = spawnPos
	rootPart.Transparency = 1
	rootPart.CanCollide = true
	rootPart.Parent = npcModel

	-- Stylized Brainrot Character
	createLimb(npcModel, "Torso", Vector3.new(2.2, 2.4, 1.2), Vector3.new(0, 0, 0), Color3.fromRGB(0, 195, 255))
	local head = createLimb(npcModel, "Head", Vector3.new(2.1, 2.1, 2.1), Vector3.new(0, 2.35, 0), Color3.fromRGB(255, 225, 110))
	createLimb(npcModel, "EyeL", Vector3.new(0.45, 0.45, 0.2), Vector3.new(-0.45, 2.5, 1.05), Color3.fromRGB(255, 45, 95), Enum.Material.Neon)
	createLimb(npcModel, "EyeR", Vector3.new(0.45, 0.45, 0.2), Vector3.new(0.45, 2.5, 1.05), Color3.fromRGB(255, 45, 95), Enum.Material.Neon)
	createLimb(npcModel, "Halo", Vector3.new(2.4, 0.35, 2.4), Vector3.new(0, 3.8, 0), Color3.fromRGB(255, 215, 0), Enum.Material.Neon)
	createLimb(npcModel, "LeftArm", Vector3.new(0.9, 2.2, 0.9), Vector3.new(-1.65, 0, 0), Color3.fromRGB(255, 95, 175))
	createLimb(npcModel, "RightArm", Vector3.new(0.9, 2.2, 0.9), Vector3.new(1.65, 0, 0), Color3.fromRGB(255, 95, 175))
	createLimb(npcModel, "LeftLeg", Vector3.new(0.95, 2.0, 0.95), Vector3.new(-0.6, -2.2, 0), Color3.fromRGB(45, 55, 85))
	createLimb(npcModel, "RightLeg", Vector3.new(0.95, 2.0, 0.95), Vector3.new(0.6, -2.2, 0), Color3.fromRGB(45, 55, 85))

	humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = GameConfig.PROTAGONIST_MAX_HP
	humanoid.Health = GameConfig.PROTAGONIST_MAX_HP
	humanoid.WalkSpeed = 18
	humanoid.JumpPower = 55
	humanoid.HipHeight = 2.1
	humanoid.BreakJointsOnDeath = false
	humanoid.Parent = npcModel

	highlight = Instance.new("Highlight")
	highlight.FillTransparency = 0.85
	highlight.OutlineColor = Color3.fromRGB(0, 255, 255)
	highlight.Enabled = false
	highlight.Parent = npcModel

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.new(0, 180, 0, 52)
	billboard.StudsOffset = Vector3.new(0, 4.8, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = head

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

	npcModel.PrimaryPart = rootPart
	npcModel.Parent = Workspace

	lastProgressPos = spawnPos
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

local function moveAlongPath(destination: Vector3)
	if not humanoid or not rootPart or isTimeFrozen then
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
			if isTimeFrozen then
				return
			end
			local wp = pts[i]
			if wp.Action == Enum.PathWaypointAction.Jump then
				humanoid.Jump = true
			end
			humanoid:MoveTo(wp.Position)
			humanoid.MoveToFinished:Wait()
			if (rootPart.Position - destination).Magnitude < 6 then
				break
			end
		end
	else
		humanoid:MoveTo(destination)
		task.wait(0.8)
	end
end

function ProtagonistAI.init(mapData: { skyWaypoints: { Vector3 }, arenaPatrolPoints: { Vector3 } })
	skyWaypoints = mapData.skyWaypoints
	arenaPatrolPoints = mapData.arenaPatrolPoints
	spawnModel(MapBuilder.getPositionForBlock(0))

	-- Movement loop
	task.spawn(function()
		while true do
			if isTimeFrozen or not rootPart or not humanoid then
				task.wait(0.2)
				continue
			end

			if activeCycle == 1 then
				local target = skyWaypoints[math.clamp(waypointIndex, 1, #skyWaypoints)]
				if target then
					moveAlongPath(target)
					if (rootPart.Position - target).Magnitude < 9 and waypointIndex < #skyWaypoints then
						waypointIndex += 1
					end
				end
			else
				local target = arenaPatrolPoints[math.clamp(waypointIndex, 1, #arenaPatrolPoints)]
				if target then
					moveAlongPath(target)
					waypointIndex = (waypointIndex % #arenaPatrolPoints) + 1
				end
			end
			task.wait(0.1)
		end
	end)

	-- Telemetry, Near-Miss & Anti-Stuck 8s watchdog loop
	task.spawn(function()
		while true do
			task.wait(0.5)
			if not rootPart or not humanoid then
				continue
			end

			if activeCycle == 1 then
				currentBlock = math.clamp(
					math.floor((rootPart.Position.Z + 2) / GameConfig.BLOCK_STEP_DEPTH),
					0,
					GameConfig.CYCLE1_TOTAL_BLOCKS
				)
				local pct = currentBlock / GameConfig.CYCLE1_TOTAL_BLOCKS
				if pct >= GameConfig.NEAR_MISS_CLIMB_MIN and pct < GameConfig.NEAR_MISS_CLIMB_MAX then
					isNearMiss = true
					humanoid.WalkSpeed = if isTimeFrozen then 0 else 7
					statusLabel.Text = "⚠️ QUASE LÁ!"
				else
					isNearMiss = false
					humanoid.WalkSpeed = if isTimeFrozen then 0 else 18
					statusLabel.Text = string.format("SUBINDO %d/%d", currentBlock, GameConfig.CYCLE1_TOTAL_BLOCKS)
				end
				hpFill.Size = UDim2.fromScale(math.clamp(pct, 0.04, 1), 1)
				hpFill.BackgroundColor3 = Color3.fromRGB(55, 205, 255)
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
				humanoid.WalkSpeed = if isTimeFrozen then 0 else 22
				hpFill.Size = UDim2.fromScale(math.max(0.02, hpPct), 1)
				hpFill.BackgroundColor3 = if hpPct <= 0.2
					then Color3.fromRGB(255, 55, 55)
					else Color3.fromRGB(45, 230, 125)
			end

			-- Anti-stuck 8s check (PLAN.md §3)
			if not isTimeFrozen then
				local moved = (rootPart.Position - lastProgressPos).Magnitude
				if moved >= GameConfig.ANTI_STUCK_MIN_DISTANCE then
					lastProgressPos = rootPart.Position
					lastProgressTime = os.clock()
				elseif os.clock() - lastProgressTime >= GameConfig.ANTI_STUCK_SECONDS then
					spawnLightningVfx(rootPart.Position)
					if activeCycle == 1 then
						local nextBlock = math.min(GameConfig.CYCLE1_TOTAL_BLOCKS, currentBlock + GameConfig.ANTI_STUCK_DASH_BLOCKS)
						local dashPos = MapBuilder.getPositionForBlock(nextBlock)
						rootPart.CFrame = CFrame.new(dashPos)
						waypointIndex = math.clamp(math.ceil(nextBlock / 5) + 1, 1, #skyWaypoints)
					else
						local dashTarget = arenaPatrolPoints[math.random(1, #arenaPatrolPoints)]
						rootPart.CFrame = CFrame.new(dashTarget)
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
	activeCycle = cycle
	isNearMiss = false
	clutchUsed = false
	clutchUntil = 0
	if highlight then
		highlight.Enabled = false
	end

	if cycle == 1 then
		currentBlock = 0
		waypointIndex = 1
		humanoid.MaxHealth = GameConfig.PROTAGONIST_MAX_HP
		humanoid.Health = GameConfig.PROTAGONIST_MAX_HP
		rootPart.CFrame = CFrame.new(MapBuilder.getPositionForBlock(0))
	else
		waypointIndex = 1
		humanoid.MaxHealth = GameConfig.PROTAGONIST_MAX_HP
		humanoid.Health = GameConfig.PROTAGONIST_MAX_HP
		rootPart.CFrame = CFrame.new(MapBuilder.getArenaCenter())
	end
	lastProgressPos = rootPart.Position
	lastProgressTime = os.clock()
end

function ProtagonistAI.pushBlocks(delta: number)
	if not rootPart then
		return
	end
	if activeCycle ~= 1 then
		return
	end
	local targetBlock = math.clamp(currentBlock + delta, 0, GameConfig.CYCLE1_TOTAL_BLOCKS)
	currentBlock = targetBlock
	local targetPos = MapBuilder.getPositionForBlock(targetBlock)
	rootPart.CFrame = CFrame.new(targetPos)
	waypointIndex = math.clamp(math.ceil(targetBlock / 5) + 1, 1, #skyWaypoints)
	lastProgressPos = targetPos
	lastProgressTime = os.clock()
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
	if rootPart then
		rootPart.Anchored = frozen
	end
	if humanoid then
		humanoid.WalkSpeed = if frozen then 0 else (if activeCycle == 1 then 18 else 22)
	end
end

function ProtagonistAI.getRootPart(): Part
	return rootPart
end

function ProtagonistAI.getTelemetry()
	return {
		cycle = activeCycle,
		currentBlock = currentBlock,
		totalBlocks = GameConfig.CYCLE1_TOTAL_BLOCKS,
		progressPct = math.round((currentBlock / GameConfig.CYCLE1_TOTAL_BLOCKS) * 100),
		hp = if humanoid then math.ceil(humanoid.Health) else 0,
		maxHp = if humanoid then humanoid.MaxHealth else GameConfig.PROTAGONIST_MAX_HP,
		isNearMiss = isNearMiss,
		isTimeFrozen = isTimeFrozen,
	}
end

return ProtagonistAI
