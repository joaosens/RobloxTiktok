local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))
local ProtagonistAI = require(script.Parent:WaitForChild("ProtagonistAI"))
local SkyManager = require(script.Parent:WaitForChild("SkyManager"))
local SoundManager = require(ReplicatedStorage:WaitForChild("SoundManager"))

local brainrot3DFolder = ReplicatedStorage:WaitForChild("Brainrot3D")

local PHYS = GameConfig.PHYSICS
local MULT = GameConfig.MULTIPLIERS

local EffectsManager = {}

local remotesFolder = ReplicatedStorage:WaitForChild("BrainrotRemotes")
local broadcastEvent = remotesFolder:WaitForChild("BroadcastEvent") :: RemoteEvent

local activeArenaMinions: { Instance } = {}

local function scaleStepsDelta(rawDelta: number, alignment: string): number
	if rawDelta == 0 then
		return 0
	end
	local alignMult = if alignment == "help" then (MULT.HELP_STEPS or 1.0) else (MULT.SABOTAGE_STEPS or 1.0)
	local scaled = math.round(rawDelta * (MULT.GLOBAL_STEPS or 1.0) * alignMult)
	if scaled == 0 then
		return if rawDelta > 0 then 1 else -1
	end
	return scaled
end

local function scaleHpDelta(rawHp: number): number
	if rawHp == 0 then
		return 0
	end
	return math.round(rawHp * (MULT.HP or 1.0))
end

local function computeClampedSabotageSteps(telemetry: { [string]: any }, rawStepsDelta: number): number
	local dropAbs = math.abs(rawStepsDelta)
	if telemetry.cycle ~= 1 then
		return -dropAbs
	end
	local currentBlock = math.max(0, tonumber(telemetry.currentBlock) or 0)
	local stageNum = math.max(1, tonumber(telemetry.stage) or 1)
	if stageNum == 1 then
		local novoPasso = math.max(0, currentBlock - dropAbs)
		return -(currentBlock - novoPasso)
	end
	local currentGlobal = (stageNum - 1) * GameConfig.CYCLE1_TOTAL_BLOCKS + currentBlock
	local targetGlobal = math.max(0, currentGlobal - dropAbs)
	return -(currentGlobal - targetGlobal)
end

local function computeEventDuration(stepsDelta: number): number
	local blocks = math.max(1, math.abs(stepsDelta))
	return math.clamp(
		blocks * (PHYS.ON_RAILS_SEC_PER_BLOCK or 0.04),
		PHYS.TRANSITION_MIN_DURATION or 1.5,
		PHYS.ON_RAILS_MAX_SEGMENT_SEC or 5.0
	)
end

local function isValidTextureId(tex: string?): boolean
	if type(tex) ~= "string" then
		return false
	end
	local digits = string.match(tex, "^rbxassetid://(%d+)$")
	return digits ~= nil and digits ~= "0"
end

local function resolveFlipbookLayout(layoutName: string): Enum.ParticleFlipbookLayout
	if layoutName == "Grid2x2" then
		return Enum.ParticleFlipbookLayout.Grid2x2
	elseif layoutName == "Grid4x4" then
		return Enum.ParticleFlipbookLayout.Grid4x4
	elseif layoutName == "Grid8x8" then
		return Enum.ParticleFlipbookLayout.Grid8x8
	end
	return Enum.ParticleFlipbookLayout.None
end

local function buildEmitterFromSpec(name: string, spec: { [string]: any }): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = if isValidTextureId(spec.texture) then spec.texture else ""
	emitter.Color = ColorSequence.new(Color3.new(1, 1, 1))
	emitter.FlipbookLayout = resolveFlipbookLayout(tostring(spec.flipbookLayout or "None"))

	local isOneShot = (spec.mode == "OneShot")
	emitter.FlipbookMode = if isOneShot
		then Enum.ParticleFlipbookMode.OneShot
		else Enum.ParticleFlipbookMode.Loop
	emitter.FlipbookStartRandom = not isOneShot
	if not isOneShot and spec.framerate then
		emitter.FlipbookFramerate = NumberRange.new(spec.framerate.min or 24, spec.framerate.max or 30)
	end

	local baseSize = tonumber(spec.size) or 8
	if isOneShot then
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, baseSize * 0.72),
			NumberSequenceKeypoint.new(0.45, baseSize),
			NumberSequenceKeypoint.new(1, baseSize * 1.15),
		})
	else
		emitter.Size = NumberSequence.new(baseSize)
	end

	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.85, 0.08),
		NumberSequenceKeypoint.new(1, 1),
	})

	local lt = spec.lifetime or { min = 0.5, max = 0.7 }
	emitter.Lifetime = NumberRange.new(lt.min or 0.5, lt.max or 0.7)
	emitter.Rate = tonumber(spec.rate) or 0
	emitter.Speed = NumberRange.new(0.2, 1.5)
	emitter.LockedToPart = (name ~= "Anime-Heavy-Punch")
	emitter.ZOffset = 1.5

	if name == "Holy-Pillar" then
		emitter.LightEmission = 0.85
		emitter.ZOffset = 2.0
	elseif name == "Anime-Charging-Rush" then
		emitter.LightEmission = 0.65
	elseif name == "Anime-Heavy-Punch" then
		emitter.LightEmission = 0.25
		emitter.ZOffset = 2.5
	else
		emitter.LightEmission = 0.20
	end

	return emitter
