extends Node
## Central configuration for DEAD COVER v2.0 (Scalable 3D PUBG/COD Survival BR).

# 3D world bounds (160m x 160m realistic Indian town & highway!)
const MAP_HALF: float = 80.0
const MAP_SIZE: Vector2 = Vector2(160.0, 160.0) # helper for minimap compatibility

# Exact 10-minute match cycle:
# 4:00 Day 1 -> 0:30 Dusk (Shaam) -> 1:00 Night Bombing -> 0:30 Dawn (Bhor) -> 4:00 Day 2
const PHASE_DAY_1_END: float = 240.0
const PHASE_DUSK_END: float = 270.0
const PHASE_NIGHT_END: float = 330.0
const PHASE_DAWN_END: float = 360.0
const MATCH_DURATION: float = 600.0

enum TimePhase { DAY, DUSK, NIGHT, DAWN }
enum GraphicsQuality { LOW, MEDIUM, HIGH }

# Gameplay rules
const MAX_HP: float = 100.0
const MAX_HUNGER: float = 100.0
const HUNGER_DRAIN_PER_SEC: float = 0.55
const STARVE_HP_DRAIN: float = 2.8
const INFECTION_HP_DRAIN: float = 4.0
const KNOCK_BLEEDOUT_TIME: float = 10.0
const REVIVE_DURATION: float = 5.5
const REVIVE_HP_AFTER: float = 15.0  # Low HP after revive -> must heal/eat!
const REVIVE_RANGE: float = 3.8      # meters in 3D

# Anti-teaming penalty rules (meters in 3D)
const TEAMING_DIST: float = 12.5
const TEAMING_GRACE_SEC: float = 6.0
const TEAMING_FIGHT_RESET_SEC: float = 5.0
const TEAMING_HP_DRAIN: float = 5.5

# Zombie rules
const ZOMBIE_SPAWN_MIN: float = 9.0
const ZOMBIE_SPAWN_MAX: float = 15.0
const MAX_ZOMBIES: int = 12
const ZOMBIE_KILLS_PER_SCORE: int = 2
const ZOMBIE_HP: float = 75.0
const ZOMBIE_SCRATCH_DMG: float = 12.0

const TEAM_COLORS: Array[Color] = [
	Color(0.20, 0.72, 0.98),  # Team 1: BLUE (Player team)
	Color(0.95, 0.28, 0.26),  # Team 2: RED
	Color(0.98, 0.76, 0.16),  # Team 3: GOLD
	Color(0.68, 0.36, 0.98),  # Team 4: VIOLET
	Color(0.98, 0.46, 0.70),  # Team 5: CORAL
	Color(0.22, 0.88, 0.58),  # Team 6: MINT
]

const TEAM_NAMES: Array[String] = ["BLUE", "RED", "GOLD", "VIOLET", "CORAL", "MINT"]

const WEAPONS: Dictionary = {
	"pistol": {
		"name": "P9 Pistol",
		"dmg": 19.0,
		"fire_rate": 0.32,
		"mag": 12,
		"reload": 1.2,
		"spread": 0.018,
		"pellets": 1,
		"range": 55.0,
		"sfx": "sfx_pistol",
		"color": Color(1.0, 0.92, 0.45),
	},
	"smg": {
		"name": "UZ-9 SMG",
		"dmg": 15.0,
		"fire_rate": 0.11,
		"mag": 30,
		"reload": 1.5,
		"spread": 0.036,
		"pellets": 1,
		"range": 48.0,
		"sfx": "sfx_smg",
		"color": Color(0.55, 0.94, 1.0),
	},
	"shotgun": {
		"name": "Bison SG",
		"dmg": 13.0,
		"fire_rate": 0.70,
		"mag": 6,
		"reload": 1.85,
		"spread": 0.095,
		"pellets": 6,
		"range": 26.0,
		"sfx": "sfx_shotgun",
		"color": Color(1.0, 0.65, 0.30),
	},
	"rifle": {
		"name": "AK-47R",
		"dmg": 28.0,
		"fire_rate": 0.15,
		"mag": 26,
		"reload": 1.8,
		"spread": 0.018,
		"pellets": 1,
		"range": 85.0,
		"sfx": "sfx_rifle",
		"color": Color(1.0, 0.85, 0.35),
	},
}

