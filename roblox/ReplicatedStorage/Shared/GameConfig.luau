local GameConfig = {}

GameConfig.MIDDLEWARE_URL = "http://127.0.0.1:3001"
GameConfig.POLL_INTERVAL = 1.0
GameConfig.STATE_REPORT_INTERVAL = 1.0

-- Cycle 1: 1500-Block Colossal Floating "Rainbow Road" Spiral (4 sweeping 360-degree turns)
-- Total Journey = 5 Stages x 1500 Blocks = 7,500 Blocks
GameConfig.CYCLE1_STAGES = 5
GameConfig.CYCLE1_TOTAL_BLOCKS = 1500
GameConfig.SPIRAL_CENTER = Vector3.new(0, 0, 0)
GameConfig.SPIRAL_BASE_Y = 5.0
GameConfig.SPIRAL_RADIUS = 320.0
GameConfig.SPIRAL_BLOCKS_PER_TURN = 375
GameConfig.BLOCK_STEP_HEIGHT = 0.42 -- <= 0.45 studs; 157.5 studs vertical clearance per turn (summit Y ~ 635)
GameConfig.BLOCK_STEP_DEPTH = 5.36 -- Centerline chord ~5.362 studs per spiral plate
GameConfig.SPIRAL_PLATE_LENGTH = 6.3 -- Exceeds outer chord (~5.563) for zero gaps & zero Z-fighting
GameConfig.SPIRAL_PLATE_THICKNESS = 1.4
GameConfig.PATH_WIDTH = 24.0

-- Real R15 Avatar & Animations
GameConfig.PROTAGONIST_USER_ID = 7192601028
GameConfig.FALLBACK_HUMANOID_USER_ID = 156 -- Builderman (fallback humanoide R15 oficial caso offline)
GameConfig.R15_RUN_ANIM_ID = "rbxassetid://507767714"
GameConfig.R15_IDLE_ANIM_ID = "rbxassetid://507766666"

-- Protagonist Movement Speeds (Continuous High-Speed Sprint)
GameConfig.BASE_WALK_SPEED = 42
GameConfig.NEAR_MISS_WALK_SPEED = 16
GameConfig.CYCLE2_WALK_SPEED = 24

-- Summit Tension Countdown (12s window for chat sabotage at top of Cycle 1)
GameConfig.FINISH_COUNTDOWN_SECONDS = 12
GameConfig.COUNTDOWN_BREAK_MIN_DROP_BLOCKS = 25

-- Rainbow LED Plate Settings & Action SFX (RAINBOW_POP_VOLUME = 0 delegates step SFX to SoundManager)
GameConfig.UNSTEPPED_PLATE_COLOR = Color3.fromRGB(115, 120, 130)
GameConfig.UNSTEPPED_PLATE_MATERIAL = Enum.Material.SmoothPlastic
GameConfig.RAINBOW_POP_SOUND_ID = "rbxassetid://9119713951"
GameConfig.RAINBOW_POP_VOLUME = 0
GameConfig.IMPACT_SFX_ID = "rbxassetid://9119713951"
GameConfig.BOOST_SFX_ID = "rbxassetid://9119713951"

GameConfig.CYCLE2_DURATION_SECONDS = 900 -- 15 minutos (PLAN.md)
GameConfig.PROTAGONIST_MAX_HP = 100

GameConfig.NEAR_MISS_CLIMB_MIN = 0.85
GameConfig.NEAR_MISS_CLIMB_MAX = 0.96
GameConfig.NEAR_MISS_CLUTCH_DURATION = 5.0

GameConfig.ANTI_STUCK_SECONDS = 8.0
GameConfig.ANTI_STUCK_MIN_DISTANCE = 3.0
GameConfig.ANTI_STUCK_DASH_BLOCKS = 10