end

function EffectsManager.ensureVfxTemplates(): Folder
	local vfxFolder = ReplicatedStorage:FindFirstChild("BrainrotVFX")
	if not vfxFolder or not vfxFolder:IsA("Folder") then
		vfxFolder = Instance.new("Folder")
		vfxFolder.Name = "BrainrotVFX"
		vfxFolder.Parent = ReplicatedStorage
	end

	local specs = GameConfig.VFX_SPRITESHEETS or {}
	for vfxName, spec in pairs(specs) do
		local existing = vfxFolder:FindFirstChild(vfxName)
		if existing and existing:IsA("ParticleEmitter") then
			if isValidTextureId(spec.texture) then
				existing.Texture = spec.texture
			end
		else
			local emitter = buildEmitterFromSpec(vfxName, spec)
			emitter.Parent = vfxFolder
		end
	end

	return vfxFolder :: Folder
end

local function attachLoopVfx(targetPart: BasePart?, vfxName: string?): () -> ()
	if not targetPart or not targetPart.Parent or not vfxName or vfxName == "" then
		return function() end
	end

	local vfxFolder = EffectsManager.ensureVfxTemplates()
	local template = vfxFolder:FindFirstChild(vfxName)
	local spec = (GameConfig.VFX_SPRITESHEETS or {})[vfxName]

	local att = Instance.new("Attachment")
	att.Name = "BrainrotLoopVfxAtt_" .. vfxName
	att.Position = Vector3.new(0, 0.5, 0)
	att.Parent = targetPart

	local emitter: ParticleEmitter
	if template and template:IsA("ParticleEmitter") then
		emitter = template:Clone()
	else
		emitter = buildEmitterFromSpec(vfxName, spec or {
			texture = "",
			flipbookLayout = "None",
			mode = "Loop",
			framerate = { min = 24, max = 30 },
			size = 7.5,
			lifetime = { min = 0.45, max = 0.65 },
			rate = 12,
		})
	end

	emitter.Enabled = true
	emitter.Parent = att
	if emitter.Texture ~= "" then
		pcall(function()
			emitter:Emit(1)
		end)
	end

	local light = Instance.new("PointLight")
	light.Color = if spec and spec.color then spec.color else Color3.fromRGB(255, 220, 120)
	light.Brightness = 2.0
	light.Range = 16
	light.Parent = att

	return function()
		if emitter.Parent then
			emitter.Enabled = false
		end
		if light.Parent then
			light.Enabled = false
		end
		if att.Parent then
			Debris:AddItem(att, 0.75)
		end
	end
end

local function spawnImpactBurst(pos: Vector3, color: Color3, maxRadius: number)
	local ring = Instance.new("Part")
	ring.Name = "ImpactBurst"
	ring.Shape = Enum.PartType.Ball
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanTouch = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.2
	ring.Size = Vector3.new(2, 2, 2)
	ring.CFrame = CFrame.new(pos)
	ring.Parent = Workspace

	TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(maxRadius, maxRadius, maxRadius),
		Transparency = 1,
	}):Play()

	Debris:AddItem(ring, 0.5)
end

