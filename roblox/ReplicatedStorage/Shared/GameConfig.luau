-- ==============================================================================
-- GameConfig.luau — Fonte Única de Verdade (Tuning Central do Roblox)
-- Ajuste multiplicadores de passos, física/knockback, câmera, cooldowns,
-- IDs de áudio e catálogo de presentes aqui sem alterar outros scripts.
-- ==============================================================================

local GameConfig = {}

-- ------------------------------------------------------------------------------
-- 1. Middleware & Rede (HTTP Polling / Telemetria)
-- ------------------------------------------------------------------------------
GameConfig.MIDDLEWARE_URL = "http://127.0.0.1:3001"
GameConfig.POLL_INTERVAL = 1.0
GameConfig.MAX_POLL_BACKOFF = 10.0
GameConfig.STATE_REPORT_INTERVAL = 1.0

-- ------------------------------------------------------------------------------
-- 2. Espiral Colossal (Ciclo 1: 5 x 1.500 = 7.500 blocos) & Boss Rush (Ciclo 2)
-- ------------------------------------------------------------------------------
GameConfig.CYCLE1_STAGES = 3
GameConfig.CYCLE1_TOTAL_BLOCKS = 1500
GameConfig.SPIRAL_CENTER = Vector3.new(0, 0, 0)
GameConfig.SPIRAL_BASE_Y = 5.0
GameConfig.SPIRAL_RADIUS = 320.0
GameConfig.SPIRAL_BLOCKS_PER_TURN = 375
GameConfig.BLOCK_STEP_HEIGHT = 0.42 -- <= 0.45 studs; ~157.5 studs por volta (topo Y ~ 635)
GameConfig.BLOCK_STEP_DEPTH = 5.36 -- Arco central aproximado por placa
GameConfig.SPIRAL_PLATE_LENGTH = 6.3 -- Excede arco externo para zero frestas/Z-fighting
GameConfig.SPIRAL_PLATE_THICKNESS = 1.4
GameConfig.PATH_WIDTH = 24.0

GameConfig.FINISH_COUNTDOWN_SECONDS = 12
GameConfig.COUNTDOWN_BREAK_MIN_DROP_BLOCKS = 25

GameConfig.CYCLE2_DURATION_SECONDS = 900 -- 15 minutos
GameConfig.PROTAGONIST_MAX_HP = 100

GameConfig.NEAR_MISS_CLIMB_MIN = 0.85
GameConfig.NEAR_MISS_CLIMB_MAX = 0.96
GameConfig.NEAR_MISS_CLUTCH_DURATION = 5.0

GameConfig.ANTI_STUCK_SECONDS = 8.0
GameConfig.ANTI_STUCK_MIN_DISTANCE = 3.0
GameConfig.ANTI_STUCK_DASH_BLOCKS = 10

-- ------------------------------------------------------------------------------
-- 3. Multiplicadores Globais de Live (Balanceamento Rápido)
-- ------------------------------------------------------------------------------
GameConfig.MULTIPLIERS = {
	GLOBAL_STEPS = 1.0, -- Multiplica todos os deltas de blocos no Roblox
	HELP_STEPS = 1.0, -- Multiplicador adicional para presentes do BEM (+)
	SABOTAGE_STEPS = 1.0, -- Multiplicador adicional para presentes do MAL (-)
	HP = 1.0, -- Multiplicador de dano/cura no Ciclo 2
	KNOCKBACK_IMPULSE = 1.0, -- Escala a velocidade inicial de impacto no Ragdoll
}

-- ------------------------------------------------------------------------------
-- 4. Avatar R15 & Velocidades Base
-- ------------------------------------------------------------------------------
GameConfig.PROTAGONIST_USER_ID = 7192601028
GameConfig.FALLBACK_HUMANOID_USER_ID = 156 -- Builderman (fallback humanoide oficial)
GameConfig.R15_RUN_ANIM_ID = "rbxassetid://507767714"
GameConfig.R15_IDLE_ANIM_ID = "rbxassetid://507766666"

GameConfig.BASE_WALK_SPEED = 32
GameConfig.NEAR_MISS_WALK_SPEED = 14
GameConfig.CYCLE2_WALK_SPEED = 24

