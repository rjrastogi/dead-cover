extends Node
## Central configuration, constants, weapons, and lobby match settings for Dead Cover.

# Map & performance constants (tuned for 1 GB RAM Android phones)
const MAP_SIZE: Vector2 = Vector2(3200.0, 3200.0)
const TILE_SIZE: float = 100.0

# Exact 10-minute match cycle:
# 4:00 Day 1 -> 0:30 Dusk -> 1:00 Night Bombing -> 0:30 Dawn -> 4:00 Day 2
const PHASE_DAY_1_END: float = 240.0
const PHASE_DUSK_END: float = 270.0
const PHASE_NIGHT_END: float = 330.0
const PHASE_DAWN_END: float = 360.0
const MATCH_DURATION: float = 600.0

enum TimePhase { DAY, DUSK, NIGHT, DAWN }

# Gameplay rules
const MAX_HP: float = 100.0
const MAX_HUNGER: float = 100.0
const HUNGER_DRAIN_PER_SEC: float = 0.65
const STARVE_HP_DRAIN: float = 3.2
const INFECTION_HP_DRAIN: float = 4.2
const KNOCK_BLEEDOUT_TIME: float = 10.0
const REVIVE_DURATION: float = 5.5
const REVIVE_HP_AFTER: float = 15.0  # Very low health after revive -> must heal/eat!
const REVIVE_RANGE: float = 72.0

# Anti-teaming penalty rules
const TEAMING_DIST: float = 210.0
const TEAMING_GRACE_SEC: float = 6.0
const TEAMING_FIGHT_RESET_SEC: float = 5.0
const TEAMING_HP_DRAIN: float = 5.5

# Zombie rules
const ZOMBIE_SPAWN_MIN: float = 8.0
const ZOMBIE_SPAWN_MAX: float = 15.0
const MAX_ZOMBIES: int = 12
const ZOMBIE_KILLS_PER_SCORE: int = 2
const ZOMBIE_HP: float = 70.0
const ZOMBIE_SCRATCH_DMG: float = 12.0

# Team palettes (6 distinct readable teams)
const TEAM_COLORS: Array[Color] = [
	Color(0.22, 0.72, 0.98),  # Team 1: Sky Blue (Default Player Team)
	Color(0.98, 0.34, 0.30),  # Team 2: Crimson Red
	Color(0.99, 0.76, 0.18),  # Team 3: Amber Gold
	Color(0.68, 0.38, 0.98),  # Team 4: Violet
	Color(0.99, 0.48, 0.72),  # Team 5: Coral Pink
	Color(0.24, 0.90, 0.62),  # Team 6: Mint Emerald
]

const TEAM_NAMES: Array[String] = [
	"BLUE", "RED", "GOLD", "VIOLET", "CORAL", "MINT"
]

# Weapon definitions (lightweight balanced arsenal)
const WEAPONS: Dictionary = {
	"pistol": {
		"name": "P9 Pistol",
		"dmg": 18.0,
		"fire_rate": 0.34,
		"mag": 12,
		"reload": 1.25,
		"speed": 980.0,
		"spread": 0.045,
		"pellets": 1,
		"range": 620.0,
		"sfx": "sfx_pistol",
		"color": Color(0.98, 0.92, 0.45),
		"auto": false,
	},
	"smg": {
		"name": "UZ-9 SMG",
		"dmg": 13.0,
		"fire_rate": 0.11,
		"mag": 28,
		"reload": 1.55,
		"speed": 940.0,
		"spread": 0.10,
		"pellets": 1,
		"range": 520.0,
		"sfx": "sfx_smg",
		"color": Color(0.45, 0.92, 1.0),
		"auto": true,
	},
	"shotgun": {
		"name": "Bison SG",
		"dmg": 12.0,
		"fire_rate": 0.72,
		"mag": 6,
		"reload": 1.9,
		"speed": 840.0,
		"spread": 0.24,
		"pellets": 5,
		"range": 330.0,
		"sfx": "sfx_shotgun",
		"color": Color(1.0, 0.62, 0.28),
		"auto": false,
	},
	"rifle": {
		"name": "AK-47R",
		"dmg": 26.0,
		"fire_rate": 0.16,
		"mag": 24,
		"reload": 1.85,
		"speed": 1160.0,
		"spread": 0.055,
		"pellets": 1,
		"range": 780.0,
		"sfx": "sfx_rifle",
		"color": Color(1.0, 0.85, 0.35),
		"auto": true,
	},
}