-- Unconditional Heavy Punch flipbook explosion exclusive to VIP Mal (Sahur)
function EffectsManager.spawnHeavyPunchVfx(pos: Vector3)
	local vfxFolder = EffectsManager.ensureVfxTemplates()
	local template = vfxFolder:FindFirstChild("Anime-Heavy-Punch")

	local anchor = Instance.new("Part")
	anchor.Name = "BrainrotHeavyPunchVfx"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = CFrame.new(pos + Vector3.new(0, 1.2, 0))
	anchor.Parent = Workspace

	local att = Instance.new("Attachment")
	att.Parent = anchor

	local emitter = if template and template:IsA("ParticleEmitter")
		then template:Clone()
		else buildEmitterFromSpec("Anime-Heavy-Punch", (GameConfig.VFX_SPRITESHEETS or {})["Anime-Heavy-Punch"] or {})
	emitter.Enabled = false
	emitter.Parent = att
	pcall(function()
		emitter:Emit(2)
	end)

	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(255, 65, 85)
	flash.Brightness = 5
	flash.Range = 36
	flash.Parent = att

	spawnImpactBurst(pos, Color3.fromRGB(255, 55, 65), 34)
	print("[EffectsManager] VFX Anime-Heavy-Punch emitted for Sahur.")
	Debris:AddItem(anchor, 1.4)
end

-- Divine Holy Pillar flipbook spawned directly over the player when completing 1,500 blocks
function EffectsManager.spawnHolyPillar(targetRoot: BasePart?)
	local vfxFolder = EffectsManager.ensureVfxTemplates()
	local template = vfxFolder:FindFirstChild("Holy-Pillar")

	local hostPart: BasePart
	local tempAnchor: BasePart? = nil
	if targetRoot and targetRoot.Parent then
		hostPart = targetRoot
	else
		local anchor = Instance.new("Part")
		anchor.Name = "BrainrotHolyPillarAnchor"
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanTouch = false
		anchor.Transparency = 1
		anchor.Size = Vector3.new(1, 1, 1)
		anchor.CFrame = MapBuilder.getCFrameForBlock(GameConfig.CYCLE1_TOTAL_BLOCKS)
		anchor.Parent = Workspace
		hostPart = anchor
		tempAnchor = anchor
	end

	local att = Instance.new("Attachment")
	att.Name = "BrainrotHolyPillarAtt"
	att.Position = Vector3.new(0, 5.5, 0)
	att.Parent = hostPart

	local emitter = if template and template:IsA("ParticleEmitter")
		then template:Clone()
		else buildEmitterFromSpec("Holy-Pillar", (GameConfig.VFX_SPRITESHEETS or {})["Holy-Pillar"] or {})
	emitter.Enabled = false
	emitter.Parent = att
	pcall(function()
		emitter:Emit(2)
	end)

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 225, 110)
	light.Brightness = 6
	light.Range = 42
	light.Parent = att

	print("[EffectsManager] VFX Holy-Pillar emitted on 1500-block completion.")
	Debris:AddItem(att, 2.5)
	if tempAnchor then
		Debris:AddItem(tempAnchor, 2.6)
	end
end

local function attachBrainrotBillboard(
	attachPart: BasePart,
	heightSize: number,
	entry: { [string]: any },
	stepsDelta: number
)
	local old = attachPart:FindFirstChild("BrainrotNameplate")
	if old then
		old:Destroy()
	end

	local isHelp = entry.alignment == "help"
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "BrainrotNameplate"
	billboard.Size = UDim2.new(0, 220, 0, 62)
	billboard.StudsOffset = Vector3.new(0, heightSize * 0.55 + 1.8, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = attachPart

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = if isHelp then Color3.fromRGB(14, 48, 28) else Color3.fromRGB(58, 12, 24)
	bg.BackgroundTransparency = 0.15
	bg.BorderSizePixel = 0
	bg.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = if isHelp then Color3.fromRGB(95, 255, 165) else Color3.fromRGB(255, 80, 105)
	stroke.Parent = bg

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, -10, 0.55, 0)
	nameLbl.Position = UDim2.new(0, 5, 0, 2)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBlack
	nameLbl.TextScaled = true
	nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	nameLbl.Text = string.format("%s %s", tostring(entry.emoji or ""), string.upper(tostring(entry.brainrotName or entry.modelName or "BRAINROT")))
	nameLbl.Parent = bg

	local deltaLbl = Instance.new("TextLabel")
	deltaLbl.Size = UDim2.new(1, -10, 0.42, 0)
	deltaLbl.Position = UDim2.new(0, 5, 0.56, 0)
	deltaLbl.BackgroundTransparency = 1
	deltaLbl.Font = Enum.Font.GothamBold
	deltaLbl.TextScaled = true
	deltaLbl.TextColor3 = if isHelp then Color3.fromRGB(130, 255, 175) else Color3.fromRGB(255, 170, 110)
	deltaLbl.Text = if stepsDelta >= 0
		then string.format("+%d PASSOS", stepsDelta)
		else string.format("%d PASSOS", stepsDelta)
	deltaLbl.Parent = bg
end

