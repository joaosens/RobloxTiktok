local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local SkyManager = {}

local atmosphere: Atmosphere
local bloom: BloomEffect
local colorCorrection: ColorCorrectionEffect
local currentStage = 1

local function ensureEffects()
	atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") :: Atmosphere
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end

	bloom = Lighting:FindFirstChildOfClass("BloomEffect") :: BloomEffect
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Parent = Lighting
	end

	colorCorrection = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") :: ColorCorrectionEffect
	if not colorCorrection then
		colorCorrection = Instance.new("ColorCorrectionEffect")
		colorCorrection.Parent = Lighting
	end
end

function SkyManager.init()
	ensureEffects()
	SkyManager.applyStage(1, true)
end

function SkyManager.getStageName(stageIndex: number): string
	local theme = GameConfig.SKY_THEMES[math.clamp(stageIndex, 1, #GameConfig.SKY_THEMES)]
	return theme.name
end

function SkyManager.applyStage(stageIndex: number, instant: boolean?)
	ensureEffects()
	currentStage = math.clamp(stageIndex, 1, #GameConfig.SKY_THEMES)
	local theme = GameConfig.SKY_THEMES[currentStage]
	local isNight = (currentStage == 3)
	local duration = if instant then 0.05 else 1.5
	local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	TweenService:Create(Lighting, info, {
		ClockTime = theme.clockTime,
		Brightness = theme.brightness,
		Ambient = theme.ambient,
		OutdoorAmbient = theme.outdoorAmbient,
		ColorShift_Top = theme.colorShiftTop,
	}):Play()

	TweenService:Create(atmosphere, info, {
		Color = theme.atmosphereColor,
		Decay = theme.colorShiftTop,
		Haze = theme.haze,
		Density = if isNight then 0.22 else 0.32,
	}):Play()

	TweenService:Create(bloom, info, {
		Intensity = theme.bloomIntensity,
		Size = 24,
		Threshold = 1.1,
	}):Play()

	TweenService:Create(colorCorrection, info, {
		Brightness = if isNight then 0.06 else 0,
		Contrast = 0.08,
		Saturation = 0.15,
		TintColor = Color3.fromRGB(255, 255, 255),
	}):Play()
end

function SkyManager.applyBossArenaTheme()
	ensureEffects()
	local info = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(Lighting, info, {
		ClockTime = 21.5,
		Brightness = 1.25,
		Ambient = Color3.fromRGB(60, 30, 50),
		OutdoorAmbient = Color3.fromRGB(85, 45, 70),
		ColorShift_Top = Color3.fromRGB(220, 60, 90),
	}):Play()

	TweenService:Create(atmosphere, info, {
		Color = Color3.fromRGB(160, 55, 85),
		Haze = 2.4,
		Density = 0.35,
	}):Play()

	TweenService:Create(bloom, info, {
		Intensity = 0.9,
		Size = 28,
		Threshold = 1.0,
	}):Play()
end

function SkyManager.setTimeFreeze(active: boolean, alignment: string?)
	ensureEffects()
	local info = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if active then
		local tint = if alignment == "help"
			then Color3.fromRGB(255, 240, 175)
			else Color3.fromRGB(165, 130, 210)
		TweenService:Create(colorCorrection, info, {
			Brightness = -0.22,
			Contrast = 0.35,
			Saturation = -0.35,
			TintColor = tint,
		}):Play()
	else
		TweenService:Create(colorCorrection, info, {
			Brightness = if currentStage == 3 then 0.06 else 0,
			Contrast = 0.08,
			Saturation = 0.15,
			TintColor = Color3.fromRGB(255, 255, 255),
		}):Play()
	end
end

function SkyManager.getCurrentStage(): number
	return currentStage
end

return SkyManager
