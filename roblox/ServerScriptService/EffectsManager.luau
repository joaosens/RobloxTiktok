local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ProtagonistAI = require(script.Parent:WaitForChild("ProtagonistAI"))
local SkyManager = require(script.Parent:WaitForChild("SkyManager"))

local EffectsManager = {}

local remotesFolder = ReplicatedStorage:WaitForChild("BrainrotRemotes")
local broadcastEvent = remotesFolder:WaitForChild("BroadcastEvent") :: RemoteEvent

local function spawnImpactBurst(pos: Vector3, color: Color3, maxRadius: number)
	local ring = Instance.new("Part")
	ring.Name = "ImpactBurst"
	ring.Shape = Enum.PartType.Ball
	ring.Anchored = true
	ring.CanCollide = false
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

local function spawnTuntunMeteor(targetPos: Vector3, isEpic: boolean)
	local scale = if isEpic then 1.5 else 1.0
	local meteor = Instance.new("Model")
	meteor.Name = "TuntunSahurMeteor"

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Shape = Enum.PartType.Cylinder
	body.Anchored = true
	body.CanCollide = false
	body.Material = Enum.Material.WoodPlanks
	body.Color = Color3.fromRGB(165, 105, 55)
	body.Size = Vector3.new(14 * scale, 7 * scale, 7 * scale)
	body.CFrame = CFrame.new(targetPos + Vector3.new(0, 95, 0)) * CFrame.Angles(0, 0, math.rad(90))
	body.Parent = meteor

	local fire = Instance.new("Fire")
	fire.Size = 20 * scale
	fire.Heat = 15
	fire.Parent = body

	meteor.Parent = Workspace

	local endCFrame = CFrame.new(targetPos + Vector3.new(0, 4, 0)) * CFrame.Angles(0, 0, math.rad(90))
	TweenService:Create(body, TweenInfo.new(1.75, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), {
		CFrame = endCFrame,
	}):Play()

	Debris:AddItem(meteor, 2.5)
end

local function spawnMiniBot(targetPos: Vector3)
	local bot = Instance.new("Part")
	bot.Name = "MiniBrainrot"
	bot.Anchored = true
	bot.CanCollide = false
	bot.Material = Enum.Material.Neon
	bot.Color = Color3.fromRGB(255, 65, 145)
	bot.Size = Vector3.new(3.5, 3.5, 3.5)
	bot.CFrame = CFrame.new(targetPos + Vector3.new(math.random(-6, 6), 14, math.random(-6, 6)))
	bot.Parent = Workspace

	TweenService:Create(bot, TweenInfo.new(0.45, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), {
		CFrame = CFrame.new(targetPos),
	}):Play()
	Debris:AddItem(bot, 1.2)
end

local function runTimeFreezeEvent(action: {
	user: string,
	giftLabel: string,
	alignment: string,
	action: string,
	blocksDelta: number?,
	hpDelta: number?,
	timeFreezeMs: number?,
	epic: boolean?,
})
	task.spawn(function()
		local root = ProtagonistAI.getRootPart()
		if not root then
			return
		end

		local duration = math.max(1.5, (action.timeFreezeMs or 2000) / 1000)
		ProtagonistAI.setFrozen(true)
		SkyManager.setTimeFreeze(true, action.alignment)
		broadcastEvent:FireAllClients("TimeFreeze", {
			duration = duration,
			donor = action.user,
			label = action.giftLabel,
			alignment = action.alignment,
		})

		local targetPos = root.Position
		if action.action == "spawn_boss_tuntun" then
			spawnTuntunMeteor(targetPos, action.epic == true)
		else
			local beam = Instance.new("Part")
			beam.Name = "AngelBeam"
			beam.Anchored = true
			beam.CanCollide = false
			beam.Material = Enum.Material.Neon
			beam.Color = Color3.fromRGB(255, 225, 95)
			beam.Transparency = 0.25
			beam.Size = Vector3.new(8, 120, 8)
			beam.CFrame = CFrame.new(targetPos + Vector3.new(0, 60, 0))
			beam.Parent = Workspace
			Debris:AddItem(beam, duration)
		end

		task.wait(duration)

		SkyManager.setTimeFreeze(false)
		ProtagonistAI.setFrozen(false)

		local telemetry = ProtagonistAI.getTelemetry()
		if action.action == "spawn_boss_tuntun" then
			spawnImpactBurst(root.Position, Color3.fromRGB(255, 75, 45), 32)
			broadcastEvent:FireAllClients("CameraShake", { intensity = 1.6 })
			if telemetry.cycle == 1 then
				ProtagonistAI.pushBlocks(action.blocksDelta or -50)
			else
				ProtagonistAI.applyDamage(math.abs(action.hpDelta or 40))
			end
		else
			spawnImpactBurst(root.Position, Color3.fromRGB(110, 255, 165), 26)
			broadcastEvent:FireAllClients("CameraShake", { intensity = 0.8 })
			if telemetry.cycle == 1 then
				ProtagonistAI.pushBlocks(action.blocksDelta or 50)
			else
				ProtagonistAI.heal(math.abs(action.hpDelta or 80), true)
			end
		end
	end)
end

function EffectsManager.execute(action: {
	action: string,
	user: string,
	giftLabel: string,
	alignment: string,
	blocksDelta: number?,
	hpDelta: number?,
	timeFreezeMs: number?,
	epic: boolean?,
}, onForceCycle: ((cycle: number, stage: number) -> ())?)
	if action.action == "force_cycle" then
		if onForceCycle then
			onForceCycle((action :: any).targetCycle or 1, (action :: any).targetStage or 1)
		end
		return
	end

	if action.action == "spawn_boss_tuntun" or action.action == "angel_boost" then
		runTimeFreezeEvent(action)
		return
	end

	local root = ProtagonistAI.getRootPart()
	if not root then
		return
	end

	local telemetry = ProtagonistAI.getTelemetry()
	if action.action == "spawn_minibot" or action.action == "mini_bomb" then
		spawnMiniBot(root.Position)
	end

	if action.alignment == "help" then
		spawnImpactBurst(root.Position, Color3.fromRGB(55, 240, 145), 10)
		if telemetry.cycle == 1 then
			ProtagonistAI.pushBlocks(action.blocksDelta or 3)
		else
			ProtagonistAI.heal(math.abs(action.hpDelta or 8), false)
		end
	else
		spawnImpactBurst(root.Position, Color3.fromRGB(255, 65, 105), 10)
		broadcastEvent:FireAllClients("CameraShake", { intensity = 0.45 })
		if telemetry.cycle == 1 then
			ProtagonistAI.pushBlocks(action.blocksDelta or -3)
		else
			ProtagonistAI.applyDamage(math.abs(action.hpDelta or 5))
		end
	end
end

return EffectsManager