-- ------------------------------------------------------------------------------
-- 5. Visual dos Degraus Rainbow LED
-- ------------------------------------------------------------------------------
GameConfig.UNSTEPPED_PLATE_COLOR = Color3.fromRGB(115, 120, 130)
GameConfig.UNSTEPPED_PLATE_MATERIAL = Enum.Material.SmoothPlastic
GameConfig.RAINBOW_POP_SOUND_ID = "rbxassetid://9119713951"
GameConfig.RAINBOW_POP_VOLUME = 0 -- 0 delega os sons de +1/-1 exclusivamente ao SoundManager
GameConfig.IMPACT_SFX_ID = "rbxassetid://9119713951"
GameConfig.BOOST_SFX_ID = "rbxassetid://9119713951"

-- ------------------------------------------------------------------------------
-- 6. Constantes de Física Real, Arrastamento (BEM) & Knockback/Ragdoll (MAL)
-- ------------------------------------------------------------------------------
GameConfig.PHYSICS = {
	-- Navegação & detecção de progresso
	SPIRAL_LOOKAHEAD_BLOCKS = 3.2,
	CYCLE1_MOVE_TICK = 0.08,
	RECEDE_HYSTERESIS_BLOCKS = 0.85,
	RECEDE_COOLDOWN_SEC = 0.20,
	PLATE_TOUCH_COOLDOWN_SEC = 0.25,
	JUMP_POWER = 55,

	-- Duração unificada de transição física (Drag / Ragdoll) e recuperação
	TRANSITION_TIME_PER_BLOCK = 0.05,
	TRANSITION_MIN_DURATION = 1.5,
	TRANSITION_MAX_DURATION = 4.0,
	RAGDOLL_RECOVER_IDLE_SEC = 0.30,
	ON_RAILS_SEC_PER_BLOCK = 0.024,
	ON_RAILS_MIN_DURATION = 2.0,
	ON_RAILS_MAX_SEGMENT_SEC = 12.0,

	-- Arrastamento físico rampa acima (LinearVelocity + AlignOrientation)
	DRAG_MAX_FORCE = 1e6,
	DRAG_GAIN = 18.0,
	DRAG_MAX_VELOCITY = 1400,
	DRAG_LIFT_OFFSET_Y = 0.25,
	DRAG_ALIGN_MAX_TORQUE = 1e6,
	DRAG_ALIGN_RESPONSIVENESS = 75,
	DRAG_RUN_ANIM_SPEED = 2.4,
	DRAG_MIN_DURATION = 1.5,
	DRAG_MAX_DURATION = 4.0,
	DRAG_STAGE_WRAP_PAUSE_SEC = 0.22,
	DRAG_BRAINROT_BEHIND_BLOCKS = 1.5,

	-- Knockback físico & rolamento Ragdoll ladeira abaixo (VectorForce + PlatformStand)
	RAGDOLL_UPWARD_POP = 18.0,
	RAGDOLL_MIN_SPEED = 38.0,
	RAGDOLL_MAX_SPEED = 950.0,
	RAGDOLL_DOWNHILL_GAIN = 9.0,
	RAGDOLL_CENTER_SPRING = 32.0,
	RAGDOLL_CENTER_DAMPING = 6.5,
	RAGDOLL_FLOOR_LIFT_GAIN = 65.0,
	RAGDOLL_CEILING_HOLD_GAIN = 35.0,
	RAGDOLL_SPIN_SPEED = 10.5,
	RAGDOLL_ROLL_Z_SPEED = 6.5,
	RAGDOLL_ARRIVAL_TOLERANCE_BLOCKS = 1.5,
	RAGDOLL_HARD_DEADLINE_GRACE_SEC = 0.75,
	RAGDOLL_WRAP_TARGET_EXTEND_SEC = 0.9,
	RAGDOLL_WRAP_DEADLINE_EXTEND_SEC = 1.4,
	RAGDOLL_EXIT_VEL_DAMPING = 0.12,
	RAGDOLL_UPPER_ANGLE = 55,
	RAGDOLL_TWIST_ANGLE = 35,
	SABOTAGE_LUNGE_DURATION_SEC = 0.20,
	SABOTAGE_SPAWN_AHEAD_BLOCKS = 5.2,

	-- Buffs, aliados & Time Freeze
	SPEED_AURA_BONUS = 14,
	SPEED_AURA_DURATION_SEC = 5.0,
	SHARK_ALLY_DURATION_SEC = 8.0,
	SHIELD_DURATION_SEC = 6.0,
	TIME_FREEZE_DEFAULT_MS = 2000,
}