-- Auto-scale incongruent Brainrot3D assets (Model, MeshPart/BasePart, or Folder) cleanly and weld to BrainrotMoverRoot
function EffectsManager.ScaleBrainrot(templateOrModel: Instance, targetSize: number): (Model?, BasePart?, Vector3?)
	local model: Model
	if templateOrModel:IsA("Model") then
		model = templateOrModel
	elseif templateOrModel:IsA("BasePart") then
		model = Instance.new("Model")
		model.Name = templateOrModel.Name
		templateOrModel.Parent = model
	elseif templateOrModel:IsA("Folder") then
		model = Instance.new("Model")
		model.Name = templateOrModel.Name
		for _, child in ipairs(templateOrModel:GetChildren()) do
			child.Parent = model
		end
		templateOrModel:Destroy()
	else
		return nil, nil, nil
	end

	local partList: { BasePart } = {}
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("Script")
			or desc:IsA("LocalScript")
			or desc:IsA("Humanoid")
			or desc:IsA("AnimationController")
			or desc:IsA("Animator")
			or desc:IsA("JointInstance")
			or desc:IsA("WeldConstraint")
			or desc:IsA("Constraint")
			or desc:IsA("BodyMover")
		then
			desc:Destroy()
		elseif desc:IsA("BasePart") then
			table.insert(partList, desc)
		end
	end

	if #partList == 0 then
		return nil, nil, nil
	end

	local okExtents, extents = pcall(function()
		return model:GetExtentsSize()
	end)
	if not okExtents or not extents then
		local _, boxSize = model:GetBoundingBox()
		extents = boxSize
	end
	if not extents then
		return nil, nil, nil
	end

	local refAxis = math.max(extents.Y, math.max(extents.X, extents.Z) * 0.65, 0.01)
	local desiredSize = math.max(1.5, tonumber(targetSize) or 6.0)
	local scaleFactor = math.clamp(desiredSize / refAxis, 0.02, 50.0)
	pcall(function()
		model:ScaleTo(model:GetScale() * scaleFactor)
	end)

	local boxCF, scaledSize = model:GetBoundingBox()
	local moverRoot = Instance.new("Part")
	moverRoot.Name = "BrainrotMoverRoot"
	moverRoot.Anchored = true
	moverRoot.CanCollide = false
	moverRoot.CanTouch = false
	moverRoot.Transparency = 1
	moverRoot.Size = Vector3.new(1, 1, 1)
	moverRoot.CFrame = boxCF
	moverRoot.Parent = model

	for _, part in ipairs(partList) do
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = moverRoot
		weld.Part1 = part
		weld.Parent = moverRoot
	end

	model.PrimaryPart = moverRoot
	return model, moverRoot, scaledSize
end

local function createBrainrotPlaceholder(
	entry: { [string]: any },
	spawnCFrame: CFrame,
	stepsDelta: number
): (Model, BasePart, Vector3)
	local targetSize = tonumber(entry.targetSize) or 6.0
	local unitScale = math.clamp(targetSize / 5.5, 0.85, 2.0)
	local isHelp = entry.alignment == "help"

	local model = Instance.new("Model")
	model.Name = "BrainrotPlaceholder_" .. tostring(entry.modelName or entry.id or "unit")

	local bodySize = Vector3.new(3.2 * unitScale, targetSize * 0.78, 2.8 * unitScale)
	local body = Instance.new("Part")
	body.Name = "BrainrotMoverRoot"
	body.Anchored = true
	body.CanCollide = false
	body.CanTouch = false
	body.Material = Enum.Material.Neon
	body.Color = entry.color or (if isHelp then Color3.fromRGB(255, 215, 70) else Color3.fromRGB(255, 55, 85))
	body.Size = bodySize
	body.CFrame = spawnCFrame
	body.Parent = model

	local eyeColor = if isHelp then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(255, 235, 65)
	local eyeL = Instance.new("Part")
	eyeL.Name = "EyeL"
	eyeL.Anchored = false
	eyeL.Massless = true
	eyeL.CanCollide = false
	eyeL.CanTouch = false
	eyeL.Material = Enum.Material.Neon
	eyeL.Color = eyeColor
	eyeL.Size = Vector3.new(0.55 * unitScale, 0.55 * unitScale, 0.4 * unitScale)
	eyeL.CFrame = spawnCFrame * CFrame.new(-0.75 * unitScale, bodySize.Y * 0.22, -bodySize.Z * 0.52)
	eyeL.Parent = model

	local eyeR = eyeL:Clone()
	eyeR.Name = "EyeR"
	eyeR.CFrame = spawnCFrame * CFrame.new(0.75 * unitScale, bodySize.Y * 0.22, -bodySize.Z * 0.52)
	eyeR.Parent = model

	for _, eye in ipairs({ eyeL, eyeR }) do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = body
		weld.Part1 = eye
		weld.Parent = body
	end

	attachBrainrotBillboard(body, bodySize.Y, entry, stepsDelta)
	model.PrimaryPart = body
	model.Parent = Workspace
	return model, body, bodySize