-- ParticleFX Studio 1024x1024 flipbook spritesheets uploaded to Roblox Asset Server
GameConfig.VFX_SPRITESHEETS = {
	["Anime-Charging-Rush"] = {
		texture = "rbxassetid://119335528488165",
		flipbookLayout = "Grid4x4",
		mode = "Loop",
		framerate = { min = 24, max = 30 },
		size = 9.5,
		lifetime = { min = 0.55, max = 0.75 },
		rate = 14,
		burstCount = 0,
		color = Color3.fromRGB(255, 200, 95),
	},
	["Anime-Dash"] = {
		texture = "rbxassetid://76570302392091",
		flipbookLayout = "Grid8x8",
		mode = "Loop",
		framerate = { min = 45, max = 60 },
		size = 7.5,
		lifetime = { min = 0.45, max = 0.65 },
		rate = 12,
		burstCount = 0,
		color = Color3.fromRGB(160, 235, 255),
	},
	["Anime-Heavy-Punch"] = {
		texture = "rbxassetid://120327222290554",
		flipbookLayout = "Grid8x8",
		mode = "OneShot",
		framerate = { min = 48, max = 56 },
		size = 18.0,
		lifetime = { min = 0.55, max = 0.70 },
		rate = 0,
		burstCount = 2,
		color = Color3.fromRGB(255, 85, 105),
	},
	["Holy-Pillar"] = {
		texture = "rbxassetid://100473154484676",
		flipbookLayout = "Grid8x8",
		mode = "OneShot",
		framerate = { min = 36, max = 44 },
		size = 24.0,
		lifetime = { min = 1.25, max = 1.50 },
		rate = 0,
		burstCount = 2,
		color = Color3.fromRGB(255, 230, 120),
	},
}

-- Official 5x5 Brainrot Gift Catalog calibrated for 7,500 blocks + 3D Models & VFX
GameConfig.GIFT_CATALOG = {
	-- BEM (Help)
	heart_me = {
		id = "heart_me",
		modelName = "Patapim",
		brainrotName = "Patapim",
		alignment = "help",
		action = "mini_heal",
		blocksDelta = 120,
		hpDelta = 15,
		timeFreezeMs = 0,
		skipCountdown = false,
		dragDuration = 1.35,
		targetSize = 6.0,
		vfxLoop = "Anime-Dash",
		ragdollDuration = 0,
		impulseSpeed = 0,
		special = "regen",
		color = Color3.fromRGB(80, 240, 155),
		scale = 1.0,
		emoji = "🌿",
	},
	finger_heart = {
		id = "finger_heart",
		modelName = "Trippi_Troppi",
		brainrotName = "Trippi Troppi",
		alignment = "help",
		action = "push_forward",
		blocksDelta = 150,
		hpDelta = 10,
		timeFreezeMs = 0,
		skipCountdown = false,
		dragDuration = 1.5,
		targetSize = 6.2,
		vfxLoop = "Anime-Dash",
		ragdollDuration = 0,
		impulseSpeed = 0,
		special = "speed_aura",
		color = Color3.fromRGB(255, 220, 65),
		scale = 1.05,
		emoji = "🐱",
	},
	ice_cream = {
		id = "ice_cream",
		modelName = "Tralalero",
		brainrotName = "Tralalero",
		alignment = "help",
		action = "push_forward",
		blocksDelta = 250,
		hpDelta = 15,
		timeFreezeMs = 0,
		skipCountdown = false,
		dragDuration = 1.9,
		targetSize = 6.5,
		vfxLoop = "Anime-Dash",
		ragdollDuration = 0,
		impulseSpeed = 0,
		special = "shark_ally",
		color = Color3.fromRGB(55, 195, 255),
		scale = 1.15,
		emoji = "🦈",
	},
	doughnut = {
		id = "doughnut",
		modelName = "Chimpanzini",
		brainrotName = "Chimpanzini",
		alignment = "help",
		action = "mini_heal",
		blocksDelta = 750,
		hpDelta = 30,
		timeFreezeMs = 0,
		skipCountdown = false,
		dragDuration = 2.8,
		targetSize = 7.2,
		vfxLoop = "Anime-Charging-Rush",
		ragdollDuration = 0,
		impulseSpeed = 0,
		special = "pirouette",
		color = Color3.fromRGB(255, 155, 225),
		scale = 1.3,
		emoji = "🐒",
	},
	universe = {
		id = "universe",
		modelName = "Bombardino",
		brainrotName = "Bombardino",
		alignment = "help",
		action = "angel_boost",
		blocksDelta = 3000,
		hpDelta = 100,
		timeFreezeMs = 2000,
		skipCountdown = true,
		dragDuration = 3.2,
		targetSize = 8.8,
		vfxLoop = "Anime-Charging-Rush",
		ragdollDuration = 0,
		impulseSpeed = 0,
		special = "arena_clear",
		color = Color3.fromRGB(255, 215, 50),
		scale = 1.65,
		emoji = "🐊",
	},
	lion = {
		id = "lion",
		modelName = "Bombardino",
		brainrotName = "Bombardino",
		alignment = "help",
		action = "angel_boost",
		blocksDelta = 3000,
		hpDelta = 100,
		timeFreezeMs = 2000,
		skipCountdown = true,
		dragDuration = 3.2,
		targetSize = 8.8,
		vfxLoop = "Anime-Charging-Rush",
		ragdollDuration = 0,
		impulseSpeed = 0,
		special = "arena_clear",
		color = Color3.fromRGB(255, 215, 50),
		scale = 1.65,
		emoji = "🐊",
	},

	-- MAL (Sabotage)
	rose = {
		id = "rose",
		modelName = "Ramar",
		brainrotName = "Ramar",
		alignment = "sabotage",
		action = "push_back",
		blocksDelta = -75,
		hpDelta = -6,
		timeFreezeMs = 0,
		skipCountdown = false,
		targetSize = 5.8,
		vfxLoop = "Anime-Dash",
		ragdollDuration = 1.25,
		impulseSpeed = 75,
		special = "mini_ramar",
		color = Color3.fromRGB(245, 70, 95),
		scale = 0.95,
		emoji = "🐪",
	},
}