# Lobby-configurable settings
var total_teams: int = 4          # 4 to 6 teams
var max_team_size: int = 3        # 1 to 4 members per team
var add_bot_teammates: bool = true # true = fill player's team with bots, false = pure solo
var bot_difficulty: int = 1       # 0 = Normal, 1 = Hard (Stronger), 2 = Nightmare (Elite)
var anti_team_enabled: bool = true
var low_fx_mode: bool = true      # Enabled by default for 1 GB RAM phones
var play_mode: String = "solo"    # "solo", "lan" (Phase 2), "online" (Phase 3)
var player_name: String = "SURVIVOR"

const DIFFICULTY_NAMES: Array[String] = ["NORMAL", "STRONG BOT", "ELITE BEAST"]


func get_phase_info(elapsed: float) -> Dictionary:
	var t := clampf(elapsed, 0.0, MATCH_DURATION)
	if t < PHASE_DAY_1_END:
		return {
			"phase": TimePhase.DAY,
			"label": "DAY 1",
			"next_label": "DUSK",
			"time_to_next": PHASE_DAY_1_END - t,
			"match_left": MATCH_DURATION - t,
		}
	elif t < PHASE_DUSK_END:
		return {
			"phase": TimePhase.DUSK,
			"label": "SHAAM (WARNING!)",
			"next_label": "BOMBING",
			"time_to_next": PHASE_DUSK_END - t,
			"match_left": MATCH_DURATION - t,
		}
	elif t < PHASE_NIGHT_END:
		return {
			"phase": TimePhase.NIGHT,
			"label": "NIGHT BOMBING!",
			"next_label": "DAWN",
			"time_to_next": PHASE_NIGHT_END - t,
			"match_left": MATCH_DURATION - t,
		}
	elif t < PHASE_DAWN_END:
		return {
			"phase": TimePhase.DAWN,
			"label": "BHOR (DAWN)",
			"next_label": "DAY 2",
			"time_to_next": PHASE_DAWN_END - t,
			"match_left": MATCH_DURATION - t,
		}
	else:
		return {
			"phase": TimePhase.DAY,
			"label": "DAY 2",
			"next_label": "END",
			"time_to_next": MATCH_DURATION - t,
			"match_left": MATCH_DURATION - t,
		}


func get_bot_stats(is_enemy: bool) -> Dictionary:
	# Enemy bot teams are intentionally stronger than normal players as requested!
	if not is_enemy:
		return {
			"hp_mult": 1.0,
			"dmg_mult": 0.9,
			"aim_err": 0.14,
			"reaction": 0.55,
			"speed": 182.0,
		}
	match bot_difficulty:
		0:
			return {"hp_mult": 1.0, "dmg_mult": 0.85, "aim_err": 0.16, "reaction": 0.58, "speed": 176.0}
		1:
			return {"hp_mult": 1.25, "dmg_mult": 1.10, "aim_err": 0.085, "reaction": 0.34, "speed": 196.0}
		_:
			return {"hp_mult": 1.50, "dmg_mult": 1.30, "aim_err": 0.045, "reaction": 0.20, "speed": 212.0}


static func format_time(sec: float) -> String:
	var s := maxi(0, int(ceilf(sec)))
	var m := s / 60
	var r := s % 60
	return "%02d:%02d" % [m, r]