end

local function findBrainrotTemplate(modelFolder: Instance, modelName: string): Instance?
	local exact = modelFolder:FindFirstChild(modelName)
	if exact then
		return exact
	end
	local targetLower = string.lower(modelName)
	for _, child in ipairs(modelFolder:GetChildren()) do
		if string.lower(child.Name) == targetLower then
			return child
		end
	end
	return nil
end

local function spawnBrainrotActor(
	entry: { [string]: any },
	spawnCFrame: CFrame,
	stepsDelta: number
): (Model, BasePart)
	local modelFolder = brainrot3DFolder or ReplicatedStorage:WaitForChild("Brainrot3D")
	local modelName = tostring(entry.modelName or "")
	local template = if modelFolder and modelName ~= "" then findBrainrotTemplate(modelFolder, modelName) else nil

	if template and (template:IsA("Model") or template:IsA("BasePart") or template:IsA("Folder")) then
		local cloned = template:Clone()
		local scaledModel, moverRoot, scaledSize = EffectsManager.ScaleBrainrot(cloned, tonumber(entry.targetSize) or 6.0)
		if scaledModel and moverRoot and scaledSize then
			scaledModel:PivotTo(spawnCFrame)
			attachBrainrotBillboard(moverRoot, scaledSize.Y, entry, stepsDelta)
			scaledModel.Parent = Workspace
			return scaledModel, moverRoot
		else
			cloned:Destroy()
		end
	end

	if modelName ~= "" then
		warn(string.format("[EffectsManager] Brainrot3D/%s missing or empty (0 BaseParts); using neon fallback.", modelName))
	end

	local fallbackModel, fallbackRoot = createBrainrotPlaceholder(entry, spawnCFrame, stepsDelta)
	return fallbackModel, fallbackRoot
end

local function resolveCatalogEntry(action: { [string]: any })
	local giftId = tostring(action.giftId or "")
	local entry = GameConfig.GIFT_CATALOG[giftId]
	if entry then
		return entry
	end

	local isHelp = action.alignment == "help"
	local delta = tonumber(action.blocksDelta) or (if isHelp then 120 else -75)
	return {
		id = giftId,
		modelName = if isHelp then "Patapim" else "Ramar",
		brainrotName = tostring(action.giftLabel or (if isHelp then "Patapim" else "Ramar")),
		alignment = if isHelp then "help" else "sabotage",
		action = tostring(action.action or "push_back"),
		blocksDelta = delta,
		hpDelta = tonumber(action.hpDelta) or (if isHelp then 15 else -8),
		timeFreezeMs = tonumber(action.timeFreezeMs) or 0,
		skipCountdown = false,
		dragDuration = 1.4,
		targetSize = 6.0,
		vfxLoop = "Anime-Dash",
		ragdollDuration = 1.25,
		impulseSpeed = 75,
		special = "",
		color = if isHelp then Color3.fromRGB(255, 215, 70) else Color3.fromRGB(255, 55, 85),
		scale = 1.0,
		emoji = if isHelp then "✨" else "💥",
	}
end

local function spawnOrbitingSharkAlly(root: BasePart)
	local orb = Instance.new("Part")
	orb.Name = "TralaleroSharkAlly"
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanTouch = false
	orb.Material = Enum.Material.Neon
	orb.Color = Color3.fromRGB(55, 205, 255)
	orb.Size = Vector3.new(2.8, 2.0, 4.4)
	orb.Parent = Workspace
	table.insert(activeArenaMinions, orb)

	task.spawn(function()
		local startTime = os.clock()
		while os.clock() - startTime < PHYS.SHARK_ALLY_DURATION_SEC and orb.Parent and root.Parent do
			local angle = (os.clock() - startTime) * 4.2
			local pos = root.Position + Vector3.new(math.cos(angle) * 7, 1.5, math.sin(angle) * 7)
			orb.CFrame = CFrame.lookAt(pos, root.Position)
			task.wait(0.03)
		end
		if orb.Parent then
			orb:Destroy()
		end
	end)
end