-- Cleanly set gg/corgi/money_gun/galaxy entries without Lua syntax ambiguity
GameConfig.GIFT_CATALOG.gg = {
	id = "gg",
	modelName = "Boneca",
	brainrotName = "Boneca",
	alignment = "sabotage",
	action = "mini_slap",
	blocksDelta = -100,
	hpDelta = -8,
	timeFreezeMs = 0,
	skipCountdown = false,
	targetSize = 6.2,
	vfxLoop = "Anime-Dash",
	ragdollDuration = 1.45,
	impulseSpeed = 88,
	special = "agile_enemy",
	color = Color3.fromRGB(215, 55, 255),
	scale = 1.05,
	emoji = "🪆",
}

GameConfig.GIFT_CATALOG.corgi = {
	id = "corgi",
	modelName = "Lirili",
	brainrotName = "Lirili",
	alignment = "sabotage",
	action = "spawn_minibot",
	blocksDelta = -750,
	hpDelta = -22,
	timeFreezeMs = 0,
	skipCountdown = false,
	targetSize = 6.8,
	vfxLoop = "Anime-Dash",
	ragdollDuration = 2.2,
	impulseSpeed = 115,
	special = "area_disruptor",
	color = Color3.fromRGB(190, 45, 130),
	scale = 1.25,
	emoji = "🐘",
}

GameConfig.GIFT_CATALOG.money_gun = {
	id = "money_gun",
	modelName = "Bombombini",
	brainrotName = "Bombombini",
	alignment = "sabotage",
	action = "mini_bomb",
	blocksDelta = -1250,
	hpDelta = -32,
	timeFreezeMs = 0,
	skipCountdown = false,
	targetSize = 7.6,
	vfxLoop = "Anime-Charging-Rush",
	ragdollDuration = 2.6,
	impulseSpeed = 135,
	special = "air_miniboss",
	color = Color3.fromRGB(255, 65, 35),
	scale = 1.45,
	emoji = "💣",
}

GameConfig.GIFT_CATALOG.galaxy = {
	id = "galaxy",
	modelName = "Sahur",
	brainrotName = "Sahur",
	alignment = "sabotage",
	action = "spawn_boss_tuntun",
	blocksDelta = -2250,
	hpDelta = -50,
	timeFreezeMs = 2000,
	skipCountdown = false,
	targetSize = 9.2,
	vfxLoop = "Anime-Charging-Rush",
	vfxImpact = "Anime-Heavy-Punch",
	ragdollDuration = 3.2,
	impulseSpeed = 160,
	special = "boss_tank",
	color = Color3.fromRGB(165, 40, 255),
	scale = 1.75,
	emoji = "🪵",
}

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