-- ------------------------------------------------------------------------------
-- 7. Câmera 3ª Pessoa Clássica (Mario Galaxy / Sonic — Atrás e Acima) & FOV
-- ------------------------------------------------------------------------------
GameConfig.CAMERA = {
	SPIRAL_ZONE_MAX_RADIUS = 480,
	BEHIND_OFFSET = 22.0,
	SIDE_OFFSET = 2.5,
	HEIGHT_OFFSET = 10.5,
	LOOK_AHEAD_OFFSET = 26.0,
	LOOK_UP_OFFSET = 3.0,
	VELOCITY_LEAD_SEC = 0.025,

	BASE_FOV = 70,
	MIN_FOV = 66,
	MAX_FOV = 98,
	FOV_SPEED_THRESHOLD = 28,
	FOV_SPEED_MULTIPLIER = 0.14,
	FOV_LERP_RATE = 7.5,
	TIME_FREEZE_FOV = 56,
	COUNTDOWN_FOV = 64,
	TIME_FREEZE_ZOOM_BONUS = 8,
	COUNTDOWN_ZOOM_BONUS = 5,

	FOLLOW_RATE_BASE = 12.0,
	FOLLOW_RATE_SPEED_SCALE = 0.14,
	FOLLOW_RATE_MAX = 48.0,
	SHAKE_DECAY_RATE = 2.5,
}