local function clearArenaMinions()
	for _, inst in ipairs(activeArenaMinions) do
		if inst and inst.Parent then
			inst:Destroy()
		end
	end
	table.clear(activeArenaMinions)
end

local function runTimeFreezeEvent(action: { [string]: any }, entry: { [string]: any })
	task.spawn(function()
		local root = ProtagonistAI.getRootPart()
		if not root then
			return
		end

		local telemetryBefore = ProtagonistAI.getTelemetry()
		local duration = math.max(1.5, (tonumber(action.timeFreezeMs) or tonumber(entry.timeFreezeMs) or PHYS.TIME_FREEZE_DEFAULT_MS) / 1000)
		local isSabotage = entry.alignment == "sabotage"
		local stepsDelta = scaleStepsDelta(tonumber(action.blocksDelta) or entry.blocksDelta, entry.alignment)

		SoundManager.playGiftSound({
			modelName = tostring(entry.modelName or entry.brainrotName),
			alignment = entry.alignment,
			donor = action.user,
			currentBlock = telemetryBefore.currentBlock,
			cycle = telemetryBefore.cycle,
			pos = root.Position,
		})

		if isSabotage and ProtagonistAI.isFinishCountdownActive() then
			local anticipatedDrop = math.max(math.abs(stepsDelta), GameConfig.COUNTDOWN_BREAK_MIN_DROP_BLOCKS)
			ProtagonistAI.cancelFinishCountdown(action.user, anticipatedDrop, true)
		end

		ProtagonistAI.setFrozen(true)
		SkyManager.setTimeFreeze(true, entry.alignment)
		broadcastEvent:FireAllClients("TimeFreeze", {
			duration = duration,
			donor = action.user,
			label = entry.brainrotName,
			alignment = entry.alignment,
		})

		local targetPos = root.Position
		local actorModel: Model
		local actorMover: BasePart
		local stopActorVfx: () -> ()

		if isSabotage then
			-- Giant Sahur drops in front of the avatar with Anime-Charging-Rush loop
			local impactCF = CFrame.lookAt(targetPos + root.CFrame.LookVector * 4.5 + Vector3.new(0, 1.5, 0), targetPos)
			local spawnCF = impactCF + Vector3.new(0, 75, 0)
			actorModel, actorMover = spawnBrainrotActor(entry, spawnCF, stepsDelta)
			stopActorVfx = attachLoopVfx(actorMover, entry.vfxLoop or "Anime-Charging-Rush")

			TweenService:Create(actorMover, TweenInfo.new(duration * 0.88, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), {
				CFrame = impactCF,
			}):Play()
		else
			-- Radiant Bombardino VIP beam + Brainrot behind player with Anime-Charging-Rush loop
			local beam = Instance.new("Part")
			beam.Name = "BombardinoVipBeam"
			beam.Anchored = true
			beam.CanCollide = false
			beam.CanTouch = false
			beam.Material = Enum.Material.Neon
			beam.Color = Color3.fromRGB(255, 220, 75)
			beam.Transparency = 0.25
			beam.Size = Vector3.new(10, 140, 10)
			beam.CFrame = CFrame.new(targetPos + Vector3.new(0, 70, 0))
			beam.Parent = Workspace
			Debris:AddItem(beam, duration)

			local curBlock = telemetryBefore.currentBlock
			local spawnCF = if telemetryBefore.cycle == 1
				then MapBuilder.getCFrameForBlock(math.max(0, curBlock - 2.0))
				else CFrame.lookAt(targetPos - root.CFrame.LookVector * 8 + Vector3.new(0, 2, 0), targetPos)
			actorModel, actorMover = spawnBrainrotActor(entry, spawnCF, stepsDelta)
			stopActorVfx = attachLoopVfx(actorMover, entry.vfxLoop or "Anime-Charging-Rush")
		end

		task.wait(duration)

		SkyManager.setTimeFreeze(false)
		ProtagonistAI.setFrozen(false)

		local telemetry = ProtagonistAI.getTelemetry()
		if isSabotage then
			SoundManager.playPunchImpact(root.Position)
			broadcastEvent:FireAllClients("CameraShake", { intensity = 1.9 })

			-- Unconditional Anime-Heavy-Punch explosion right before Ragdoll for Sahur!
			if entry.vfxImpact == "Anime-Heavy-Punch" then
				EffectsManager.spawnHeavyPunchVfx(root.Position)
			end

			local stopRootVfx = attachLoopVfx(root, entry.vfxLoop or "Anime-Charging-Rush")
			local function cleanupSabotage()
				stopActorVfx()
				stopRootVfx()
				if actorModel and actorModel.Parent then
					actorModel:Destroy()
				end
			end

			if telemetry.cycle == 1 then
				local clampedDelta = computeClampedSabotageSteps(telemetry, stepsDelta)
				ProtagonistAI.applySabotageImpact(
					clampedDelta,
					action.user,
					computeEventDuration(clampedDelta),
					entry.impulseSpeed or 160,
					function(floatBlock: number)
						if actorModel.Parent then
							local followCF = MapBuilder.getCFrameForBlock(math.min(GameConfig.CYCLE1_TOTAL_BLOCKS, floatBlock + 2.2))
							actorModel:PivotTo(CFrame.lookAt(followCF.Position + Vector3.new(0, 1.5, 0), followCF.Position - followCF.LookVector * 6))
						end
					end,
					cleanupSabotage
				)
			else
				ProtagonistAI.applyDamage(math.abs(scaleHpDelta(tonumber(action.hpDelta) or entry.hpDelta or 50)))
				ProtagonistAI.applySabotageImpact(0, action.user, computeEventDuration(stepsDelta), 95, nil, cleanupSabotage)
			end
		else
			SoundManager.startDragLoop(root)
			broadcastEvent:FireAllClients("CameraShake", { intensity = 0.9 })
			local stopRootVfx = attachLoopVfx(root, entry.vfxLoop or "Anime-Charging-Rush")

			local function cleanupDrag()
				stopActorVfx()
				stopRootVfx()
				if actorModel and actorModel.Parent then
					actorModel:Destroy()
				end
			end

			if telemetry.cycle == 1 then
				ProtagonistAI.dragBlocks(stepsDelta, action.user, {
					skipCountdown = entry.skipCountdown == true,
					duration = computeEventDuration(stepsDelta),
					onStep = function(floatBlock: number)
						if actorModel.Parent then
							local behindCF = MapBuilder.getCFrameForBlock(math.max(0, floatBlock - PHYS.DRAG_BRAINROT_BEHIND_BLOCKS))
							actorModel:PivotTo(behindCF + Vector3.new(0, 1.2, 0))
						end
					end,
					onDone = cleanupDrag,
				})
			else
				clearArenaMinions()
				ProtagonistAI.heal(math.abs(scaleHpDelta(tonumber(action.hpDelta) or 100)), true)
				Debris:AddItem(actorModel, 1.4)
				task.delay(1.3, cleanupDrag)
			end
		end
	end)
