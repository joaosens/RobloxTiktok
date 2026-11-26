local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local ProtagonistAI = require(script.Parent:WaitForChild("ProtagonistAI"))
local SkyManager = require(script.Parent:WaitForChild("SkyManager"))

local EffectsManager = {}

local remotesFolder = ReplicatedStorage:WaitForChild("BrainrotRemotes")
local broadcastEvent = remotesFolder:WaitForChild("BroadcastEvent") :: RemoteEvent

local activeArenaMinions: { Instance } = {}

local function playActionSfx(pos: Vector3, soundId: string, volume: number, pitch: number?)
	local emitter = Instance.new("Part")
	emitter.Name = "BrainrotSfxAnchor"
	emitter.Anchored = true
	emitter.CanCollide = false
	emitter.CanTouch = false
	emitter.Transparency = 1
	emitter.Size = Vector3.new(1, 1, 1)
	emitter.CFrame = CFrame.new(pos)
	emitter.Parent = Workspace

	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = volume
	sound.PlaybackSpeed = pitch or 1.0
	sound.RollOffMinDistance = 45
	sound.RollOffMaxDistance = 260
	sound.Parent = emitter

	pcall(function()
		sound:Play()
	end)
	Debris:AddItem(emitter, 3.0)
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
		brainrotName = tostring(action.giftLabel or (if isHelp then "Aliado Brainrot" else "Inimigo Brainrot")),
		alignment = if isHelp then "help" else "sabotage",
		action = tostring(action.action or "push_back"),
		blocksDelta = delta,
		hpDelta = tonumber(action.hpDelta) or (if isHelp then 15 else -8),
		timeFreezeMs = tonumber(action.timeFreezeMs) or 0,
		skipCountdown = false,
		ragdollDuration = 0.85,
		impulseSpeed = 70,
		special = "",
		color = if isHelp then Color3.fromRGB(255, 215, 70) else Color3.fromRGB(255, 55, 85),
		scale = 1.1,
		emoji = if isHelp then "✨" else "💥",
	}
end

local function createBrainrotPlaceholder(
	entry: { [string]: any },
	spawnCFrame: CFrame,
	stepsDelta: number
): (Model, BasePart)
	local scale = tonumber(entry.scale) or 1.1
	local isHelp = entry.alignment == "help"
	local model = Instance.new("Model")
	model.Name = "BrainrotPlaceholder_" .. tostring(entry.id or "unit")

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Anchored = true
	body.CanCollide = false
	body.CanTouch = false
	body.Material = Enum.Material.Neon
	body.Color = entry.color or (if isHelp then Color3.fromRGB(255, 215, 70) else Color3.fromRGB(255, 55, 85))
	body.Size = Vector3.new(3.2 * scale, 4.4 * scale, 2.8 * scale)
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
	eyeL.Size = Vector3.new(0.6 * scale, 0.6 * scale, 0.4 * scale)
	eyeL.CFrame = spawnCFrame * CFrame.new(-0.75 * scale, 1.1 * scale, -1.45 * scale)
	eyeL.Parent = model

	local eyeR = eyeL:Clone()
	eyeR.Name = "EyeR"
	eyeR.CFrame = spawnCFrame * CFrame.new(0.75 * scale, 1.1 * scale, -1.45 * scale)
	eyeR.Parent = model

	local weld1 = Instance.new("WeldConstraint")
	weld1.Part0 = body
	weld1.Part1 = eyeL
	weld1.Parent = body

	local weld2 = Instance.new("WeldConstraint")
	weld2.Part0 = body
	weld2.Part1 = eyeR
	weld2.Parent = body

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.new(0, 220, 0, 62)
	billboard.StudsOffset = Vector3.new(0, 3.6 * scale, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = body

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
	nameLbl.Text = string.format("%s %s", tostring(entry.emoji or ""), string.upper(tostring(entry.brainrotName)))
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

	model.PrimaryPart = body
	model.Parent = Workspace
	Debris:AddItem(model, 2.2)
	return model, body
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
		while os.clock() - startTime < 8.0 and orb.Parent and root.Parent do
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

		local duration = math.max(1.5, (tonumber(action.timeFreezeMs) or tonumber(entry.timeFreezeMs) or 2000) / 1000)
		local isSabotage = entry.alignment == "sabotage"
		local stepsDelta = tonumber(action.blocksDelta) or entry.blocksDelta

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
		if isSabotage then
			-- Giant Tung Tung Tung Sahur meteor slamming down in front of the avatar
			local spawnCF = CFrame.new(targetPos + root.CFrame.LookVector * 6 + Vector3.new(0, 85, 0), targetPos)
			local _, body = createBrainrotPlaceholder(entry, spawnCF, stepsDelta)
			local fire = Instance.new("Fire")
			fire.Size = 24
			fire.Heat = 18
			fire.Parent = body

			TweenService:Create(body, TweenInfo.new(duration * 0.88, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), {
				CFrame = CFrame.new(targetPos + root.CFrame.LookVector * 3 + Vector3.new(0, 2, 0), targetPos),
			}):Play()
		else
			-- Radiant Gigachad Dourado beam + statue behind the avatar
			local beam = Instance.new("Part")
			beam.Name = "GigachadBeam"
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

			local spawnCF = CFrame.lookAt(targetPos - root.CFrame.LookVector * 9 + Vector3.new(0, 4, 0), targetPos)
			createBrainrotPlaceholder(entry, spawnCF, stepsDelta)
		end

		task.wait(duration)

		SkyManager.setTimeFreeze(false)
		ProtagonistAI.setFrozen(false)

		local telemetry = ProtagonistAI.getTelemetry()
		if isSabotage then
			playActionSfx(root.Position, GameConfig.IMPACT_SFX_ID, 0.9, 0.72)
			spawnImpactBurst(root.Position, Color3.fromRGB(255, 55, 45), 36)
			broadcastEvent:FireAllClients("CameraShake", { intensity = 1.8 })
			if telemetry.cycle == 1 then
				ProtagonistAI.applySabotageImpact(
					stepsDelta,
					action.user,
					entry.ragdollDuration or 1.45,
					entry.impulseSpeed or 135
				)
			else
				ProtagonistAI.applyDamage(math.abs(tonumber(action.hpDelta) or entry.hpDelta or 50))
				ProtagonistAI.applySabotageImpact(0, action.user, 1.0, 95)
			end
		else
			playActionSfx(root.Position, GameConfig.BOOST_SFX_ID, 0.85, 1.35)
			spawnImpactBurst(root.Position, Color3.fromRGB(255, 225, 85), 32)
			broadcastEvent:FireAllClients("CameraShake", { intensity = 0.9 })
			if telemetry.cycle == 1 then
				ProtagonistAI.pushBlocks(stepsDelta, action.user, {
					skipCountdown = entry.skipCountdown == true,
				})
			else
				clearArenaMinions()
				ProtagonistAI.heal(math.abs(tonumber(action.hpDelta) or 100), true)
			end
		end
	end)
