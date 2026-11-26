local GameConfig = {}

GameConfig.MIDDLEWARE_URL = "http://127.0.0.1:3001"
GameConfig.POLL_INTERVAL = 1.0
GameConfig.STATE_REPORT_INTERVAL = 1.0

GameConfig.CYCLE1_STAGES = 5
GameConfig.CYCLE1_TOTAL_BLOCKS = 100
GameConfig.BLOCK_STEP_HEIGHT = 1.5
GameConfig.BLOCK_STEP_DEPTH = 4.0
GameConfig.PATH_WIDTH = 16.0

GameConfig.CYCLE2_DURATION_SECONDS = 900 -- 15 minutos (PLAN.md)
GameConfig.PROTAGONIST_MAX_HP = 100

GameConfig.NEAR_MISS_CLIMB_MIN = 0.85
GameConfig.NEAR_MISS_CLIMB_MAX = 0.96
GameConfig.NEAR_MISS_CLUTCH_DURATION = 5.0

GameConfig.ANTI_STUCK_SECONDS = 8.0
GameConfig.ANTI_STUCK_MIN_DISTANCE = 3.0
GameConfig.ANTI_STUCK_DASH_BLOCKS = 3

GameConfig.SKY_THEMES = {
	{
		name = "Dia",
		clockTime = 13.0,
		brightness = 2.2,
		ambient = Color3.fromRGB(115, 130, 155),
		outdoorAmbient = Color3.fromRGB(140, 165, 195),
		colorShiftTop = Color3.fromRGB(200, 225, 255),
		atmosphereColor = Color3.fromRGB(190, 220, 255),
		haze = 1.2,
		bloomIntensity = 0.25,
	},
	{
		name = "Tarde",
		clockTime = 17.6,
		brightness = 1.8,
		ambient = Color3.fromRGB(145, 95, 70),
		outdoorAmbient = Color3.fromRGB(190, 120, 75),
		colorShiftTop = Color3.fromRGB(255, 145, 70),
		atmosphereColor = Color3.fromRGB(255, 155, 90),
		haze = 2.0,
		bloomIntensity = 0.45,
	},
	{
		name = "Noite Escura",
		clockTime = 0.5,
		brightness = 0.8,
		ambient = Color3.fromRGB(35, 42, 75),
		outdoorAmbient = Color3.fromRGB(45, 55, 95),
		colorShiftTop = Color3.fromRGB(30, 40, 90),
		atmosphereColor = Color3.fromRGB(25, 35, 80),
		haze = 2.5,
		bloomIntensity = 0.85,
	},
	{
		name = "Galáxia",
		clockTime = 22.5,
		brightness = 1.15,
		ambient = Color3.fromRGB(95, 45, 140),
		outdoorAmbient = Color3.fromRGB(120, 60, 185),
		colorShiftTop = Color3.fromRGB(175, 70, 255),
		atmosphereColor = Color3.fromRGB(140, 50, 220),
		haze = 2.8,
		bloomIntensity = 1.1,
	},
	{
		name = "Céu Dourado",
		clockTime = 10.5,
		brightness = 2.8,
		ambient = Color3.fromRGB(175, 145, 85),
		outdoorAmbient = Color3.fromRGB(235, 195, 110),
		colorShiftTop = Color3.fromRGB(255, 225, 125),
		atmosphereColor = Color3.fromRGB(255, 225, 140),
		haze = 1.5,
		bloomIntensity = 0.95,
	},
}

return GameConfig