end

function EffectsManager.execute(action: { [string]: any }, onForceCycle: ((cycle: number, stage: number) -> ())?)
	EffectsManager.ensureVfxTemplates()

	if action.action == "force_cycle" then
		if onForceCycle then
			onForceCycle(tonumber(action.targetCycle) or 1, tonumber(action.targetStage) or 1)
		end
		return
	end

	local entry = resolveCatalogEntry(action)
	if (tonumber(action.timeFreezeMs) or entry.timeFreezeMs or 0) >= 1500
		or action.action == "spawn_boss_tuntun"
		or action.action == "angel_boost"
	then
		runTimeFreezeEvent(action, entry)
		return
	end

	local root = ProtagonistAI.getRootPart()
	if not root then
		return
	end

	local telemetry = ProtagonistAI.getTelemetry()
	local stepsDelta = scaleStepsDelta(tonumber(action.blocksDelta) or entry.blocksDelta, entry.alignment)
	local hpDelta = scaleHpDelta(tonumber(action.hpDelta) or entry.hpDelta)
	local vfxName = tostring(entry.vfxLoop or "Anime-Dash")

	SoundManager.playGiftSound({
		modelName = tostring(entry.modelName or entry.brainrotName),
		alignment = entry.alignment,
		donor = action.user,
		currentBlock = telemetry.currentBlock,
		cycle = telemetry.cycle,
		pos = root.Position,
	})

	if entry.alignment == "help" then
		-- BEM: Spawn static-pose Brainrot behind player, attach loop VFX, and drag up via LinearVelocity!
		local behindCF = if telemetry.cycle == 1
			then MapBuilder.getCFrameForBlock(math.max(0, telemetry.currentBlock - 2.0))
			else CFrame.lookAt(root.Position - root.CFrame.LookVector * 8 + Vector3.new(0, 1.2, 0), root.Position)
		local actorModel, actorMover = spawnBrainrotActor(entry, behindCF, stepsDelta)
		local stopActorVfx = attachLoopVfx(actorMover, vfxName)
		local stopRootVfx = attachLoopVfx(root, vfxName)

		spawnImpactBurst(root.Position, entry.color or Color3.fromRGB(55, 240, 145), 14)

		if entry.special == "speed_aura" then
			ProtagonistAI.grantSpeedAura(PHYS.SPEED_AURA_BONUS, PHYS.SPEED_AURA_DURATION_SEC)
		elseif entry.special == "shark_ally" then
			spawnOrbitingSharkAlly(root)
		end

		if telemetry.cycle == 1 then
			SoundManager.startDragLoop(root)
			local function cleanupDrag()
				stopActorVfx()
				stopRootVfx()
				if actorModel and actorModel.Parent then
					actorModel:Destroy()
				end
			end

			ProtagonistAI.dragBlocks(stepsDelta, action.user, {
				skipCountdown = entry.skipCountdown == true,
				duration = computeEventDuration(stepsDelta),
				onStep = function(floatBlock: number)
					if actorModel.Parent then
						local followCF = MapBuilder.getCFrameForBlock(math.max(0, floatBlock - PHYS.DRAG_BRAINROT_BEHIND_BLOCKS))
						actorModel:PivotTo(followCF + Vector3.new(0, 1.0, 0))
					end
				end,
				onDone = cleanupDrag,
			})
		else
			local grantShield = (entry.special == "pirouette")
			ProtagonistAI.heal(math.abs(hpDelta), grantShield)
			task.delay(1.2, function()
				stopActorVfx()
				stopRootVfx()
				if actorModel.Parent then
					actorModel:Destroy()
				end
			end)
		end
	else
		-- MAL: Spawn Brainrot in front, rush into collision, trigger VectorForce Ragdoll!
		local spawnCF = if telemetry.cycle == 1
			then (function()
				local frontCF = MapBuilder.getCFrameForBlock(math.min(GameConfig.CYCLE1_TOTAL_BLOCKS, telemetry.currentBlock + PHYS.SABOTAGE_SPAWN_AHEAD_BLOCKS))
				return CFrame.lookAt(frontCF.Position + Vector3.new(0, 1.2, 0), frontCF.Position - frontCF.LookVector * 10)
			end)()
			else CFrame.lookAt(root.Position + root.CFrame.LookVector * 16 + Vector3.new(0, 1.5, 0), root.Position)

		local actorModel, actorMover = spawnBrainrotActor(entry, spawnCF, stepsDelta)
		local stopActorVfx = attachLoopVfx(actorMover, vfxName)

		local impactCF = CFrame.lookAt(root.Position + root.CFrame.LookVector * 2.4 + Vector3.new(0, 0.8, 0), root.Position)
		local lungeTween = TweenService:Create(actorMover, TweenInfo.new(PHYS.SABOTAGE_LUNGE_DURATION_SEC, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = impactCF,
		})
		lungeTween:Play()

		task.delay(math.max(0.05, PHYS.SABOTAGE_LUNGE_DURATION_SEC - 0.01), function()
			lungeTween:Cancel()
			if not root.Parent then
				stopActorVfx()
				if actorModel.Parent then
					actorModel:Destroy()
				end
				return
			end

			SoundManager.playPunchImpact(root.Position)
			spawnImpactBurst(root.Position, entry.color or Color3.fromRGB(255, 55, 85), 18)
			broadcastEvent:FireAllClients("CameraShake", { intensity = 0.85 })

			local stopRootVfx = attachLoopVfx(root, vfxName)
			local function cleanupSabotage()
				stopActorVfx()
				stopRootVfx()
				if actorModel and actorModel.Parent then
					actorModel:Destroy()
				end
			end

			if telemetry.cycle == 1 then
				local clampedDelta = computeClampedSabotageSteps(telemetry, stepsDelta)
				ProtagonistAI.applySabotageImpact(
					clampedDelta,
					action.user,
					computeEventDuration(clampedDelta),
					entry.impulseSpeed or 75,
					function(floatBlock: number)
						if actorModel.Parent then
							local followCF = MapBuilder.getCFrameForBlock(math.min(GameConfig.CYCLE1_TOTAL_BLOCKS, floatBlock + 1.8))
							actorModel:PivotTo(CFrame.lookAt(followCF.Position + Vector3.new(0, 1.0, 0), followCF.Position - followCF.LookVector * 6))
						end
					end,
					cleanupSabotage
				)
			else
				ProtagonistAI.applyDamage(math.abs(hpDelta))
				ProtagonistAI.applySabotageImpact(0, action.user, computeEventDuration(stepsDelta), 65, nil, cleanupSabotage)
			end
		end)
	end
end

return EffectsManager
