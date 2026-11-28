local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local MapBuilder = {}

local WORLD_NAME = "BrainrotWorld"
local ARENA_CENTER = Vector3.new(650, 50, 0) -- ~277 studs clear of R=332 outer spiral edge
local PROTAGONIST_NAME = "BrainrotProtagonist"
local ROOT_Y_OFFSET = 3.5 -- Clean standing height for HumanoidRootPart above plate surface
local POP_SOUND_COOLDOWN = 0.045 -- Prevents stacked audio clipping during multi-block catch-up
local RAIL_CONSOLIDATION_STRIDE = 3 -- 1 curb & invisible guardrail segment per 3 plates (2.88 deg)
local MILESTONE_ARCH_INTERVAL = 250 -- Floating golden altitude gateways across the 1500-block skyway

local TWO_PI = math.pi * 2

-- Rainbow LED plate state with O(delta) watermarks
local plateParts: { [number]: Part } = {}
local litPlates: { [number]: boolean } = {}
local plateSounds: { [number]: Sound } = {}
local highestLitBlock = 0 -- Invariant: no plate > highestLitBlock is lit
local highestContiguousLit = 0 -- Invariant: every plate 1..highestContiguousLit is lit
local onPlateTouchedCallback: ((blockIndex: number) -> ())? = nil
local lastPopSoundTime = 0

