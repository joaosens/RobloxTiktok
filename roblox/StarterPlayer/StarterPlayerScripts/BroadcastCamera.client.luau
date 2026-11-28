local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local CAM = GameConfig.CAMERA

local remotes = ReplicatedStorage:WaitForChild("BrainrotRemotes")
local broadcastEvent = remotes:WaitForChild("BroadcastEvent") :: RemoteEvent

local shakeIntensity = 0
local zoomBonus = 0
local countdownZoomBonus = 0
local cameraInitialized = false

local existingAudioFolder = SoundService:FindFirstChild("BrainrotClientAudio")
if existingAudioFolder then
	existingAudioFolder:Destroy()
end

local clientAudioFolder = Instance.new("Folder")
clientAudioFolder.Name = "BrainrotClientAudio"
clientAudioFolder.Parent = SoundService

local channelSounds: { [string]: Sound } = {}
local activeMemeSound: Sound? = nil

local function playClientOneShot(soundId: string, volume: number, pitch: number, isMeme: boolean?)
	if type(soundId) ~= "string" or soundId == "" then
		return
	end
	if isMeme == true and activeMemeSound then
		local prev = activeMemeSound
		activeMemeSound = nil
		pcall(function()
			prev:Stop()
		end)
		if prev.Parent then
			prev:Destroy()
		end
	end
	local sound = Instance.new("Sound")
	sound.Name = if isMeme == true then "ClientMemeOneShot" else "ClientOneShot"
	sound.SoundId = soundId
	sound.Volume = math.clamp(volume, 0, 2)
	sound.PlaybackSpeed = math.clamp(pitch, 0.25, 3.0)
	sound.Looped = false
	sound.Parent = clientAudioFolder

	if isMeme == true then
		activeMemeSound = sound
		pcall(function()
			sound:Play()
		end)
	else
		local ok = pcall(function()
			SoundService:PlayLocalSound(sound)
		end)
		if not ok then
			pcall(function()
				sound:Play()
			end)
		end
	end

	local destroyed = false
	sound.Ended:Once(function()
		if activeMemeSound == sound then
			activeMemeSound = nil
		end
		if not destroyed then
			destroyed = true
			sound:Destroy()
		end
	end)
	task.delay(12.0, function()
		if activeMemeSound == sound then
			activeMemeSound = nil
		end
	end)
	Debris:AddItem(sound, 12.0)
end

local function stopClientChannel(channel: string, fadeOut: number?)
	local existing = channelSounds[channel]
	if not existing then
		return
	end
	channelSounds[channel] = nil
	if existing.Parent then
		local dur = math.max(0.05, fadeOut or 0.25)
		TweenService:Create(existing, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Volume = 0,
		}):Play()
		Debris:AddItem(existing, dur + 0.08)
	end
end

local function startClientChannel(
	channel: string,
	soundId: string,
	volume: number,
	pitch: number,
	looped: boolean,
	fadeIn: number?
)
	if type(soundId) ~= "string" or soundId == "" then
		stopClientChannel(channel, fadeIn)
		return
	end

	stopClientChannel(channel, 0.15)

	local targetVol = math.clamp(volume, 0, 2)
	local fadeDur = tonumber(fadeIn) or 0
	local sound = Instance.new("Sound")
	sound.Name = "ClientChannel_" .. channel
	sound.SoundId = soundId
	sound.PlaybackSpeed = math.clamp(pitch, 0.25, 3.0)
	sound.Looped = looped
	sound.Volume = if fadeDur > 0 then 0 else targetVol
	sound.Parent = clientAudioFolder
	channelSounds[channel] = sound

	pcall(function()
		sound:Play()
	end)

	if fadeDur > 0 then
		TweenService:Create(sound, TweenInfo.new(fadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Volume = targetVol,
		}):Play()
	end
end

-- High-impact 12s Summit Countdown HUD (9:16 TikTok OBS friendly)
local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local existingHud = playerGui:FindFirstChild("BrainrotCountdownHud")
if existingHud then
	existingHud:Destroy()
end

