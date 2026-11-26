local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local MapBuilder = {}

local WORLD_NAME = "BrainrotWorld"
local ARENA_CENTER = Vector3.new(250, 50, 0)

local function makePart(props: {
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	canCollide: boolean?,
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
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = props.parent
	return part
end

function MapBuilder.getPositionForBlock(blockIndex: number): Vector3
	local clamped = math.clamp(blockIndex, 0, GameConfig.CYCLE1_TOTAL_BLOCKS)
	local y = 5.5 + clamped * GameConfig.BLOCK_STEP_HEIGHT
	local z = clamped * GameConfig.BLOCK_STEP_DEPTH
	return Vector3.new(0, y, z)
end

function MapBuilder.getArenaCenter(): Vector3
	return ARENA_CENTER + Vector3.new(0, 4, 0)
end

function MapBuilder.getArenaPatrolPoints(): { Vector3 }
	local base = ARENA_CENTER + Vector3.new(0, 4, 0)
	local radius = 26
	local points = {}
	for i = 0, 7 do
		local angle = (i / 8) * math.pi * 2
		table.insert(points, base + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius))
	end
	return points
end

function MapBuilder.build(): { skyWaypoints: { Vector3 }, arenaPatrolPoints: { Vector3 } }
	local old = Workspace:FindFirstChild(WORLD_NAME)
	if old then
		old:Destroy()
	end

	local worldFolder = Instance.new("Folder")
	worldFolder.Name = WORLD_NAME
	worldFolder.Parent = Workspace

	local skyFolder = Instance.new("Folder")
	skyFolder.Name = "SkyPath"
	skyFolder.Parent = worldFolder

	-- Start platform
	makePart({
		name = "StartPlatform",
		size = Vector3.new(GameConfig.PATH_WIDTH + 6, 3, 18),
		cframe = CFrame.new(0, 2.5, -6),
		color = Color3.fromRGB(35, 45, 75),
		material = Enum.Material.Slate,
		parent = skyFolder,
	})

	local waypoints: { Vector3 } = {}
	for i = 1, GameConfig.CYCLE1_TOTAL_BLOCKS do
		local y = 4.0 + i * GameConfig.BLOCK_STEP_HEIGHT
		local z = i * GameConfig.BLOCK_STEP_DEPTH
		local isMilestone = (i % 25 == 0)

		makePart({
			name = string.format("Step_%03d", i),
			size = Vector3.new(GameConfig.PATH_WIDTH, 2.0, GameConfig.BLOCK_STEP_DEPTH + 0.4),
			cframe = CFrame.new(0, y - 1.0, z),
			color = if isMilestone
				then Color3.fromRGB(255, 205, 55)
				elseif i % 2 == 0 then Color3.fromRGB(50, 75, 130)
				else Color3.fromRGB(65, 100, 165),
			material = if isMilestone then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			parent = skyFolder,
		})

		-- Neon edge strips
		makePart({
			name = "TrimL_" .. i,
			size = Vector3.new(0.6, 0.5, GameConfig.BLOCK_STEP_DEPTH),
			cframe = CFrame.new(-GameConfig.PATH_WIDTH / 2 + 0.3, y + 0.25, z),
			color = Color3.fromRGB(0, 225, 255),
			material = Enum.Material.Neon,
			canCollide = false,
			parent = skyFolder,
		})
		makePart({
			name = "TrimR_" .. i,
			size = Vector3.new(0.6, 0.5, GameConfig.BLOCK_STEP_DEPTH),
			cframe = CFrame.new(GameConfig.PATH_WIDTH / 2 - 0.3, y + 0.25, z),
			color = Color3.fromRGB(255, 65, 175),
			material = Enum.Material.Neon,
			canCollide = false,
			parent = skyFolder,
		})

		-- Invisible guardrails so knockbacks keep protagonist on stairs
		makePart({
			name = "RailL_" .. i,
			size = Vector3.new(1, 14, GameConfig.BLOCK_STEP_DEPTH + 0.5),
			cframe = CFrame.new(-GameConfig.PATH_WIDTH / 2 - 0.5, y + 6, z),
			color = Color3.fromRGB(255, 255, 255),
			transparency = 1,
			parent = skyFolder,
		})
		makePart({
			name = "RailR_" .. i,
			size = Vector3.new(1, 14, GameConfig.BLOCK_STEP_DEPTH + 0.5),
			cframe = CFrame.new(GameConfig.PATH_WIDTH / 2 + 0.5, y + 6, z),
			color = Color3.fromRGB(255, 255, 255),
			transparency = 1,
			parent = skyFolder,
		})

		if isMilestone then
			-- Archway pillars
			makePart({
				name = "ArchL_" .. i,
				size = Vector3.new(1.5, 14, 1.5),
				cframe = CFrame.new(-GameConfig.PATH_WIDTH / 2, y + 7, z),
				color = Color3.fromRGB(255, 215, 75),
				material = Enum.Material.Neon,
				canCollide = false,
				parent = skyFolder,
			})
			makePart({
				name = "ArchR_" .. i,
				size = Vector3.new(1.5, 14, 1.5),
				cframe = CFrame.new(GameConfig.PATH_WIDTH / 2, y + 7, z),
				color = Color3.fromRGB(255, 215, 75),
				material = Enum.Material.Neon,
				canCollide = false,
				parent = skyFolder,
			})
			makePart({
				name = "ArchTop_" .. i,
				size = Vector3.new(GameConfig.PATH_WIDTH + 1.5, 1.5, 1.5),
				cframe = CFrame.new(0, y + 14, z),
				color = Color3.fromRGB(255, 215, 75),
				material = Enum.Material.Neon,
				canCollide = false,
				parent = skyFolder,
			})
		end

		if i % 5 == 0 or i == GameConfig.CYCLE1_TOTAL_BLOCKS then
			table.insert(waypoints, MapBuilder.getPositionForBlock(i))
		end

		if i % 25 == 0 then
			task.wait()
		end
	end

	-- Heaven Goal Platform at block 100
	local topPos = MapBuilder.getPositionForBlock(GameConfig.CYCLE1_TOTAL_BLOCKS)
	makePart({
		name = "HeavenPlatform",
		size = Vector3.new(GameConfig.PATH_WIDTH + 10, 3, 20),
		cframe = CFrame.new(0, topPos.Y - 2.5, topPos.Z + 12),
		color = Color3.fromRGB(255, 215, 80),
		material = Enum.Material.Neon,
		parent = skyFolder,
	})

	-- Cycle 2: Boss Rush Arena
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

	print("[MapBuilder] SkyPath (100 blocks) and BossArena built successfully.")
	return {
		skyWaypoints = waypoints,
		arenaPatrolPoints = MapBuilder.getArenaPatrolPoints(),
	}
end

return MapBuilder