local function makePart(props: {
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	canCollide: boolean?,
	canTouch: boolean?,
	shape: Enum.PartType?,
	parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.name
	part.Anchored = true
	part.Size = props.size
	part.CFrame = props.cframe
	part.Color = props.color
	part.Material = props.material or Enum.Material.SmoothPlastic
	part.Transparency = props.transparency or 0
	part.CanCollide = if props.canCollide ~= nil then props.canCollide else true
	part.CanTouch = if props.canTouch ~= nil then props.canTouch else false
	if props.shape then
		part.Shape = props.shape
	end
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = props.parent
	return part
end

local function getAngleForBlock(blockIndex: number): number
	return (blockIndex / GameConfig.SPIRAL_BLOCKS_PER_TURN) * TWO_PI
end

local function getSurfacePositionForBlock(blockIndex: number): Vector3
	local clamped = math.clamp(blockIndex, 0, GameConfig.CYCLE1_TOTAL_BLOCKS)
	local theta = getAngleForBlock(clamped)
	local center = GameConfig.SPIRAL_CENTER
	local radius = GameConfig.SPIRAL_RADIUS
	local x = center.X + math.cos(theta) * radius
	local z = center.Z - math.sin(theta) * radius
	local y = GameConfig.SPIRAL_BASE_Y + clamped * GameConfig.BLOCK_STEP_HEIGHT
	return Vector3.new(x, y, z)
end

local function getTangentForBlock(blockIndex: number): Vector3
	local theta = getAngleForBlock(blockIndex)
	-- Counter-clockwise helix from above: RightVector = outward (+cos, 0, -sin), LookVector = tangent (-sin, 0, -cos)
	return Vector3.new(-math.sin(theta), 0, -math.cos(theta)).Unit
end

local function getHelixPitchRadians(): number
	local dTheta = TWO_PI / GameConfig.SPIRAL_BLOCKS_PER_TURN
	local chordLength = 2 * GameConfig.SPIRAL_RADIUS * math.sin(dTheta * 0.5)
	return math.atan2(GameConfig.BLOCK_STEP_HEIGHT, chordLength)
end

local function getPlatePitchRadians(): number
	-- 65% of helix slope gives seamless ramps (~0.15 stud center seam lip) while keeping ~0.10 stud outer overlap clearance (zero Z-fighting)
	return getHelixPitchRadians() * 0.65
end

local function getPlateSurfaceCFrame(blockIndex: number): CFrame
	local pos = getSurfacePositionForBlock(blockIndex)
	local tangent = getTangentForBlock(blockIndex)
	local horizCFrame = CFrame.lookAt(pos, pos + tangent, Vector3.yAxis)
	return horizCFrame * CFrame.Angles(getPlatePitchRadians(), 0, 0)
end

local function getHelixAlignedCFrame(blockIndex: number): CFrame
	local pos = getSurfacePositionForBlock(blockIndex)
	local tangent = getTangentForBlock(blockIndex)
	local horizCFrame = CFrame.lookAt(pos, pos + tangent, Vector3.yAxis)
	return horizCFrame * CFrame.Angles(getHelixPitchRadians(), 0, 0)
end

local function playPlatePopSfx(blockIndex: number, plate: Part)
	if GameConfig.RAINBOW_POP_VOLUME <= 0 then
		return
	end
	local now = os.clock()
	if now - lastPopSoundTime < POP_SOUND_COOLDOWN then
		return
	end
	lastPopSoundTime = now

	local sound = plateSounds[blockIndex]
	if not sound or sound.Parent ~= plate then
		sound = Instance.new("Sound")
		sound.Name = "RainbowPopSfx"
		sound.SoundId = GameConfig.RAINBOW_POP_SOUND_ID
		sound.Volume = GameConfig.RAINBOW_POP_VOLUME
		sound.RollOffMinDistance = 40
		sound.RollOffMaxDistance = 200
		sound.Parent = plate
		plateSounds[blockIndex] = sound
	end

	sound.PlaybackSpeed = 0.95 + math.random() * 0.30
	pcall(function()
		sound:Stop()
		sound:Play()
	end)
end

function MapBuilder.getSpiralCenter(): Vector3
	return GameConfig.SPIRAL_CENTER
end

function MapBuilder.getCFrameForBlock(blockIndex: number): CFrame
	local clamped = math.clamp(blockIndex, 0, GameConfig.CYCLE1_TOTAL_BLOCKS)
	local surfacePos = getSurfacePositionForBlock(clamped)
	local standingPos = surfacePos + Vector3.new(0, ROOT_Y_OFFSET, 0)
	local tangent = getTangentForBlock(clamped)
	return CFrame.lookAt(standingPos, standingPos + tangent, Vector3.yAxis)
end

function MapBuilder.getPositionForBlock(blockIndex: number): Vector3
	return MapBuilder.getCFrameForBlock(blockIndex).Position
end

function MapBuilder.getContinuousBlockFromPosition(pos: Vector3): number
	local center = GameConfig.SPIRAL_CENTER
	local dx = pos.X - center.X
	local dz = pos.Z - center.Z
	local heightEst = (pos.Y - (GameConfig.SPIRAL_BASE_Y + ROOT_Y_OFFSET)) / GameConfig.BLOCK_STEP_HEIGHT

	if dx * dx + dz * dz < 1.0 then
		return math.clamp(heightEst, 0, GameConfig.CYCLE1_TOTAL_BLOCKS)
	end

	local phi = math.atan2(-dz, dx)
	if phi < 0 then
		phi += TWO_PI
	end

	local blocksPerTurn = GameConfig.SPIRAL_BLOCKS_PER_TURN
	local fracInTurn = (phi / TWO_PI) * blocksPerTurn
	local turn = math.round((heightEst - fracInTurn) / blocksPerTurn)
	local candidate = turn * blocksPerTurn + fracInTurn
	return math.clamp(candidate, 0, GameConfig.CYCLE1_TOTAL_BLOCKS)
end

function MapBuilder.getBlockIndexFromPosition(pos: Vector3): number
	return math.clamp(math.round(MapBuilder.getContinuousBlockFromPosition(pos)), 0, GameConfig.CYCLE1_TOTAL_BLOCKS)
end

function MapBuilder.setOnPlateTouched(callback: ((blockIndex: number) -> ())?)
	onPlateTouchedCallback = callback
end

function MapBuilder.lightBlock(blockIndex: number, playSound: boolean?)
	local idx = math.floor(blockIndex)
	if idx < 1 or idx > GameConfig.CYCLE1_TOTAL_BLOCKS then
		return
	end
	if litPlates[idx] then
		return
	end

	local plate = plateParts[idx]
	if not plate or not plate.Parent then
		return
	end

	litPlates[idx] = true
	if idx > highestLitBlock then
		highestLitBlock = idx
	end
	while highestContiguousLit < GameConfig.CYCLE1_TOTAL_BLOCKS and litPlates[highestContiguousLit + 1] do
		highestContiguousLit += 1
	end

	plate.Material = Enum.Material.Neon
	plate.Color = Color3.fromHSV(math.random(), 0.92, 1)

	if playSound ~= false then
		playPlatePopSfx(idx, plate)
	end
end

function MapBuilder.lightBlocksUpTo(blockIndex: number)
	local target = math.clamp(math.floor(blockIndex), 0, GameConfig.CYCLE1_TOTAL_BLOCKS)
	if target <= highestContiguousLit then
		return
	end

	local playedThisBatch = false
	for i = highestContiguousLit + 1, target do
		if not litPlates[i] then
			-- Play at most one crisp pop SFX per catch-up sweep so high-speed catch-up never spams
			MapBuilder.lightBlock(i, not playedThisBatch)
			playedThisBatch = true
		end
	end
end

function MapBuilder.resetBlocksAheadOf(blockIndex: number)
	local clamped = math.clamp(math.floor(blockIndex), 0, GameConfig.CYCLE1_TOTAL_BLOCKS)
	local startIdx = clamped + 1
	if startIdx > highestLitBlock then
		return
	end

	for i = startIdx, highestLitBlock do
		local plate = plateParts[i]
		if plate and plate.Parent then
			if litPlates[i] or plate.Material ~= GameConfig.UNSTEPPED_PLATE_MATERIAL then
				litPlates[i] = false
				plate.Material = GameConfig.UNSTEPPED_PLATE_MATERIAL
				plate.Color = GameConfig.UNSTEPPED_PLATE_COLOR
			end
		else
			litPlates[i] = false
		end
	end

	highestLitBlock = math.min(highestLitBlock, clamped)
	highestContiguousLit = math.min(highestContiguousLit, clamped)
end

function MapBuilder.getArenaCenter(): Vector3
	return ARENA_CENTER + Vector3.new(0, 4, 0)
end

function MapBuilder.getArenaPatrolPoints(): { Vector3 }
	local base = ARENA_CENTER + Vector3.new(0, 4, 0)
	local radius = 26
	local points = {}
	for i = 0, 7 do
		local angle = (i / 8) * TWO_PI
		table.insert(points, base + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius))
	end
	return points
end

function MapBuilder.build(): { skyWaypoints: { Vector3 }, arenaPatrolPoints: { Vector3 } }
	local old = Workspace:FindFirstChild(WORLD_NAME)
	if old then
		old:Destroy()
	end

	table.clear(plateParts)
	table.clear(litPlates)
	table.clear(plateSounds)
	highestLitBlock = 0
	highestContiguousLit = 0
	lastPopSoundTime = 0

	local worldFolder = Instance.new("Folder")
	worldFolder.Name = WORLD_NAME
	worldFolder.Parent = Workspace

	local skyFolder = Instance.new("Folder")
	skyFolder.Name = "SkyPath"
	skyFolder.Parent = worldFolder

	local totalBlocks = GameConfig.CYCLE1_TOTAL_BLOCKS
	local pathWidth = GameConfig.PATH_WIDTH
	local plateLength = GameConfig.SPIRAL_PLATE_LENGTH
	local plateThickness = GameConfig.SPIRAL_PLATE_THICKNESS
	local consolidatedSpanLength = GameConfig.BLOCK_STEP_DEPTH * RAIL_CONSOLIDATION_STRIDE + 2.0

	-- Start platform aligned tangentially right behind block 1 (zero gap, floating in open air)
	local startBaseCF = CFrame.lookAt(
		getSurfacePositionForBlock(0),
		getSurfacePositionForBlock(0) + getTangentForBlock(0),
		Vector3.yAxis
	)
	makePart({
		name = "StartPlatform",
		size = Vector3.new(pathWidth + 4, 3, 18),
		cframe = startBaseCF * CFrame.new(0, -1.5, 6.0),
		color = Color3.fromRGB(35, 45, 75),
		material = Enum.Material.Slate,
		parent = skyFolder,
	})
	-- Invisible back & side walls on StartPlatform so knockbacks at block 0 stay on track
	makePart({
		name = "StartBackWall",
		size = Vector3.new(pathWidth + 6, 16, 1.5),
		cframe = startBaseCF * CFrame.new(0, 7, 15.4),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		parent = skyFolder,
	})
	makePart({
		name = "StartRailInner",
		size = Vector3.new(1.2, 16, 19),
		cframe = startBaseCF * CFrame.new(-pathWidth * 0.5 - 0.6, 7, 6.0),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		parent = skyFolder,
	})
	makePart({
		name = "StartRailOuter",
		size = Vector3.new(1.2, 16, 19),
		cframe = startBaseCF * CFrame.new(pathWidth * 0.5 + 0.6, 7, 6.0),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		parent = skyFolder,
	})

	-- Build colossal 1500-block floating Rainbow Road spiral (NO central pillar!)
	local waypoints: { Vector3 } = {}
	for i = 1, totalBlocks do
		local surfaceCF = getPlateSurfaceCFrame(i)
		local plateCF = surfaceCF * CFrame.new(0, -plateThickness * 0.5, 0)

		local plate = makePart({
			name = string.format("Step_%03d", i),
			size = Vector3.new(pathWidth, plateThickness, plateLength),
			cframe = plateCF,
			color = GameConfig.UNSTEPPED_PLATE_COLOR,
			material = GameConfig.UNSTEPPED_PLATE_MATERIAL,
			canCollide = true,
			canTouch = true,
			parent = skyFolder,
		})
		plateParts[i] = plate
		litPlates[i] = false

		-- Rainbow LED Touched detection
		plate.Touched:Connect(function(hit: BasePart)
			if not hit or not hit.Parent then
				return
			end
			if not hit:FindFirstAncestor(PROTAGONIST_NAME) then
				return
			end
			if onPlateTouchedCallback then
				onPlateTouchedCallback(i)
			else
				MapBuilder.lightBlock(i, true)
			end
		end)

		-- Consolidated side curbs & invisible guardrails: 1 segment per 3 plates (centered at i = 2, 5, 8, ..., 1499)
		if i % RAIL_CONSOLIDATION_STRIDE == 2 then
			local railCF = getHelixAlignedCFrame(i)

			makePart({
				name = "CurbInner_" .. i,
				size = Vector3.new(0.55, 0.45, consolidatedSpanLength),
				cframe = railCF * CFrame.new(-pathWidth * 0.5 + 0.27, 0.16, 0),
				color = Color3.fromRGB(45, 50, 64),
				material = Enum.Material.SmoothPlastic,
				canCollide = false,
				parent = skyFolder,
			})
			makePart({
				name = "CurbOuter_" .. i,
				size = Vector3.new(0.55, 0.45, consolidatedSpanLength),
				cframe = railCF * CFrame.new(pathWidth * 0.5 - 0.27, 0.16, 0),
				color = Color3.fromRGB(45, 50, 64),
				material = Enum.Material.SmoothPlastic,
				canCollide = false,
				parent = skyFolder,
			})

			makePart({
				name = "RailInner_" .. i,
				size = Vector3.new(1.2, 14, consolidatedSpanLength),
				cframe = railCF * CFrame.new(-pathWidth * 0.5 - 0.6, 6.5, 0),
				color = Color3.fromRGB(255, 255, 255),
				transparency = 1,
				canCollide = true,
				parent = skyFolder,
			})
			makePart({
				name = "RailOuter_" .. i,
				size = Vector3.new(1.2, 14, consolidatedSpanLength),
				cframe = railCF * CFrame.new(pathWidth * 0.5 + 0.6, 6.5, 0),
				color = Color3.fromRGB(255, 255, 255),
				transparency = 1,
				canCollide = true,
				parent = skyFolder,
			})
		end

		-- Floating golden milestone arches every 250 blocks (plates themselves stay gray until stepped)
		if i % MILESTONE_ARCH_INTERVAL == 0 then
			local archBaseCF = CFrame.lookAt(
				getSurfacePositionForBlock(i),
				getSurfacePositionForBlock(i) + getTangentForBlock(i),
				Vector3.yAxis
			)
			makePart({
				name = "ArchInner_" .. i,
				size = Vector3.new(1.6, 17, 1.6),
				cframe = archBaseCF * CFrame.new(-pathWidth * 0.5 - 0.25, 8.5, 0),
				color = Color3.fromRGB(255, 215, 75),
				material = Enum.Material.Neon,
				canCollide = false,
				parent = skyFolder,
			})
			makePart({
				name = "ArchOuter_" .. i,
				size = Vector3.new(1.6, 17, 1.6),
				cframe = archBaseCF * CFrame.new(pathWidth * 0.5 + 0.25, 8.5, 0),
				color = Color3.fromRGB(255, 215, 75),
				material = Enum.Material.Neon,
				canCollide = false,
				parent = skyFolder,
			})
			makePart({
				name = "ArchTop_" .. i,
				size = Vector3.new(pathWidth + 2.2, 1.6, 1.6),
				cframe = archBaseCF * CFrame.new(0, 17, 0),
				color = Color3.fromRGB(255, 215, 75),
				material = Enum.Material.Neon,
				canCollide = false,
				parent = skyFolder,
			})
		end

		table.insert(waypoints, MapBuilder.getPositionForBlock(i))

		if i % 75 == 0 then
			task.wait()
		end
	end

	-- Heaven Goal Platform aligned tangentially at the top of the 1500-block floating Rainbow Road
	local topBaseCF = CFrame.lookAt(
		getSurfacePositionForBlock(totalBlocks),
		getSurfacePositionForBlock(totalBlocks) + getTangentForBlock(totalBlocks),
		Vector3.yAxis
	)
	makePart({
		name = "HeavenPlatform",
		size = Vector3.new(pathWidth + 8, 3, 24),
		cframe = topBaseCF * CFrame.new(0, -1.2, -13.0),
		color = Color3.fromRGB(255, 215, 80),
		material = Enum.Material.Neon,
		parent = skyFolder,
	})
	makePart({
		name = "HeavenFrontWall",
		size = Vector3.new(pathWidth + 10, 16, 1.5),
		cframe = topBaseCF * CFrame.new(0, 7, -25.5),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		canCollide = false,
		parent = skyFolder,
	})
	makePart({
		name = "HeavenRailInner",
		size = Vector3.new(1.2, 16, 25),
		cframe = topBaseCF * CFrame.new(-pathWidth * 0.5 - 4.2, 7, -13.0),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		parent = skyFolder,
	})
	makePart({
		name = "HeavenRailOuter",
		size = Vector3.new(1.2, 16, 25),
		cframe = topBaseCF * CFrame.new(pathWidth * 0.5 + 4.2, 7, -13.0),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		parent = skyFolder,
	})

	-- Cycle 2: Boss Rush Arena (at X=650, ~277 studs clear of R=332 outer spiral edge)
	local arenaFolder = Instance.new("Folder")
	arenaFolder.Name = "BossArena"
	arenaFolder.Parent = worldFolder

	makePart({
		name = "ArenaFloor",
		size = Vector3.new(80, 3, 80),
		cframe = CFrame.new(ARENA_CENTER),
		color = Color3.fromRGB(30, 25, 45),
		material = Enum.Material.Slate,
		parent = arenaFolder,
	})

	local wallSpecs = {
		{ Vector3.new(82, 16, 2), Vector3.new(0, 8, -40) },
		{ Vector3.new(82, 16, 2), Vector3.new(0, 8, 40) },
		{ Vector3.new(2, 16, 82), Vector3.new(-40, 8, 0) },
		{ Vector3.new(2, 16, 82), Vector3.new(40, 8, 0) },
	}
	for idx, spec in ipairs(wallSpecs) do
		makePart({
			name = "ArenaWall_" .. idx,
			size = spec[1],
			cframe = CFrame.new(ARENA_CENTER + spec[2]),
			color = Color3.fromRGB(220, 45, 95),
			material = Enum.Material.ForceField,
			transparency = 0.55,
			parent = arenaFolder,
		})
	end

	local pillarOffsets = {
		Vector3.new(-18, 7, -18),
		Vector3.new(18, 7, -18),
		Vector3.new(-18, 7, 18),
		Vector3.new(18, 7, 18),
	}
	for idx, offset in ipairs(pillarOffsets) do
		makePart({
			name = "CoverPillar_" .. idx,
			size = Vector3.new(5, 14, 5),
			cframe = CFrame.new(ARENA_CENTER + offset),
			color = Color3.fromRGB(65, 50, 95),
			material = Enum.Material.SmoothPlastic,
			parent = arenaFolder,
		})
	end

	print(string.format(
		"[MapBuilder] Floating Rainbow Road Spiral (%d plates, radius %.0f, width %.0f, %.1f turns, no central pillar) and BossArena (X=%.0f) built successfully.",
		totalBlocks,
		GameConfig.SPIRAL_RADIUS,
		pathWidth,
		totalBlocks / GameConfig.SPIRAL_BLOCKS_PER_TURN,
		ARENA_CENTER.X
	))

	return {
		skyWaypoints = waypoints,
		arenaPatrolPoints = MapBuilder.getArenaPatrolPoints(),
	}
end

return MapBuilder