local countdownGui = Instance.new("ScreenGui")
countdownGui.Name = "BrainrotCountdownHud"
countdownGui.ResetOnSpawn = false
countdownGui.IgnoreGuiInset = true
countdownGui.DisplayOrder = 50
countdownGui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Name = "CountdownPanel"
panel.AnchorPoint = Vector2.new(0.5, 0)
panel.Position = UDim2.new(0.5, 0, 0.08, 0)
panel.Size = UDim2.new(0.86, 0, 0, 128)
panel.BackgroundColor3 = Color3.fromRGB(16, 18, 30)
panel.BackgroundTransparency = 0.14
panel.BorderSizePixel = 0
panel.Visible = false
panel.Parent = countdownGui

local sizeConstraint = Instance.new("UISizeConstraint")
sizeConstraint.MaxSize = Vector2.new(480, 138)
sizeConstraint.MinSize = Vector2.new(260, 108)
sizeConstraint.Parent = panel

local panelScale = Instance.new("UIScale")
panelScale.Scale = 1
panelScale.Parent = panel

local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 18)
panelCorner.Parent = panel

local panelStroke = Instance.new("UIStroke")
panelStroke.Thickness = 4
panelStroke.Color = Color3.fromRGB(255, 200, 45)
panelStroke.Parent = panel

local titleLabel = Instance.new("TextLabel")
titleLabel.Name = "TitleLabel"
titleLabel.Size = UDim2.new(1, -24, 0.56, 0)
titleLabel.Position = UDim2.new(0, 12, 0, 8)
titleLabel.BackgroundTransparency = 1
titleLabel.Font = Enum.Font.GothamBlack
titleLabel.TextScaled = true
titleLabel.TextColor3 = Color3.fromRGB(255, 245, 210)
titleLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
titleLabel.TextStrokeTransparency = 0.35
titleLabel.Text = "⏳ SEGURA A VITÓRIA! 12s"
titleLabel.Parent = panel

local subLabel = Instance.new("TextLabel")
subLabel.Name = "SubLabel"
subLabel.Size = UDim2.new(1, -24, 0.25, 0)
subLabel.Position = UDim2.new(0, 12, 0.58, 0)
subLabel.BackgroundTransparency = 1
subLabel.Font = Enum.Font.GothamBold
subLabel.TextScaled = true
subLabel.TextColor3 = Color3.fromRGB(255, 110, 130)
subLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
subLabel.TextStrokeTransparency = 0.5
subLabel.Text = "CHAT: MANDE SABOTAGEM AGORA!"
subLabel.Parent = panel

local progressBg = Instance.new("Frame")
progressBg.Name = "ProgressBg"
progressBg.Size = UDim2.new(1, -28, 0, 10)
progressBg.Position = UDim2.new(0, 14, 1, -18)
progressBg.BackgroundColor3 = Color3.fromRGB(40, 44, 64)
progressBg.BorderSizePixel = 0
progressBg.Parent = panel

local progressBgCorner = Instance.new("UICorner")
progressBgCorner.CornerRadius = UDim.new(1, 0)
progressBgCorner.Parent = progressBg

local progressFill = Instance.new("Frame")
progressFill.Name = "ProgressFill"
progressFill.Size = UDim2.fromScale(1, 1)
progressFill.BackgroundColor3 = Color3.fromRGB(255, 200, 45)
progressFill.BorderSizePixel = 0
progressFill.Parent = progressBg

local progressFillCorner = Instance.new("UICorner")
progressFillCorner.CornerRadius = UDim.new(1, 0)
progressFillCorner.Parent = progressFill

local hudStateToken = 0