end

function EffectsManager.execute(action: { [string]: any }, onForceCycle: ((cycle: number, stage: number) -> ())?)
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
	local stepsDelta = tonumber(action.blocksDelta) or entry.blocksDelta
	local hpDelta = tonumber(action.hpDelta) or entry.hpDelta

	if entry.alignment == "help" then
		-- Spawn Brainrot ally BEHIND the avatar and lunge forward to boost
		local startPos = root.Position - root.CFrame.LookVector * 14 + Vector3.new(0, 1.2, 0)
		local spawnCF = CFrame.lookAt(startPos, root.Position)
		local _, body = createBrainrotPlaceholder(entry, spawnCF, stepsDelta)

		local targetCF = CFrame.lookAt(root.Position - root.CFrame.LookVector * 2.5, root.Position + root.CFrame.LookVector * 6)
		if entry.special == "pirouette" then
			targetCF = targetCF * CFrame.Angles(0, math.rad(360), 0)
		end
		TweenService:Create(body, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = targetCF,
		}):Play()

		playActionSfx(root.Position, GameConfig.BOOST_SFX_ID, 0.55, 1.25)
		spawnImpactBurst(root.Position, entry.color or Color3.fromRGB(55, 240, 145), 14)

		if entry.special == "speed_aura" then
			ProtagonistAI.grantSpeedAura(14, 5.0)
		elseif entry.special == "shark_ally" then
			spawnOrbitingSharkAlly(root)
		end

		if telemetry.cycle == 1 then
			ProtagonistAI.pushBlocks(stepsDelta, action.user, { skipCountdown = entry.skipCountdown == true })
		else
			local grantShield = (entry.special == "pirouette")
			ProtagonistAI.heal(math.abs(hpDelta), grantShield)
		end
	else
		-- Spawn Brainrot enemy IN FRONT of the avatar, lunge into them, play impact SFX & trigger Ragdoll!
		local startPos = root.Position + root.CFrame.LookVector * 16 + Vector3.new(0, 1.5, 0)
		local spawnCF = CFrame.lookAt(startPos, root.Position)
		local _, body = createBrainrotPlaceholder(entry, spawnCF, stepsDelta)

		TweenService:Create(body, TweenInfo.new(0.20, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
			CFrame = CFrame.lookAt(root.Position + root.CFrame.LookVector * 1.8, root.Position),
		}):Play()

		task.delay(0.18, function()
			if not root.Parent then
				return
			end
			playActionSfx(root.Position, GameConfig.IMPACT_SFX_ID, 0.75, 0.95)
			spawnImpactBurst(root.Position, entry.color or Color3.fromRGB(255, 55, 85), 16)
			broadcastEvent:FireAllClients("CameraShake", { intensity = 0.75 })

			if telemetry.cycle == 1 then
				ProtagonistAI.applySabotageImpact(
					stepsDelta,
					action.user,
					entry.ragdollDuration or 0.85,
					entry.impulseSpeed or 70
				)
			else
				ProtagonistAI.applyDamage(math.abs(hpDelta))
				ProtagonistAI.applySabotageImpact(0, action.user, 0.55, 55)
			end
		end)
	end
end

return EffectsManager