# Lobby-configurable settings
var total_teams: int = 4
var max_team_size: int = 3
var add_bot_teammates: bool = true
var bot_difficulty: int = 1        # 0 = Normal, 1 = Strong Bot, 2 = Elite Beast
var anti_team_enabled: bool = true
var graphics_quality: int = GraphicsQuality.MEDIUM
var fpp_mode: bool = false         # false = PUBG TPP, true = COD FPP
var look_sensitivity: float = 0.0048
var play_mode: String = "solo"
var player_name: String = "SURVIVOR"

const DIFFICULTY_NAMES: Array[String] = ["NORMAL", "STRONG BOT", "ELITE BEAST"]
const QUALITY_NAMES: Array[String] = ["LOW (1 GB RAM)", "MEDIUM (BALANCED)", "HIGH (PUBG HD)"]


func _ready() -> void:
	_auto_detect_graphics()


func _auto_detect_graphics() -> void:
	var mem: Dictionary = OS.get_memory_info()
	var phys_bytes: int = int(mem.get("physical", 0))
	if phys_bytes > 0:
		var gb := float(phys_bytes) / (1024.0 * 1024.0 * 1024.0)
		if gb <= 2.3:
			graphics_quality = GraphicsQuality.LOW
		elif gb <= 4.6:
			graphics_quality = GraphicsQuality.MEDIUM
		else:
			graphics_quality = GraphicsQuality.HIGH
	else:
		# Conservative safe default on unknown devices
		graphics_quality = GraphicsQuality.MEDIUM


func get_quality_preset() -> Dictionary:
	match graphics_quality:
		GraphicsQuality.LOW:
			return {
				"scale_3d": 0.65,
				"shadows": false,
				"shadow_size": 512,
				"far": 92.0,
				"fog_density": 0.015,
				"max_fps": 30,
				"dynamic_lights": false,
				"extra_particles": false,
				"bomb_interval": 0.78,
			}
		GraphicsQuality.MEDIUM:
			return {
				"scale_3d": 0.85,
				"shadows": true,
				"shadow_size": 1024,
				"far": 135.0,
				"fog_density": 0.0095,
				"max_fps": 60,
				"dynamic_lights": false,
				"extra_particles": true,
				"bomb_interval": 0.58,
			}
		_:
			return {
				"scale_3d": 1.0,
				"shadows": true,
				"shadow_size": 2048,
				"far": 200.0,
				"fog_density": 0.0062,
				"max_fps": 60,
				"dynamic_lights": true,
				"extra_particles": true,
				"bomb_interval": 0.45,
			}


func apply_quality_settings(vp: Viewport, sun: DirectionalLight3D, env: Environment) -> void:
	var q := get_quality_preset()
	Engine.max_fps = int(q["max_fps"])
	if vp:
		vp.scaling_3d_scale = float(q["scale_3d"])
	if sun:
		sun.shadow_enabled = bool(q["shadows"])
		if bool(q["shadows"]):
			sun.directional_shadow_max_distance = 68.0 if graphics_quality == GraphicsQuality.MEDIUM else 110.0
	if env:
		env.fog_density = float(q["fog_density"])
		env.tonemap_mode = Environment.TONE_MAPPER_ACES if graphics_quality >= GraphicsQuality.HIGH else Environment.TONE_MAPPER_LINEAR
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
	# Balanced so enemy bots feel dangerous & stronger, while player has fair fight!
	if not is_enemy:
		return {"hp_mult": 1.0, "dmg_mult": 0.90, "aim_err": 0.075, "speed": 5.5}
	match bot_difficulty:
		0:
			return {"hp_mult": 1.0, "dmg_mult": 0.65, "aim_err": 0.11, "speed": 5.1}
		1:
			return {"hp_mult": 1.15, "dmg_mult": 0.85, "aim_err": 0.068, "speed": 5.7}
		_:
			return {"hp_mult": 1.35, "dmg_mult": 1.05, "aim_err": 0.040, "speed": 6.2}


static func format_time(sec: float) -> String:
	var s := maxi(0, int(ceilf(sec)))
	return "%02d:%02d" % [s / 60, s % 60]