local function pulseHud(peakScale: number)
	panelScale.Scale = peakScale
	TweenService:Create(
		panelScale,
		TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
end

broadcastEvent.OnClientEvent:Connect(function(eventName: string, data: { [string]: any }?)
	if eventName == "PlaySound" and data then
		playClientOneShot(
			tostring(data.soundId or ""),
			tonumber(data.volume) or 0.75,
			tonumber(data.pitch) or 1.0,
			data.isMeme == true
		)
	elseif eventName == "StartLoopSound" and data then
		startClientChannel(
			tostring(data.channel or "sfx"),
			tostring(data.soundId or ""),
			tonumber(data.volume) or 0.55,
			tonumber(data.pitch) or 1.0,
			data.looped == true,
			tonumber(data.fadeIn)
		)
	elseif eventName == "StopLoopSound" and data then
		stopClientChannel(tostring(data.channel or "sfx"), tonumber(data.fadeOut))
	elseif eventName == "SetChannelVolume" and data then
		local ch = tostring(data.channel or "")
		local existing = channelSounds[ch]
		if existing and existing.Parent then
			existing.Volume = math.clamp(tonumber(data.volume) or 1.0, 0, 2)
		end
	elseif eventName == "CameraShake" and data then
		shakeIntensity = math.max(shakeIntensity, tonumber(data.intensity) or 0.5)
	elseif eventName == "TimeFreeze" and data then
		local dur = tonumber(data.duration) or (GameConfig.PHYSICS.TIME_FREEZE_DEFAULT_MS / 1000)
		zoomBonus = CAM.TIME_FREEZE_ZOOM_BONUS
		task.delay(dur, function()
			zoomBonus = 0
		end)
	elseif eventName == "CountdownUpdate" and data then
		hudStateToken += 1
		if data.active == true then
			local remaining = math.max(0, math.floor(tonumber(data.remaining) or GameConfig.FINISH_COUNTDOWN_SECONDS))
			local total = math.max(1, tonumber(data.total) or GameConfig.FINISH_COUNTDOWN_SECONDS)
			local ratio = math.clamp(remaining / total, 0, 1)
			local isUrgent = remaining <= 5

			countdownZoomBonus = CAM.COUNTDOWN_ZOOM_BONUS
			panel.Visible = true
			panel.BackgroundColor3 = if isUrgent then Color3.fromRGB(48, 14, 24) else Color3.fromRGB(16, 18, 32)
			panelStroke.Color = if isUrgent then Color3.fromRGB(255, 55, 75) else Color3.fromRGB(255, 200, 45)
			titleLabel.TextColor3 = if isUrgent then Color3.fromRGB(255, 230, 230) else Color3.fromRGB(255, 245, 210)
			titleLabel.Text = string.format("⏳ SEGURA A VITÓRIA! %ds", remaining)
			subLabel.TextColor3 = if isUrgent then Color3.fromRGB(255, 195, 95) else Color3.fromRGB(255, 105, 125)
			subLabel.Text = "CHAT: MANDE SABOTAGEM AGORA!"
			progressBg.Visible = true
			progressFill.BackgroundColor3 = if isUrgent then Color3.fromRGB(255, 65, 85) else Color3.fromRGB(255, 205, 50)
			progressFill.Size = UDim2.fromScale(ratio, 1)
			pulseHud(if isUrgent then 1.12 else 1.07)
		else
			countdownZoomBonus = 0
			panel.Visible = false
		end
	elseif eventName == "CountdownBroken" and data then
		hudStateToken += 1
		local myToken = hudStateToken
		local drop = math.max(1, math.floor(tonumber(data.drop) or GameConfig.COUNTDOWN_BREAK_MIN_DROP_BLOCKS))
		local donor = tostring(data.donor or "Chat")

		countdownZoomBonus = 0
		shakeIntensity = math.max(shakeIntensity, 1.15)
		panel.Visible = true
		panel.BackgroundColor3 = Color3.fromRGB(72, 12, 22)
		panelStroke.Color = Color3.fromRGB(255, 40, 70)
		titleLabel.TextColor3 = Color3.fromRGB(255, 235, 235)
		titleLabel.Text = string.format("💥 CONTAGEM QUEBRADA! (-%d BLOCOS)", drop)
		subLabel.TextColor3 = Color3.fromRGB(255, 195, 110)
		subLabel.Text = string.format("%s SABOTOU O TOPO!", string.upper(donor))
		progressBg.Visible = false
		pulseHud(1.16)

		task.delay(2.4, function()
			if hudStateToken == myToken then
				panel.Visible = false
			end
		end)
	elseif eventName == "CountdownComplete" and data then
		hudStateToken += 1
		local myToken = hudStateToken
		local stageNum = math.floor(tonumber(data.stage) or 1)

		countdownZoomBonus = 0
		panel.Visible = true
		panel.BackgroundColor3 = Color3.fromRGB(48, 36, 10)
		panelStroke.Color = Color3.fromRGB(255, 220, 65)
		titleLabel.TextColor3 = Color3.fromRGB(255, 245, 175)
		titleLabel.Text = "🏆 FASE CONCLUÍDA!"
		subLabel.TextColor3 = Color3.fromRGB(165, 255, 195)
		subLabel.Text = string.format("FASE %d VENCIDA — AVANÇANDO!", stageNum)
		progressBg.Visible = false
		pulseHud(1.16)

		task.delay(2.4, function()
			if hudStateToken == myToken then
				panel.Visible = false
			end
		end)
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	local camera = Workspace.CurrentCamera
	local npc = Workspace:FindFirstChild("BrainrotProtagonist")
	local root = if npc then npc:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root or not camera then
		return
	end

	camera.CameraType = Enum.CameraType.Scriptable

	local rootPos = root.Position
	local spiralCenter = GameConfig.SPIRAL_CENTER
	local radialRaw = Vector3.new(rootPos.X - spiralCenter.X, 0, rootPos.Z - spiralCenter.Z)
	local radialDist = radialRaw.Magnitude

	local desiredPos: Vector3
	local lookTarget: Vector3

	if radialDist < CAM.SPIRAL_ZONE_MAX_RADIUS then
		local outward = if radialDist > 0.01 then radialRaw.Unit else Vector3.new(1, 0, 0)
		local tangentForward = Vector3.yAxis:Cross(outward).Unit
		local activeZoom = math.max(zoomBonus, countdownZoomBonus)
		local zoomScale = math.clamp(1 - (activeZoom / 28), 0.62, 1.0)

		local behindOffset = CAM.BEHIND_OFFSET * zoomScale
		local sideOffset = CAM.SIDE_OFFSET * zoomScale
		local heightOffset = CAM.HEIGHT_OFFSET * zoomScale

		desiredPos = rootPos
			- tangentForward * behindOffset
			+ Vector3.new(0, heightOffset, 0)
			+ outward * sideOffset

		lookTarget = rootPos
			+ tangentForward * CAM.LOOK_AHEAD_OFFSET
			+ Vector3.new(0, CAM.LOOK_UP_OFFSET, 0)
	else
		local backDist = math.max(12, CAM.BEHIND_OFFSET - zoomBonus * 0.6)
		desiredPos = rootPos
			- root.CFrame.LookVector * backDist
			+ Vector3.new(0, CAM.HEIGHT_OFFSET, 0)
		lookTarget = rootPos
			+ root.CFrame.LookVector * CAM.LOOK_AHEAD_OFFSET
			+ Vector3.new(0, CAM.LOOK_UP_OFFSET, 0)
	end

	if shakeIntensity > 0.01 then
		desiredPos += Vector3.new(
			(math.random() - 0.5) * shakeIntensity * 2,
			(math.random() - 0.5) * shakeIntensity * 2,
			(math.random() - 0.5) * shakeIntensity * 2
		)
		shakeIntensity = math.max(0, shakeIntensity - dt * CAM.SHAKE_DECAY_RATE)
	end

	local speed = root.AssemblyLinearVelocity.Magnitude
	desiredPos += root.AssemblyLinearVelocity * CAM.VELOCITY_LEAD_SEC

	local targetFov = if zoomBonus > 0
		then CAM.TIME_FREEZE_FOV
		elseif countdownZoomBonus > 0
		then CAM.COUNTDOWN_FOV
		else math.clamp(CAM.BASE_FOV + (speed - CAM.FOV_SPEED_THRESHOLD) * CAM.FOV_SPEED_MULTIPLIER, CAM.MIN_FOV, CAM.MAX_FOV)
	local fovAlpha = 1 - math.exp(-dt * CAM.FOV_LERP_RATE)
	camera.FieldOfView = camera.FieldOfView + (targetFov - camera.FieldOfView) * fovAlpha

	local targetCFrame = CFrame.lookAt(desiredPos, lookTarget)
	if not cameraInitialized then
		cameraInitialized = true
		camera.CFrame = targetCFrame
	else
		local followRate = math.clamp(CAM.FOLLOW_RATE_BASE + speed * CAM.FOLLOW_RATE_SPEED_SCALE, CAM.FOLLOW_RATE_BASE, CAM.FOLLOW_RATE_MAX)
		local alpha = 1 - math.exp(-dt * followRate)
		camera.CFrame = camera.CFrame:Lerp(targetCFrame, alpha)
	end
end)
