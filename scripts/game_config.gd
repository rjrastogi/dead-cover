extends Node
## Central configuration for DEAD COVER v3.0 — PUBG Edition (Rich 3D + Fair Tactical Bots).

# Bigger PUBG-style 220m x 220m map!
const MAP_HALF: float = 110.0
const MAP_SIZE: Vector2 = Vector2(220.0, 220.0)

# Exact 10-minute match cycle:
# 4:00 Day 1 -> 0:30 Dusk (Shaam) -> 1:00 Night Bombing -> 0:30 Dawn (Bhor) -> 4:00 Day 2
const PHASE_DAY_1_END: float = 240.0
const PHASE_DUSK_END: float = 270.0
const PHASE_NIGHT_END: float = 330.0
const PHASE_DAWN_END: float = 360.0
const MATCH_DURATION: float = 600.0

enum TimePhase { DAY, DUSK, NIGHT, DAWN }
enum GraphicsQuality { LOW, MEDIUM, HIGH }

# Survival & fairness constants
const MAX_HP: float = 100.0
const MAX_HUNGER: float = 100.0
const HUNGER_DRAIN_PER_SEC: float = 0.50
const STARVE_HP_DRAIN: float = 2.5
const INFECTION_HP_DRAIN: float = 3.8
const KNOCK_BLEEDOUT_TIME: float = 10.0
const REVIVE_DURATION: float = 5.5
const REVIVE_HP_AFTER: float = 15.0
const REVIVE_RANGE: float = 4.0

# Match opening fairness (no instant spawn deaths!)
const SPAWN_SHIELD_SEC: float = 8.0
const BOT_GRACE_PERIOD_SEC: float = 22.0 # Bots loot & patrol first before rushing!

# Anti-teaming penalty rules
const TEAMING_DIST: float = 13.5
const TEAMING_GRACE_SEC: float = 6.5
const TEAMING_FIGHT_RESET_SEC: float = 5.5
const TEAMING_HP_DRAIN: float = 5.0

# Zombie rules
const ZOMBIE_SPAWN_MIN: float = 11.0
const ZOMBIE_SPAWN_MAX: float = 18.0
const MAX_ZOMBIES: int = 12
const ZOMBIE_KILLS_PER_SCORE: int = 2
const ZOMBIE_HP: float = 75.0
const ZOMBIE_SCRATCH_DMG: float = 10.0

const TEAM_COLORS: Array[Color] = [
	Color(0.18, 0.66, 0.94),  # Team 1: BLUE (Player team)
	Color(0.88, 0.24, 0.22),  # Team 2: RED
	Color(0.92, 0.70, 0.16),  # Team 3: GOLD
	Color(0.62, 0.34, 0.90),  # Team 4: VIOLET
	Color(0.92, 0.42, 0.64),  # Team 5: CORAL
	Color(0.20, 0.80, 0.54),  # Team 6: MINT
]

const TEAM_NAMES: Array[String] = ["BLUE", "RED", "GOLD", "VIOLET", "CORAL", "MINT"]

const WEAPONS: Dictionary = {
	"pistol": {
		"name": "P92 Pistol",
		"dmg": 18.0,
		"fire_rate": 0.32,
		"mag": 15,
		"reload": 1.25,
		"spread": 0.016,
		"ads_spread": 0.005,
		"pellets": 1,
		"range": 62.0,
		"sfx": "sfx_pistol",
		"color": Color(1.0, 0.92, 0.45),
	},
	"smg": {
		"name": "UMP-9 SMG",
		"dmg": 16.0,
		"fire_rate": 0.115,
		"mag": 32,
		"reload": 1.55,
		"spread": 0.032,
		"ads_spread": 0.011,
		"pellets": 1,
		"range": 56.0,
		"sfx": "sfx_smg",
		"color": Color(0.55, 0.94, 1.0),
	},
	"shotgun": {
		"name": "S12K SG",
		"dmg": 14.0,
		"fire_rate": 0.68,
		"mag": 6,
		"reload": 1.85,
		"spread": 0.085,
		"ads_spread": 0.055,
		"pellets": 6,
		"range": 30.0,
		"sfx": "sfx_shotgun",
		"color": Color(1.0, 0.65, 0.30),
	},
	"rifle": {
		"name": "AKM Rifle",
		"dmg": 28.0,
		"fire_rate": 0.15,
		"mag": 30,
		"reload": 1.85,
		"spread": 0.022,
		"ads_spread": 0.006,
		"pellets": 1,
		"range": 98.0,
		"sfx": "sfx_rifle",
		"color": Color(1.0, 0.85, 0.35),
	},
}

# Lobby-configurable settings
var total_teams: int = 4
var max_team_size: int = 3
var add_bot_teammates: bool = true
var bot_difficulty: int = 1
var anti_team_enabled: bool = true
var graphics_quality: int = GraphicsQuality.HIGH # Default HIGH for PUBG look (switchable to MED/LOW!)
var fpp_mode: bool = false
var look_sensitivity: float = 0.0046
var play_mode: String = "solo"
var player_name: String = "SURVIVOR"

const DIFFICULTY_NAMES: Array[String] = ["EASY BOT", "CASUAL PLAYER", "SKILLED PLAYER"]
const QUALITY_NAMES: Array[String] = ["LOW", "MEDIUM", "HIGH (PUBG HD)"]


