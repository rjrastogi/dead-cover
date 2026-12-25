extends RefCounted
## Player & Bot entity for Dead Cover (lightweight RefCounted struct for 1 GB RAM phones).

class_name Combatant

enum LifeState { ALIVE, KNOCKED, DEAD }

var id: int = 0
var team_id: int = 0
var display_name: String = "PLAYER"
var is_player: bool = false
var is_enemy_bot: bool = false

var pos: Vector2 = Vector2.ZERO
var aim_dir: Vector2 = Vector2.RIGHT
var move_dir: Vector2 = Vector2.ZERO
var radius: float = 17.0
var speed: float = 195.0

var state: int = LifeState.ALIVE
var hp: float = 100.0
var max_hp: float = 100.0
var armor: float = 0.0
var hunger: float = 100.0
var infected: bool = false
var infection_tick: float = 0.0

# Knock & Revive exact rules:
# - 10s bleed-out bar pauses right where it is when a teammate touches/revives!
# - Resumes from that exact value if teammate leaves early!
# - Takes 5.5s continuous revive -> stands up with very low HP (15)
var knock_timer: float = 10.0
var revive_progress: float = 0.0
var being_revived: bool = false
var revive_target_id: int = -1

# Anti-teaming state
var teaming_timer: float = 0.0
var last_fight_time: float = -10.0
var teaming_draining: bool = false

# Combat & Inventory
var weapon_id: String = "pistol"
var mag_ammo: int = 12
var reserve_ammo: int = 48
var fire_cd: float = 0.0
var reload_timer: float = 0.0
var muzzle_flash: float = 0.0
var hit_flash: float = 0.0
var dmg_mult: float = 1.0
var aim_err: float = 0.0
var reaction_cd: float = 0.35

var food_count: int = 1
var medkit_count: int = 1
var antidote_count: int = 1
var inside_shelter: bool = false
var kills: int = 0
var zombie_kills: int = 0
var dmg_taken_from_team: Dictionary = {}
var last_attacker_id: int = -1
var last_attacker_team: int = -1

# Bot AI throttled state
var ai_timer: float = 0.0
var ai_wander_target: Vector2 = Vector2.ZERO
var ai_fire_want: bool = false
var ai_burst_timer: float = 0.0
var walk_phase: float = 0.0


func init_entity(p_id: int, p_team: int, p_name: String, p_pos: Vector2, p_is_player: bool) -> void:
	id = p_id
	team_id = p_team
	display_name = p_name
	pos = p_pos
	is_player = p_is_player
	is_enemy_bot = (not p_is_player) and (p_team != 0)
	var stats := GameConfig.get_bot_stats(is_enemy_bot)
	if is_player:
		max_hp = GameConfig.MAX_HP
		dmg_mult = 1.0
		aim_err = 0.0
		speed = 205.0
		weapon_id = "pistol"
	else:
		max_hp = GameConfig.MAX_HP * stats["hp_mult"]
		dmg_mult = stats["dmg_mult"]
		aim_err = stats["aim_err"]
		reaction_cd = stats["reaction"]
		speed = stats["speed"]
		# Enemy bot teams occasionally start with stronger weapons!
		if is_enemy_bot and GameConfig.bot_difficulty >= 1:
			weapon_id = "smg" if (p_id % 2 == 0) else "rifle" if GameConfig.bot_difficulty >= 2 else "pistol"
		else:
			weapon_id = "pistol"

	hp = max_hp
	hunger = GameConfig.MAX_HUNGER
	armor = 25.0 if (is_enemy_bot and GameConfig.bot_difficulty >= 2) else 0.0
	var w: Dictionary = GameConfig.WEAPONS[weapon_id]
	mag_ammo = w["mag"]
	reserve_ammo = w["mag"] * 4
	state = LifeState.ALIVE
	knock_timer = GameConfig.KNOCK_BLEEDOUT_TIME
	revive_progress = 0.0
	being_revived = false
	infected = false
	ai_wander_target = p_pos
	ai_timer = randf() * 0.4


func get_weapon() -> Dictionary:
	return GameConfig.WEAPONS[weapon_id]


func start_reload() -> bool:
	if state != LifeState.ALIVE or reload_timer > 0.0:
		return false
	var w := get_weapon()
	if mag_ammo >= w["mag"] or reserve_ammo <= 0:
		return false
	reload_timer = w["reload"]
	return true


func equip_weapon(new_id: String) -> void:
	if not GameConfig.WEAPONS.has(new_id):
		return
	var w: Dictionary = GameConfig.WEAPONS[new_id]
	if weapon_id == new_id:
		reserve_ammo += w["mag"] * 2
		return
	weapon_id = new_id
	mag_ammo = w["mag"]
	reserve_ammo = maxi(reserve_ammo, w["mag"] * 2)
	reload_timer = 0.0


func use_food() -> bool:
	if state != LifeState.ALIVE or food_count <= 0 or (hunger >= 99.0 and hp >= max_hp - 1.0):
		return false
	food_count -= 1
	hunger = minf(GameConfig.MAX_HUNGER, hunger + 42.0)
	hp = minf(max_hp, hp + 8.0)
	return true


func use_medkit() -> bool:
	if state != LifeState.ALIVE or medkit_count <= 0 or hp >= max_hp - 1.0:
		return false
	medkit_count -= 1
	hp = minf(max_hp, hp + 52.0)
	return true


func use_antidote() -> bool:
	if state != LifeState.ALIVE or antidote_count <= 0 or not infected:
		return false
	antidote_count -= 1
	infected = false
	infection_tick = 0.0
	hp = minf(max_hp, hp + 10.0)
	return true


func get_head_pos() -> Vector2:
	return pos + Vector2(0, -10.0)