-- ------------------------------------------------------------------------------
-- 8. Engine de Áudio — Cooldowns, Regras Condicionais & Asset IDs
-- Preencha `assetId = "rbxassetid://SEU_ID"` abaixo OU diretamente na pasta
-- `ReplicatedStorage.BrainrotAudio` dentro do Roblox Studio.
-- ------------------------------------------------------------------------------
GameConfig.AUDIO = {
	DEFAULT_FALLBACK_SFX_ID = "rbxassetid://9119713951",

	DEFAULT_VOLUMES = {
		MEMES = 1.0,
		AMBIENT = 0.5,
		SFX = 0.8,
	},

	COOLDOWNS = {
		STEP_UP_SEC = 0.045,
		STEP_DOWN_SEC = 0.055,
		SPAMMER_OVERLAY_DELAY_SEC = 0.16,
		RAGDOLL_FALL_MAX_SEC = 4.5,
		BGM_FADE_OUT_SEC = 0.6,
		BGM_FADE_IN_SEC = 0.9,
	},

	THRESHOLDS = {
		DESESPERO_REMAINING_BLOCKS = 300,
		COMBO_CAOS_CONSECUTIVE_SABOTAGES = 2,
		SPAMMER_MIN_CONSECUTIVE_GIFTS = 3,
	},

	ROLLOFF = {
		SPATIAL_MIN = 30,
		SPATIAL_MAX = 240,
		DRAG_MIN = 20,
		DRAG_MAX = 180,
		RAGDOLL_MIN = 12,
		RAGDOLL_MAX = 120,
	},

	SOUNDS = {
		-- Ambients (assets/ambient/)
		["Kawaii-Mix"] = {
			category = "Ambient",
			file = "assets/ambient/Kawaii-Mix-1-Hour-NoCopyright.mp3",
			assetId = "",
			volume = 0.16,
			looped = true,
		},
		["Phonk-Mix"] = {
			category = "Ambient",
			file = "assets/ambient/Phonk-Mix-1-Hour-NoCopyright.mp3",
			assetId = "",
			volume = 0.20,
			looped = true,
		},

		-- HUD & Física (assets/sfx/ e assets/memes/)
		["Arcade-UX-Up"] = {
			category = "SFX",
			file = "assets/sfx/Arcade-UX-Up.mp3",
			assetId = "",
			volume = 0.55,
			pitch = 1.24,
			fallbackId = "rbxassetid://9119713951",
		},
		["Arcade-UX-Down"] = {
			category = "SFX",
			file = "assets/sfx/Arcade-UX-Down.mp3",
			assetId = "",
			volume = 0.58,
			pitch = 0.72,
			fallbackId = "rbxassetid://9119713951",
		},
		["Fatality"] = {
			category = "SFX",
			file = "assets/sfx/Fatality.mp3",
			assetId = "",
			volume = 0.90,
			pitch = 1.0,
			fallbackId = "rbxassetid://9119713951",
		},
		["PowerUp"] = {
			category = "SFX",
			file = "assets/sfx/PowerUp.mp3",
			assetId = "",
			volume = 0.85,
			pitch = 1.0,
			fallbackId = "rbxassetid://9119713951",
		},
		["Cartoon-Running-Loop"] = {
			category = "SFX",
			file = "assets/sfx/Cartoon-Running-Loop.mp3",
			assetId = "",
			volume = 0.48,
			pitch = 1.65,
			looped = true,
			fallbackId = "rbxassetid://9119713951",
		},
		["SuperSayan-Aura-Loop"] = {
			category = "SFX",
			file = "assets/memes/SuperSayan-Aura-Loop.mp3",
			assetId = "",
			volume = 0.52,
			pitch = 1.38,
			looped = true,
			fallbackId = "rbxassetid://9119713951",
		},
		["AIIIIIII-Estourado"] = {
			category = "Memes",
			file = "assets/memes/AIIIIIII-Estourado.mp3",
			assetId = "",
			volume = 0.85,
			pitch = 0.62,
			looped = false,
			fallbackId = "rbxassetid://9119713951",
		},
		["Punch"] = {
			category = "SFX",
			file = "assets/sfx/Punch.mp3",
			assetId = "",
			volume = 0.90,
			pitch = 0.52,
			fallbackId = "rbxassetid://9119713951",
		},

		-- Memes dos Presentes (assets/memes/)
		["Tuoin"] = { category = "Memes", file = "assets/memes/Tuoin.mp3", assetId = "", volume = 0.82, pitch = 1.18, fallbackId = "rbxassetid://9119713951" },
		["RUIIII"] = { category = "Memes", file = "assets/memes/RUIIII.mp3", assetId = "", volume = 0.82, pitch = 1.24, fallbackId = "rbxassetid://9119713951" },
		["CAVALO"] = { category = "Memes", file = "assets/memes/CAVALO.mp3", assetId = "", volume = 0.85, pitch = 0.92, fallbackId = "rbxassetid://9119713951" },
		["SIUUU"] = { category = "Memes", file = "assets/memes/SIUUU.mp3", assetId = "", volume = 0.85, pitch = 1.10, fallbackId = "rbxassetid://9119713951" },
		["Muchas-Gracias-Aficion"] = { category = "Memes", file = "assets/memes/Muchas-Gracias-Aficion.mp3", assetId = "", volume = 0.82, pitch = 1.04, fallbackId = "rbxassetid://9119713951" },
		["QUE-LINDO-CARA"] = { category = "Memes", file = "assets/memes/QUE-LINDO-CARA.mp3", assetId = "", volume = 0.85, pitch = 1.15, fallbackId = "rbxassetid://9119713951" },
		["67-Estourado"] = { category = "Memes", file = "assets/memes/67-Estourado.mp3", assetId = "", volume = 0.85, pitch = 1.28, fallbackId = "rbxassetid://9119713951" },
		["20-20-20-7"] = { category = "Memes", file = "assets/memes/20-20-20-7.mp3", assetId = "", volume = 0.85, pitch = 1.22, fallbackId = "rbxassetid://9119713951" },
		["De-Copao-Na-Mao-Estourado"] = { category = "Memes", file = "assets/memes/De-Copao-Na-Mao-Estourado.mp3", assetId = "", volume = 0.85, pitch = 1.08, fallbackId = "rbxassetid://9119713951" },
		["AURA"] = { category = "Memes", file = "assets/memes/AURA.mp3", assetId = "", volume = 0.85, pitch = 0.96, fallbackId = "rbxassetid://9119713951" },
		["Dry-Fart"] = { category = "Memes", file = "assets/memes/Dry-Fart.mp3", assetId = "", volume = 0.85, pitch = 0.80, fallbackId = "rbxassetid://9119713951" },
		["Bruh"] = { category = "Memes", file = "assets/memes/Bruh.mp3", assetId = "", volume = 0.85, pitch = 0.78, fallbackId = "rbxassetid://9119713951" },
		["Arroganti-Neymar"] = { category = "Memes", file = "assets/memes/Arroganti-Neymar.mp3", assetId = "", volume = 0.85, pitch = 0.90, fallbackId = "rbxassetid://9119713951" },
		["Faah"] = { category = "Memes", file = "assets/memes/Faah.mp3", assetId = "", volume = 0.85, pitch = 0.84, fallbackId = "rbxassetid://9119713951" },
		["Vine-Boom"] = { category = "Memes", file = "assets/memes/Vine-Boom.mp3", assetId = "", volume = 0.88, pitch = 0.65, fallbackId = "rbxassetid://9119713951" },
		["AH-Echo"] = { category = "Memes", file = "assets/memes/AH-Echo.mp3", assetId = "", volume = 0.85, pitch = 0.82, fallbackId = "rbxassetid://9119713951" },
		["Auuuugh"] = { category = "Memes", file = "assets/memes/Auuuugh.mp3", assetId = "", volume = 0.85, pitch = 0.76, fallbackId = "rbxassetid://9119713951" },
		["Ai-ai-ai-Waves"] = { category = "Memes", file = "assets/memes/Ai-ai-ai-Waves.mp3", assetId = "", volume = 0.85, pitch = 0.86, fallbackId = "rbxassetid://9119713951" },
		["Burning-Memory"] = { category = "Memes", file = "assets/memes/Burning-Memory.mp3", assetId = "", volume = 0.82, pitch = 0.74, fallbackId = "rbxassetid://9119713951" },

		-- Overrides Condicionais (assets/memes/)
		["Ele-Nao-Vai-Nao"] = { category = "Memes", file = "assets/memes/Ele-Nao-Vai-Nao.mp3", assetId = "", volume = 0.90, pitch = 0.88, fallbackId = "rbxassetid://9119713951" },
		["Acaba-Pelo-Amor-De-Deus"] = { category = "Memes", file = "assets/memes/Acaba-Pelo-Amor-De-Deus.mp3", assetId = "", volume = 0.90, pitch = 0.85, fallbackId = "rbxassetid://9119713951" },
		["Sad-Chaves"] = { category = "Memes", file = "assets/memes/Sad-Chaves.mp3", assetId = "", volume = 0.88, pitch = 0.78, fallbackId = "rbxassetid://9119713951" },
		["Nao-Sobrou-Nada"] = { category = "Memes", file = "assets/memes/Nao-Sobrou-Nada.mp3", assetId = "", volume = 0.90, pitch = 0.75, fallbackId = "rbxassetid://9119713951" },
		["Foi-Quando-Gyro"] = { category = "Memes", file = "assets/memes/Foi-Quando-Gyro.mp3", assetId = "", volume = 0.88, pitch = 0.82, fallbackId = "rbxassetid://9119713951" },
		["Ele-Fez-Denovo-Incansavel"] = { category = "Memes", file = "assets/memes/Ele-Fez-Denovo-Incansavel.mp3", assetId = "", volume = 0.92, pitch = 1.05, fallbackId = "rbxassetid://9119713951" },
	},

	GIFT_SOUND_ARRAYS = {
		Patapim = { "Tuoin" },
		Trippi_Troppi = { "RUIIII", "CAVALO" },
		Tralalero = { "SIUUU", "Muchas-Gracias-Aficion", "QUE-LINDO-CARA" },
		Chimpanzini = { "67-Estourado", "20-20-20-7" },
		Bombardino = { "De-Copao-Na-Mao-Estourado", "AURA" },
		Ramar = { "Dry-Fart", "Bruh", "Arroganti-Neymar" },
		Boneca = { "Faah", "Vine-Boom", "Arroganti-Neymar" },
		Lirili = { "AH-Echo", "Auuuugh", "Arroganti-Neymar" },
		Bombombini = { "Ai-ai-ai-Waves", "Burning-Memory" },
		Sahur = { "AIIIIIII-Estourado" },
	},

	OVERRIDE_ARRAYS = {
		DESESPERO_300 = { "Ele-Nao-Vai-Nao", "Acaba-Pelo-Amor-De-Deus" },
		DESESPERO_MODELS = { Ramar = true, Boneca = true, Lirili = true },
		COMBO_DO_CAOS = { "Sad-Chaves", "Nao-Sobrou-Nada", "Foi-Quando-Gyro" },
		SPAMMER = { "Ele-Fez-Denovo-Incansavel" },
	},
}

-- ------------------------------------------------------------------------------
-- 9. VFX Flipbook Spritesheets (ParticleFX Studio 1024x1024)
-- ------------------------------------------------------------------------------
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

-- ------------------------------------------------------------------------------
-- 10. Catálogo Oficial 5x5 Brainrot (Calibrado para 7.500 blocos)
-- ------------------------------------------------------------------------------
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

-- Entradas adicionais do catálogo atribuídas explicitamente sem ambiguidade de sintaxe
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

-- ------------------------------------------------------------------------------
-- 11. Temas de Céu (5 Fases do Ciclo 1)
-- ------------------------------------------------------------------------------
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
		name = "Noite Neon",
		clockTime = 22.8,
		brightness = 2.1,
		ambient = Color3.fromRGB(115, 130, 185),
		outdoorAmbient = Color3.fromRGB(135, 155, 215),
		colorShiftTop = Color3.fromRGB(110, 145, 235),
		atmosphereColor = Color3.fromRGB(90, 120, 200),
		haze = 1.6,
		bloomIntensity = 0.55,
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