func get_quality_preset() -> Dictionary:
	match graphics_quality:
		GraphicsQuality.LOW:
			return {
				"scale_3d": 0.72,
				"shadows": false,
				"shadow_size": 512,
				"far": 135.0,
				"fog_density": 0.011,
				"max_fps": 30,
				"dynamic_lights": false,
				"glow": false,
				"bomb_interval": 0.78,
			}
		GraphicsQuality.MEDIUM:
			return {
				"scale_3d": 0.88,
				"shadows": true,
				"shadow_size": 1024,
				"far": 185.0,
				"fog_density": 0.0068,
				"max_fps": 60,
				"dynamic_lights": false,
				"glow": false,
				"bomb_interval": 0.58,
			}
		_:
			return {
				"scale_3d": 1.0,
				"shadows": true,
				"shadow_size": 2048,
				"far": 270.0,
				"fog_density": 0.0044,
				"max_fps": 60,
				"dynamic_lights": true,
				"glow": true,
				"bomb_interval": 0.48,
			}


func apply_quality_settings(vp: Viewport, sun: DirectionalLight3D, env: Environment) -> void:
	var q := get_quality_preset()
	Engine.max_fps = int(q["max_fps"])
	if vp:
		vp.scaling_3d_scale = float(q["scale_3d"])
	if sun:
		sun.shadow_enabled = bool(q["shadows"])
		if bool(q["shadows"]):
			sun.directional_shadow_max_distance = 75.0 if graphics_quality == GraphicsQuality.MEDIUM else 130.0
	if env:
		env.fog_density = float(q["fog_density"])
		env.tonemap_mode = Environment.TONE_MAPPER_ACES if graphics_quality >= GraphicsQuality.MEDIUM else Environment.TONE_MAPPER_LINEAR
		env.glow_enabled = bool(q["glow"])
		env.glow_intensity = 0.45
		env.glow_bloom = 0.14
	ProjectSettings.set_setting("rendering/lights_and_shadows/directional_shadow/size", int(q["shadow_size"]))


func get_phase_info(elapsed: float) -> Dictionary:
	var t := clampf(elapsed, 0.0, MATCH_DURATION)
	if t < PHASE_DAY_1_END:
		return {"phase": TimePhase.DAY, "label": "DAY 1", "next_label": "DUSK", "time_to_next": PHASE_DAY_1_END - t, "match_left": MATCH_DURATION - t}
	elif t < PHASE_DUSK_END:
		return {"phase": TimePhase.DUSK, "label": "SHAAM (WARNING!)", "next_label": "BOMBING", "time_to_next": PHASE_DUSK_END - t, "match_left": MATCH_DURATION - t}
	elif t < PHASE_NIGHT_END:
		return {"phase": TimePhase.NIGHT, "label": "NIGHT BOMBING!", "next_label": "DAWN", "time_to_next": PHASE_NIGHT_END - t, "match_left": MATCH_DURATION - t}
	elif t < PHASE_DAWN_END:
		return {"phase": TimePhase.DAWN, "label": "BHOR (DAWN)", "next_label": "DAY 2", "time_to_next": PHASE_DAWN_END - t, "match_left": MATCH_DURATION - t}
	else:
		return {"phase": TimePhase.DAY, "label": "DAY 2", "next_label": "END", "time_to_next": MATCH_DURATION - t, "match_left": MATCH_DURATION - t}


func get_bot_stats(is_enemy: bool) -> Dictionary:
	# Truly human-like PUBG/BGMI casual bots:
	# - Notice delay before shooting, gradual turning, miss shots like normal players!
	# - Retreat & heal when hurt, strafe/crouch/peek, fight each other naturally!
	if not is_enemy:
		return {
			"hp_mult": 1.0,
			"dmg_mult": 0.34,
			"aim_err": 0.24,
			"vert_err": 0.14,
			"speed": 5.0,
			"burst_min": 1,
			"burst_max": 3,
			"pause_min": 1.8,
			"pause_max": 3.2,
			"fire_mult": 2.4,
			"sight": 30.0,
			"reaction_min": 0.75,
			"reaction_max": 1.35,
			"turn_speed": 3.4,
		}
	match bot_difficulty:
		0: # NORMAL (Beginner / Very Casual)
			return {
				"hp_mult": 0.85,
				"dmg_mult": 0.18,
				"aim_err": 0.36,
				"vert_err": 0.20,
				"speed": 4.4,
				"burst_min": 1,
				"burst_max": 2,
				"pause_min": 2.6,
				"pause_max": 4.4,
				"fire_mult": 3.2,
				"sight": 26.0,
				"reaction_min": 1.20,
				"reaction_max": 2.00,
				"turn_speed": 2.4,
			}
		1: # CASUAL PLAYER (Default — fun, realistic BGMI feel!)
			return {
				"hp_mult": 0.95,
				"dmg_mult": 0.28,
				"aim_err": 0.27,
				"vert_err": 0.15,
				"speed": 4.9,
				"burst_min": 1,
				"burst_max": 3,
				"pause_min": 2.0,
				"pause_max": 3.6,
				"fire_mult": 2.55,
				"sight": 31.0,
				"reaction_min": 0.85,
				"reaction_max": 1.55,
				"turn_speed": 3.1,
			}
		_: # SKILLED PLAYER (Challenging, still fair & human!)
			return {
				"hp_mult": 1.12,
				"dmg_mult": 0.44,
				"aim_err": 0.18,
				"vert_err": 0.10,
				"speed": 5.5,
				"burst_min": 2,
				"burst_max": 4,
				"pause_min": 1.4,
				"pause_max": 2.5,
				"fire_mult": 2.0,
				"sight": 36.0,
				"reaction_min": 0.55,
				"reaction_max": 1.05,
				"turn_speed": 4.2,
			}


static func format_time(sec: float) -> String:
	var s := maxi(0, int(ceilf(sec)))
	return "%02d:%02d" % [s / 60, s % 60]
