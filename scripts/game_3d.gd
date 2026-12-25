extends Node3D
## DEAD COVER v3.0 — PUBG Edition (True 3D, Fair LOS Burst-Fire Bots, Spawn Shield,
## ADS Scope, Crouch, 220m PBR Normal-Mapped Town, Night Bombing, Headshot Zombies!).

class Entity3D:
	var id: int = 0
	var team_id: int = 0
	var display_name: String = "PLAYER"
	var is_player: bool = false
	var is_enemy_bot: bool = false
	var state: int = 0 # 0=ALIVE, 1=KNOCKED, 2=DEAD

	var node: CharacterBody3D
	var rig: Dictionary = {}
	var pos: Vector3 = Vector3.ZERO
	var yaw: float = 0.0
	var pitch: float = 0.0
	var hp: float = 100.0
	var max_hp: float = 100.0
	var armor: float = 0.0
	var hunger: float = 100.0
	var infected: bool = false
	var spawn_shield: float = 0.0
	var crouching: bool = false
	var ads: bool = false

	var knock_timer: float = 10.0
	var revive_progress: float = 0.0
	var being_revived: bool = false
	var revive_target_id: int = -1
	var teaming_timer: float = 0.0
	var last_fight_time: float = -10.0
	var teaming_draining: bool = false

	var weapon_id: String = "smg"
	var mag_ammo: int = 32
	var reserve_ammo: int = 128
	var fire_cd: float = 0.0
	var reload_timer: float = 0.0
	var muzzle_timer: float = 0.0
	var dmg_mult: float = 1.0
	var aim_err: float = 0.0
	var vert_err: float = 0.0
	var speed: float = 6.6
	var bot_fire_mult: float = 2.4
	var bot_sight: float = 31.0
	var burst_min: int = 1
	var burst_max: int = 3
	var pause_min: float = 2.0
	var pause_max: float = 3.6
	var burst_left: int = 0
	var burst_pause: float = 1.2
	var reaction_min: float = 0.85
	var reaction_max: float = 1.55
	var reaction_timer: float = 0.0
	var turn_speed: float = 3.1
	var target_yaw: float = 0.0
	var flinch_timer: float = 0.0
	var spotted_id: int = -1
	var retreating: bool = false

	var food_count: int = 2
	var medkit_count: int = 2
	var antidote_count: int = 1
	var inside_shelter: bool = false
	var kills: int = 0
	var zombie_kills: int = 0
	var last_attacker_id: int = -1
	var walk_phase: float = 0.0
	var ai_timer: float = 0.0
	var ai_target_pos: Vector3 = Vector3.ZERO
	var ai_fire: bool = false

	func get_weapon() -> Dictionary:
		return GameConfig.WEAPONS[weapon_id]

	func start_reload() -> bool:
		if state != 0 or reload_timer > 0.0:
			return false
		var w := get_weapon()
		if mag_ammo >= int(w["mag"]) or reserve_ammo <= 0:
			return false
		reload_timer = float(w["reload"])
		return true

	func equip_weapon(nid: String) -> void:
		if not GameConfig.WEAPONS.has(nid):
			return
		var w: Dictionary = GameConfig.WEAPONS[nid]
		if weapon_id == nid:
			reserve_ammo += int(w["mag"]) * 2
			return
		weapon_id = nid
		mag_ammo = int(w["mag"])
		reserve_ammo = maxi(reserve_ammo, int(w["mag"]) * 2)
		reload_timer = 0.0

	func use_food() -> bool:
		if state != 0 or food_count <= 0 or (hunger >= 99.0 and hp >= max_hp - 1.0):
			return false
		food_count -= 1
		hunger = minf(GameConfig.MAX_HUNGER, hunger + 42.0)
		hp = minf(max_hp, hp + 8.0)
		return true

	func use_medkit() -> bool:
		if state != 0 or medkit_count <= 0 or hp >= max_hp - 1.0:
			return false
		medkit_count -= 1
		hp = minf(max_hp, hp + 54.0)
		return true

	func use_antidote() -> bool:
		if state != 0 or antidote_count <= 0 or not infected:
			return false
		antidote_count -= 1
		infected = false
		hp = minf(max_hp, hp + 10.0)
		return true


class Zombie3D:
	var id: int = 0
	var node: CharacterBody3D
	var rig: Dictionary = {}
	var pos: Vector3 = Vector3.ZERO
	var hp: float = 75.0
	var max_hp: float = 75.0
	var alive: bool = true
	var speed: float = 3.5
	var attack_cd: float = 0.4
	var claw_timer: float = 0.0
	var groan_cd: float = 3.0
	var walk_phase: float = 0.0

	func get_head_pos() -> Vector3:
		return pos + Vector3(0, 1.78, 0)


class Bomb3D:
	var active: bool = false
	var pos: Vector3 = Vector3.ZERO
	var radius: float = 9.0
	var fuse: float = 1.5
	var max_fuse: float = 1.5
	var exploded: bool = false
	var blast_timer: float = 0.0
	var whistled: bool = false
	var ring_mesh: MeshInstance3D
	var bomb_mesh: MeshInstance3D
	var fire_mesh: MeshInstance3D
	var flash_light: OmniLight3D


var shelters: Array[Dictionary] = []
var roads: Array[Rect2] = []
var spawn_anchors: Array[Vector3] = []
var loot_spawns: Array[Vector3] = []
var night_lamps: Array[MeshInstance3D] = []

var combatants: Array[Entity3D] = []
var zombies: Array[Zombie3D] = []
var loot_items: Array[Dictionary] = []
var bombs: Array[Bomb3D] = []
var tracers: Array[Dictionary] = []

var player_entity: Entity3D = null
var spectate_idx: int = 0

var match_elapsed: float = 0.0
var last_phase: int = GameConfig.TimePhase.DAY
var match_over: bool = false
var paused: bool = false
var zombie_spawn_timer: float = 12.0
var bomb_spawn_timer: float = 0.6
var anti_team_tick: float = 0.0
var next_zombie_id: int = 1
var hold_revive: bool = false
var kb_fire: bool = false
var shake_mag: float = 0.0

var _world_env: WorldEnvironment
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _cam: Camera3D
var _muzzle_light: OmniLight3D
var _hud: Control
var _red_flash: ColorRect
var _flash_alpha: float = 0.0
var _mat_tracer: StandardMaterial3D
var _mat_bomb_ring: StandardMaterial3D
var _mat_fire: StandardMaterial3D


func _ready() -> void:
	_setup_environment()
	var built := WorldBuilder3D.build_world(self)
	shelters = built["shelters"]
	roads = built["roads"]
	spawn_anchors = built["spawn_anchors"]
	loot_spawns = built["loot_spawns"]
	night_lamps = built["night_lamps"]

	_cam = Camera3D.new()
	_cam.fov = 68.0
	_cam.near = 0.15
	_cam.far = float(GameConfig.get_quality_preset()["far"])
	add_child(_cam)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.light_color = Color(1.0, 0.78, 0.34)
	_muzzle_light.omni_range = 10.0
	_muzzle_light.light_energy = 0.0
	add_child(_muzzle_light)

	_mat_tracer = StandardMaterial3D.new()
	_mat_tracer.albedo_color = Color(1.0, 0.90, 0.38)
	_mat_tracer.emission_enabled = true
	_mat_tracer.emission = Color(1.0, 0.85, 0.25)
	_mat_tracer.emission_energy_multiplier = 2.4

	_mat_bomb_ring = StandardMaterial3D.new()
	_mat_bomb_ring.albedo_color = Color(1.0, 0.18, 0.14, 0.48)
	_mat_bomb_ring.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_bomb_ring.emission_enabled = true
	_mat_bomb_ring.emission = Color(1.0, 0.18, 0.12)
	_mat_bomb_ring.emission_energy_multiplier = 1.6

	_mat_fire = StandardMaterial3D.new()
	_mat_fire.albedo_color = Color(1.0, 0.56, 0.14, 0.92)
	_mat_fire.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_fire.emission_enabled = true
	_mat_fire.emission = Color(1.0, 0.45, 0.08)
	_mat_fire.emission_energy_multiplier = 3.6

	_init_bomb_pool()
	_setup_hud()
	_spawn_teams()
	_spawn_initial_loot()
	_apply_quality()
	AudioManager.play_bgm("bgm_day")
	_hud.add_kill_feed("8s SPAWN SHIELD! LOOT FIRST — BOTS USE REAL LINE-OF-SIGHT!", Color(0.56, 0.92, 1.0))


func _setup_environment() -> void:
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color(0.22, 0.46, 0.82)
	_sky_mat.sky_horizon_color = Color(0.74, 0.82, 0.90)
	_sky_mat.ground_bottom_color = Color(0.20, 0.24, 0.18)
	_sky_mat.ground_horizon_color = Color(0.56, 0.60, 0.52)
	_sky_mat.sun_angle_max = 12.0

	var sky := Sky.new()
	sky.sky_material = _sky_mat

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.85
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.74, 0.80, 0.88)
	_env.fog_density = 0.0044
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.08
	_env.adjustment_saturation = 0.94

	_world_env = WorldEnvironment.new()
	_world_env.environment = _env
	add_child(_world_env)

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-42, 38, 0)
	_sun.light_energy = 1.35
	_sun.light_color = Color(1.0, 0.94, 0.82)
	add_child(_sun)


func _apply_quality() -> void:
	GameConfig.apply_quality_settings(get_viewport(), _sun, _env)
	var q := GameConfig.get_quality_preset()
	_cam.far = float(q["far"])


func _init_bomb_pool() -> void:
	for i in range(10):
		var b := Bomb3D.new()
		b.ring_mesh = MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 9.0
		rm.bottom_radius = 9.0
		rm.height = 0.08
		b.ring_mesh.mesh = rm
		b.ring_mesh.material_override = _mat_bomb_ring
		b.ring_mesh.visible = false
		add_child(b.ring_mesh)

		b.bomb_mesh = MeshInstance3D.new()
		var bm := CapsuleMesh.new()
		bm.radius = 0.35
		bm.height = 1.5
		b.bomb_mesh.mesh = bm
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color(0.18, 0.18, 0.20)
		mm.emission_enabled = true
		mm.emission = Color(1.0, 0.45, 0.12)
		mm.emission_energy_multiplier = 1.8
		b.bomb_mesh.material_override = mm
		b.bomb_mesh.visible = false
		add_child(b.bomb_mesh)

		b.fire_mesh = MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 1.0
		fm.height = 2.0
		fm.radial_segments = 12
		fm.rings = 7
		b.fire_mesh.mesh = fm
		b.fire_mesh.material_override = _mat_fire
		b.fire_mesh.visible = false
		add_child(b.fire_mesh)

		b.flash_light = OmniLight3D.new()
		b.flash_light.light_color = Color(1.0, 0.56, 0.16)
		b.flash_light.omni_range = 28.0
		b.flash_light.light_energy = 0.0
		add_child(b.flash_light)
		bombs.append(b)


func _setup_hud() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)

	_red_flash = ColorRect.new()
	_red_flash.color = Color(0.95, 0.12, 0.10, 0.0)
	_red_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_red_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(_red_flash)

	_hud = load("res://scripts/hud_3d.gd").new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.game_ref = self
	cl.add_child(_hud)
	_hud.action_reload.connect(_on_player_reload)
	_hud.action_jump.connect(_on_player_jump)
	_hud.action_crouch_toggle.connect(func():
		if player_entity and player_entity.state == 0:
			player_entity.crouching = not player_entity.crouching
	)
	_hud.action_ads_toggle.connect(func():
		if player_entity and player_entity.state == 0:
			player_entity.ads = not player_entity.ads
			AudioManager.play_sfx("sfx_click", -6.0)
	)
	_hud.action_medkit.connect(_on_player_medkit)
	_hud.action_food.connect(_on_player_food)
	_hud.action_antidote.connect(_on_player_antidote)
	_hud.action_revive_changed.connect(func(h: bool): hold_revive = h)
	_hud.action_next_spectate.connect(func():
		spectate_idx += 1
		AudioManager.play_sfx("sfx_click", -4.0)
	)
	_hud.action_toggle_fpp.connect(func():
		GameConfig.fpp_mode = not GameConfig.fpp_mode
		AudioManager.play_sfx("sfx_click", -4.0)
	)
	_hud.action_cycle_gfx.connect(func():
		GameConfig.graphics_quality = (GameConfig.graphics_quality + 1) % 3
		_apply_quality()
		AudioManager.play_sfx("sfx_click", -4.0)
		_hud.add_kill_feed("GRAPHICS: %s" % GameConfig.QUALITY_NAMES[GameConfig.graphics_quality], Color(0.75, 0.85, 1.0))
	)
	_hud.action_pause.connect(_toggle_pause)
	_hud.action_restart.connect(func():
		AudioManager.play_sfx("sfx_click")
		get_tree().reload_current_scene()
	)
	_hud.action_menu.connect(func():
		AudioManager.play_sfx("sfx_click")
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
	)


func _spawn_teams() -> void:
	var next_id := 1
	for t in range(GameConfig.total_teams):
		var anchor: Vector3 = spawn_anchors[t % spawn_anchors.size()]
		var cnt := GameConfig.max_team_size
		if t == 0 and not GameConfig.add_bot_teammates:
			cnt = 1
		for m in range(cnt):
			var c := Entity3D.new()
			c.id = next_id
			next_id += 1
			c.team_id = t
			c.is_player = (t == 0 and m == 0)
			c.is_enemy_bot = (not c.is_player) and (t != 0)
			c.display_name = GameConfig.player_name if c.is_player else ("%s-%d" % [GameConfig.TEAM_NAMES[t], m + 1])

			var stats := GameConfig.get_bot_stats(c.is_enemy_bot)
			if c.is_player:
				c.max_hp = 100.0
				c.armor = 50.0 # Solid starting Level-2 vest!
				c.speed = 6.8
				c.weapon_id = "rifle"
				c.spawn_shield = GameConfig.SPAWN_SHIELD_SEC
			else:
				c.max_hp = 100.0 * float(stats["hp_mult"])
				c.dmg_mult = float(stats["dmg_mult"])
				c.aim_err = float(stats["aim_err"])
				c.vert_err = float(stats["vert_err"])
				c.speed = float(stats["speed"])
				c.bot_fire_mult = float(stats["fire_mult"])
				c.bot_sight = float(stats["sight"])
				c.burst_min = int(stats["burst_min"])
				c.burst_max = int(stats["burst_max"])
				c.pause_min = float(stats["pause_min"])
				c.pause_max = float(stats["pause_max"])
				c.reaction_min = float(stats["reaction_min"])
				c.reaction_max = float(stats["reaction_max"])
				c.turn_speed = float(stats["turn_speed"])
				c.burst_pause = randf_range(1.2, 2.4)
				c.weapon_id = "pistol" # Bots loot better guns like real players!
			c.hp = c.max_hp
			var w := c.get_weapon()
			c.mag_ammo = int(w["mag"])
			c.reserve_ammo = int(w["mag"]) * 4

			var off := Vector3(cos(m * 1.57) * 2.8, 0.2, sin(m * 1.57) * 2.8)
			var body := CharacterBody3D.new()
			body.collision_layer = 2
			body.collision_mask = 1
			body.position = anchor + off
			var cs := CollisionShape3D.new()
			var cap := CapsuleShape3D.new()
			cap.radius = 0.46
			cap.height = 1.85
			cs.shape = cap
			cs.position.y = 0.92
			body.add_child(cs)
			c.rig = ModelFactory3D.build_soldier(GameConfig.TEAM_COLORS[t], c.is_player)
			body.add_child(c.rig["root"])
			add_child(body)
			c.node = body
			c.pos = body.position
			c.ai_target_pos = body.position
			c.yaw = atan2(-body.position.x, -body.position.z)
			combatants.append(c)
			if c.is_player:
				player_entity = c


func _spawn_initial_loot() -> void:
	var table: Array[String] = ["food", "medkit", "antidote", "ammo", "rifle", "shotgun", "smg", "vest"]
	for i in range(loot_spawns.size()):
		_spawn_loot(table[i % table.size()], loot_spawns[i])
	if player_entity:
		_spawn_loot("medkit", player_entity.pos + Vector3(3.4, 0.4, -2.2))
		_spawn_loot("antidote", player_entity.pos + Vector3(-2.8, 0.4, -2.4))


func _spawn_loot(kind: String, pos: Vector3) -> void:
	var mesh := ModelFactory3D.build_loot_mesh(kind)
	mesh.position = Vector3(pos.x, 0.15, pos.z)
	add_child(mesh)
	loot_items.append({"kind": kind, "pos": mesh.position, "mesh": mesh, "picked": false})


func _physics_process(delta: float) -> void:
	if paused:
		return
	var dt := minf(delta, 0.05)

	if not match_over:
		match_elapsed += dt
		_update_phase_sky_and_events(dt)
		_update_combatants(dt)
		_update_zombies(dt)
		_update_bombs(dt)
		anti_team_tick += dt
		if anti_team_tick >= 0.25:
			_check_anti_teaming(anti_team_tick)
			anti_team_tick = 0.0
		_check_win_conditions()

	for i in range(tracers.size() - 1, -1, -1):
		tracers[i]["t"] -= dt
		if tracers[i]["t"] <= 0.0:
			if is_instance_valid(tracers[i]["mesh"]):
				tracers[i]["mesh"].queue_free()
			tracers.remove_at(i)

	var t_ms := Time.get_ticks_msec() * 0.002
	for it in loot_items:
		if not it["picked"] and is_instance_valid(it["mesh"]):
			it["mesh"].rotation.y = t_ms

	_muzzle_light.light_energy = maxf(0.0, _muzzle_light.light_energy - dt * 28.0)
	shake_mag = maxf(0.0, shake_mag - dt * 2.2)
	_flash_alpha = maxf(0.0, _flash_alpha - dt * 2.4)
	_red_flash.color = Color(0.95, 0.12, 0.10, _flash_alpha)

	_update_camera(dt)


func _update_phase_sky_and_events(dt: float) -> void:
	var info := GameConfig.get_phase_info(match_elapsed)
	var ph: int = info["phase"]
	if ph != last_phase:
		last_phase = ph
		match ph:
			GameConfig.TimePhase.DUSK:
				AudioManager.play_sfx("sfx_siren", -2.0)
				_hud.add_kill_feed("SHAAM WARNING! BOMBING IN 30 SEC — GET UNDER A ROOF!", Color(1.0, 0.62, 0.22))
			GameConfig.TimePhase.NIGHT:
				AudioManager.play_bgm("bgm_night")
				_hud.add_kill_feed("NIGHT BOMBING! HIDE IN HOUSE / BUS / CHHATRI!", Color(1.0, 0.28, 0.28))
				bomb_spawn_timer = 0.25
			GameConfig.TimePhase.DAWN:
				AudioManager.play_bgm("bgm_day")
				_hud.add_kill_feed("BHOR (DAWN) — BOMBING STOPPED!", Color(0.55, 0.85, 1.0))
			GameConfig.TimePhase.DAY:
				_hud.add_kill_feed("DAY 2 BEGINS! MOST KILLS WINS AT 10:00!", Color(0.56, 1.0, 0.62))

	var target_top := Color(0.22, 0.46, 0.82)
	var target_hor := Color(0.74, 0.82, 0.90)
	var target_sun_e := 1.35
	var target_amb := 0.85
	var lamp_e := 0.2
	match ph:
		GameConfig.TimePhase.DUSK:
			target_top = Color(0.28, 0.22, 0.36)
			target_hor = Color(0.95, 0.44, 0.16)
			target_sun_e = 0.72
			target_amb = 0.56
			lamp_e = 2.2
		GameConfig.TimePhase.NIGHT:
			target_top = Color(0.03, 0.04, 0.10)
			target_hor = Color(0.10, 0.10, 0.18)
			target_sun_e = 0.18
			target_amb = 0.28
			lamp_e = 4.0
		GameConfig.TimePhase.DAWN:
			target_top = Color(0.32, 0.30, 0.52)
			target_hor = Color(0.96, 0.62, 0.46)
			target_sun_e = 0.82
			target_amb = 0.62
			lamp_e = 1.2

	_sky_mat.sky_top_color = _sky_mat.sky_top_color.lerp(target_top, dt * 1.4)
	_sky_mat.sky_horizon_color = _sky_mat.sky_horizon_color.lerp(target_hor, dt * 1.4)
	_env.fog_light_color = _env.fog_light_color.lerp(target_hor, dt * 1.4)
	_sun.light_energy = lerpf(_sun.light_energy, target_sun_e, dt * 1.4)
	_env.ambient_light_energy = lerpf(_env.ambient_light_energy, target_amb, dt * 1.4)
	for lm in night_lamps:
		if lm.material_override is StandardMaterial3D:
			lm.material_override.emission_energy_multiplier = lamp_e

	zombie_spawn_timer -= dt
	if zombie_spawn_timer <= 0.0:
		zombie_spawn_timer = randf_range(GameConfig.ZOMBIE_SPAWN_MIN, GameConfig.ZOMBIE_SPAWN_MAX)
		if ph == GameConfig.TimePhase.NIGHT:
			zombie_spawn_timer *= 0.65
		_spawn_random_zombie()

	if ph == GameConfig.TimePhase.NIGHT:
		bomb_spawn_timer -= dt
		if bomb_spawn_timer <= 0.0:
			bomb_spawn_timer = float(GameConfig.get_quality_preset()["bomb_interval"])
			_trigger_bomb()


func _has_los(from_pos: Vector3, to_pos: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from_pos, to_pos, 1)
	var hit := space.intersect_ray(q)
	return hit.is_empty()


func _update_combatants(dt: float) -> void:
	for c in combatants:
		if c.state == 2:
			continue
		c.fire_cd = maxf(0.0, c.fire_cd - dt)
		c.muzzle_timer = maxf(0.0, c.muzzle_timer - dt)
		c.spawn_shield = maxf(0.0, c.spawn_shield - dt)
		c.rig["muzzle"].visible = c.muzzle_timer > 0.0
		c.being_revived = false

		if c.reload_timer > 0.0:
			c.reload_timer -= dt
			if c.reload_timer <= 0.0:
				var w := c.get_weapon()
				var need := int(w["mag"]) - c.mag_ammo
				var take := mini(need, c.reserve_ammo)
				c.mag_ammo += take
				c.reserve_ammo -= take

		c.inside_shelter = _is_inside_shelter(c.pos)

		if c.state == 0:
			c.hunger = maxf(0.0, c.hunger - GameConfig.HUNGER_DRAIN_PER_SEC * dt)
			if c.hunger <= 0.0:
				_apply_damage(c, GameConfig.STARVE_HP_DRAIN * dt, -1, false)
			if c.infected:
				_apply_damage(c, GameConfig.INFECTION_HP_DRAIN * dt, -1, false)
			if c.teaming_draining:
				_apply_damage(c, GameConfig.TEAMING_HP_DRAIN * dt, -1, false)

		if c.is_player:
			_drive_player(c, dt)
		else:
			_drive_bot(c, dt)

		if not c.node.is_on_floor():
			c.node.velocity.y -= 18.0 * dt
		c.node.move_and_slide()
		c.pos = c.node.position
		c.pos.x = clampf(c.pos.x, -108.0, 108.0)
		c.pos.z = clampf(c.pos.z, -108.0, 108.0)
		c.node.position = c.pos
		c.node.rotation.y = c.yaw

		var spd := Vector2(c.node.velocity.x, c.node.velocity.z).length()
		if spd > 0.3:
			c.walk_phase += dt * 11.0
		var sw := sin(c.walk_phase) * minf(0.55, spd * 0.09)
		c.rig["leg_l"].rotation.x = sw
		c.rig["leg_r"].rotation.x = -sw
		if c.state == 1:
			c.rig["body"].rotation.x = PI * 0.42
			c.rig["body"].position.y = -0.35
		elif c.crouching:
			c.rig["body"].rotation.x = 0.0
			c.rig["body"].position.y = -0.42
		else:
			c.rig["body"].rotation.x = 0.0
			c.rig["body"].position.y = 0.0
		c.rig["gun_pivot"].rotation.x = c.pitch if c.state == 0 else 0.0

		if c.state == 0:
			_check_loot_pickup(c)

	# Knock & Revive exact rules (10s bleed-out bar pauses on touch!)
	for c in combatants:
		if c.state != 1:
			continue
		var rev := _find_reviver(c)
		if rev != null:
			c.being_revived = true
			c.revive_progress += dt
			if c.revive_progress >= GameConfig.REVIVE_DURATION:
				c.state = 0
				c.hp = GameConfig.REVIVE_HP_AFTER
				c.knock_timer = GameConfig.KNOCK_BLEEDOUT_TIME
				c.revive_progress = 0.0
				c.being_revived = false
				AudioManager.play_sfx("sfx_revive", -2.0)
				_hud.add_kill_feed("%s revived %s! (LOW HP!)" % [rev.display_name, c.display_name], Color(0.45, 1.0, 0.62))
		else:
			c.being_revived = false
			c.revive_progress = maxf(0.0, c.revive_progress - dt * 0.4)
			c.knock_timer -= dt
			if c.knock_timer <= 0.0:
				_eliminate_combatant(c, c.last_attacker_id, "BLED OUT")


func _drive_player(c: Entity3D, _dt: float) -> void:
	var ld: Vector2 = _hud.consume_look_delta()
	var sens := GameConfig.look_sensitivity * (0.55 if c.ads else 1.0)
	c.yaw -= ld.x * sens
	c.pitch = clampf(c.pitch - ld.y * sens, -0.78, 0.72)

	var mv: Vector2 = _hud.move_vec
	if mv.length() < 0.08:
		var kx := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		var ky := float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		mv = Vector2(kx, ky).limit_length(1.0)
	var forward := Vector3(-sin(c.yaw), 0, -cos(c.yaw))
	var right := Vector3(cos(c.yaw), 0, -sin(c.yaw))
	var sp := c.speed
	if c.state == 1:
		sp = 1.8
	elif c.crouching or c.ads:
		sp *= 0.62
	elif c.hunger < 15.0:
		sp *= 0.82
	var wdir: Vector3 = (right * mv.x - forward * mv.y) * sp
	c.node.velocity.x = wdir.x
	c.node.velocity.z = wdir.z

	if c.state == 0:
		_update_crosshair_state()
		if _hud.fire_held or kb_fire:
			_fire_player_ray(c)


func _update_crosshair_state() -> void:
	var origin := _cam.global_position
	var dir := -_cam.global_transform.basis.z
	var state := 0
	for z in zombies:
		if not z.alive:
			continue
		if _ray_sphere_hit(origin, dir, z.get_head_pos(), 0.44, 85.0) > 0.0:
			state = 2
			break
	if state == 0:
		for c in combatants:
			if c.state == 2 or c.team_id == 0:
				continue
			if _ray_sphere_hit(origin, dir, c.pos + Vector3(0, 1.15, 0), 0.72, 85.0) > 0.0:
				state = 1
				break
	_hud.crosshair_state = state


func _drive_bot(c: Entity3D, dt: float) -> void:
	if c.state == 1:
		var ally := _nearest_ally(c, false)
		if ally:
			var d := ally.pos - c.pos
			d.y = 0
			var nd := d.normalized()
			c.node.velocity.x = nd.x * 1.6
			c.node.velocity.z = nd.z * 1.6
			c.yaw = lerp_angle(c.yaw, atan2(-nd.x, -nd.z), clampf(dt * 3.5, 0.0, 1.0))
		else:
			c.node.velocity.x = 0
			c.node.velocity.z = 0
		return

	# Smooth human-like timers
	c.burst_pause = maxf(0.0, c.burst_pause - dt)
	c.reaction_timer = maxf(0.0, c.reaction_timer - dt)
	c.flinch_timer = maxf(0.0, c.flinch_timer - dt)
	c.ai_timer -= dt

	if c.ai_timer <= 0.0:
		c.ai_timer = 0.42 + randf() * 0.28
		c.crouching = false
		if c.infected and c.antidote_count > 0:
			c.use_antidote()
		if c.hunger < 45.0 and c.food_count > 0:
			c.use_food()
		if c.mag_ammo == 0:
			c.start_reload()

		var info := GameConfig.get_phase_info(match_elapsed)
		var need_sh: bool = (info["phase"] == GameConfig.TimePhase.DUSK or info["phase"] == GameConfig.TimePhase.NIGHT)
		var ka := _nearest_knocked_ally(c)
		c.ai_fire = false
		c.retreating = false

		# Human instinct: retreat to cover & crouch-heal when hurt!
		if c.hp < c.max_hp * 0.58 and c.medkit_count > 0:
			c.retreating = true
			c.revive_target_id = -1
			if not c.inside_shelter:
				c.ai_target_pos = get_nearest_shelter_pos(c.pos)
			else:
				c.ai_target_pos = c.pos
				c.crouching = true
				c.use_medkit()
		elif ka != null and ka.pos.distance_to(c.pos) < 22.0:
			c.revive_target_id = ka.id
			c.ai_target_pos = ka.pos
		else:
			c.revive_target_id = -1
			if need_sh and not c.inside_shelter:
				c.ai_target_pos = get_nearest_shelter_pos(c.pos)
			else:
				var eye := c.pos + Vector3(0, 1.45, 0)
				# Opening grace period: bots calmly loot & patrol like normal players!
				var en: Entity3D = null
				if match_elapsed >= GameConfig.BOT_GRACE_PERIOD_SEC:
					en = _nearest_visible_enemy(c, c.bot_sight, eye)
				var zb := _nearest_zombie(c, 20.0)
				if zb != null and _has_los(eye, zb.get_head_pos()):
					var aim := zb.get_head_pos() - eye
					c.target_yaw = atan2(-aim.x, -aim.z)
					if c.spotted_id != (10000 + zb.id):
						c.spotted_id = 10000 + zb.id
						c.reaction_timer = randf_range(c.reaction_min, c.reaction_max)
					c.ai_fire = true
					# Back up nervously when zombie is close
					if zb.pos.distance_to(c.pos) < 7.0:
						c.ai_target_pos = c.pos - aim.normalized() * 5.0
					else:
						c.ai_target_pos = c.pos
				elif en != null:
					var d := en.pos - c.pos
					c.target_yaw = atan2(-d.x, -d.z)
					if c.spotted_id != en.id:
						# FIRST-SPOT HUMAN REACTION DELAY! (Never instant snap-fire!)
						c.spotted_id = en.id
						c.reaction_timer = randf_range(c.reaction_min, c.reaction_max)
						c.burst_pause = maxf(c.burst_pause, 0.35)
					c.ai_fire = true
					if randf() < 0.25:
						c.crouching = true
					if not need_sh and d.length() > 19.0:
						c.ai_target_pos = en.pos
					elif d.length() < 9.0:
						c.ai_target_pos = c.pos - d.normalized() * 6.0
					else:
						var strafe := Vector3(-d.z, 0, d.x).normalized() * (1.0 if ((c.id + int(match_elapsed)) % 2 == 0) else -1.0)
						c.ai_target_pos = c.pos + strafe * 4.5
				else:
					c.spotted_id = -1
					# Wander/loot casually between houses & roads like real players
					if c.pos.distance_to(c.ai_target_pos) < 3.5:
						if randf() < 0.45 and not shelters.is_empty():
							var sh_r: Rect2 = shelters[randi() % shelters.size()]["rect"]
							var cp := sh_r.get_center()
							c.ai_target_pos = Vector3(cp.x + randf_range(-4, 4), 0, cp.y + randf_range(-4, 4))
						else:
							c.ai_target_pos = Vector3(randf_range(-92, 92), 0, randf_range(-92, 92))

	var dv := c.ai_target_pos - c.pos
	dv.y = 0
	var move_v := Vector3.ZERO
	if dv.length() > 2.2:
		var nd := dv.normalized()
		var sp := c.speed * (0.65 if c.crouching else (1.05 if c.retreating else 1.0))
		move_v = nd * sp
		if not c.ai_fire:
			c.target_yaw = atan2(-nd.x, -nd.z)
	c.node.velocity.x = move_v.x
	c.node.velocity.z = move_v.z

	# Gradual human turning speed (NO instant snapping!)
	c.yaw = lerp_angle(c.yaw, c.target_yaw, clampf(dt * c.turn_speed, 0.0, 1.0))

	# Only shoot AFTER reaction delay, burst pause, and facing roughly toward target!
	var yaw_diff := absf(angle_difference(c.yaw, c.target_yaw))
	if c.ai_fire and not c.retreating and c.reaction_timer <= 0.0 and c.burst_pause <= 0.0 and yaw_diff < 0.34:
		if c.burst_left <= 0:
			c.burst_left = randi_range(c.burst_min, c.burst_max)
		_fire_bot_ray(c)


func _fire_player_ray(c: Entity3D) -> void:
	_do_fire(c, _cam.global_position, -_cam.global_transform.basis.z)


func _fire_bot_ray(c: Entity3D) -> void:
	var origin := c.pos + Vector3(0, 1.45, 0)
	var en := _nearest_visible_enemy(c, c.bot_sight, origin)
	var zb := _nearest_zombie(c, 20.0)
	var dir := Vector3(-sin(c.yaw), 0, -cos(c.yaw))
	var dist := 12.0
	if zb != null and _has_los(origin, zb.get_head_pos()):
		dir = (zb.get_head_pos() - origin).normalized()
		dist = origin.distance_to(zb.get_head_pos())
	elif en != null:
		dir = ((en.pos + Vector3(0, 1.15, 0)) - origin).normalized()
		dist = origin.distance_to(en.pos)
	else:
		c.ai_fire = false
		return

	# Human miss wobble: horizontal + vertical + moving penalty + flinch penalty + long-range inaccuracy!
	var moving_pen := 0.09 if Vector2(c.node.velocity.x, c.node.velocity.z).length() > 1.2 else 0.0
	var flinch_pen := 0.18 if c.flinch_timer > 0.0 else 0.0
	var range_pen := clampf((dist - 16.0) * 0.008, 0.0, 0.16)
	var h_err := c.aim_err + moving_pen + flinch_pen + range_pen
	var v_err := c.vert_err + moving_pen * 0.5 + flinch_pen * 0.5
	dir = dir.rotated(Vector3.UP, randf_range(-h_err, h_err))
	dir.y = clampf(dir.y + randf_range(-v_err, v_err), -0.5, 0.5)
	dir = dir.normalized()

	if _do_fire(c, origin, dir):
		c.burst_left -= 1
		if c.burst_left <= 0:
			c.burst_pause = randf_range(c.pause_min, c.pause_max)


func _do_fire(c: Entity3D, origin: Vector3, base_dir: Vector3) -> bool:
	if c.fire_cd > 0.0 or c.reload_timer > 0.0:
		return false
	if c.mag_ammo <= 0:
		c.start_reload()
		if c.is_player:
			AudioManager.play_sfx("sfx_reload", -3.0)
		return false
	var w := c.get_weapon()
	c.mag_ammo -= 1
	c.fire_cd = float(w["fire_rate"]) * (1.0 if c.is_player else c.bot_fire_mult)
	c.muzzle_timer = 0.06
	c.last_fight_time = match_elapsed
	c.teaming_timer = 0.0
	c.teaming_draining = false

	var muzzle_pos: Vector3 = c.rig["muzzle"].global_position
	if c.is_player:
		shake_mag = maxf(shake_mag, 0.04 if c.ads else 0.08)
		if bool(GameConfig.get_quality_preset()["dynamic_lights"]):
			_muzzle_light.global_position = muzzle_pos
			_muzzle_light.light_energy = 2.8

	var rng_max := float(w["range"])
	var dmg := float(w["dmg"]) * c.dmg_mult
	var spr := float(w["ads_spread"]) if c.ads else float(w["spread"])
	if c.crouching:
		spr *= 0.65
	var space := get_world_3d().direct_space_state
	for _p in range(int(w["pellets"])):
		var d := (base_dir + Vector3(randf_range(-spr, spr), randf_range(-spr * 0.6, spr * 0.6), randf_range(-spr, spr))).normalized()
		var end_pt := origin + d * rng_max

		var q := PhysicsRayQueryParameters3D.create(origin, end_pt, 1)
		var wall_res := space.intersect_ray(q)
		var best_t := rng_max
		if not wall_res.is_empty():
			best_t = origin.distance_to(wall_res["position"])

		var hit_z: Zombie3D = null
		var hit_head := false
		for z in zombies:
			if not z.alive:
				continue
			var th := _ray_sphere_hit(origin, d, z.get_head_pos(), 0.44, best_t)
			if th > 0.0:
				best_t = th
				hit_z = z
				hit_head = true
			else:
				var tb := _ray_sphere_hit(origin, d, z.pos + Vector3(0, 1.0, 0), 0.56, best_t)
				if tb > 0.0:
					best_t = tb
					hit_z = z
					hit_head = false

		var hit_c: Entity3D = null
		if hit_z == null or not hit_head:
			for other in combatants:
				if other.state == 2 or other.team_id == c.team_id:
					continue
				var tc := _ray_sphere_hit(origin, d, other.pos + Vector3(0, 1.15, 0), 0.68, best_t)
				if tc > 0.0:
					best_t = tc
					hit_c = other
					hit_z = null

		end_pt = origin + d * best_t
		_spawn_tracer(muzzle_pos, end_pt)

		if hit_c != null:
			_apply_damage(hit_c, dmg, c.id, true)
			hit_c.last_fight_time = match_elapsed
			hit_c.teaming_draining = false
			if c.is_player:
				AudioManager.play_sfx("sfx_hit", -3.0)
		elif hit_z != null:
			if hit_head:
				hit_z.hp -= dmg * 1.45
				if c.is_player:
					AudioManager.play_sfx("sfx_headshot", -2.0)
				if hit_z.hp <= 0.0:
					_kill_zombie(hit_z, c.id)
			elif c.is_player:
				AudioManager.play_sfx("sfx_body_ping", -5.0)

	# Quiet distant bot shots so audio stays crisp & pleasant!
	var dist_to_cam := c.pos.distance_to(_cam.global_position)
	if c.is_player:
		AudioManager.play_sfx(w["sfx"], -2.0, randf_range(0.95, 1.05))
	elif dist_to_cam < 58.0:
		AudioManager.play_sfx(w["sfx"], lerpf(-8.0, -24.0, dist_to_cam / 58.0), randf_range(0.92, 1.08))

	if c.mag_ammo == 0 and c.reserve_ammo > 0:
		c.start_reload()
	return true


func _ray_sphere_hit(ro: Vector3, rd: Vector3, center: Vector3, rad: float, max_d: float) -> float:
	var oc := ro - center
	var b := oc.dot(rd)
	var cc := oc.dot(oc) - rad * rad
	var disc := b * b - cc
	if disc < 0.0:
		return -1.0
	var t := -b - sqrt(disc)
	if t > 0.2 and t < max_d:
		return t
	return -1.0


func _spawn_tracer(a: Vector3, b: Vector3) -> void:
	var dist := a.distance_to(b)
	if dist < 0.3 or tracers.size() >= 24:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.045, 0.045, dist)
	mi.mesh = bm
	mi.material_override = _mat_tracer
	add_child(mi)
	mi.global_position = (a + b) * 0.5
	mi.look_at(b, Vector3.UP)
	tracers.append({"mesh": mi, "t": 0.065})


func _spawn_random_zombie() -> void:
	var cnt := 0
	for z in zombies:
		if z.alive:
			cnt += 1
	if cnt >= GameConfig.MAX_ZOMBIES:
		return
	var target := get_camera_target()
	var base := target.pos if target else Vector3.ZERO
	var ang := randf() * TAU
	var pos := base + Vector3(cos(ang), 0, sin(ang)) * randf_range(18.0, 38.0)
	pos.x = clampf(pos.x, -100, 100)
	pos.z = clampf(pos.z, -100, 100)
	pos.y = 0.2

	var z := Zombie3D.new()
	z.id = next_zombie_id
	next_zombie_id += 1
	z.hp = GameConfig.ZOMBIE_HP
	z.max_hp = GameConfig.ZOMBIE_HP
	z.speed = randf_range(3.0, 3.9)

	var body := CharacterBody3D.new()
	body.collision_layer = 4
	body.collision_mask = 1
	body.position = pos
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.44
	cap.height = 1.82
	cs.shape = cap
	cs.position.y = 0.91
	body.add_child(cs)
	z.rig = ModelFactory3D.build_zombie()
	body.add_child(z.rig["root"])
	add_child(body)
	z.node = body
	z.pos = pos
	zombies.append(z)
	if player_entity and pos.distance_to(player_entity.pos) < 34.0:
		AudioManager.play_sfx("sfx_zombie_groan", -6.0, randf_range(0.86, 1.12))


func _update_zombies(dt: float) -> void:
	for z in zombies:
		if not z.alive:
			continue
		z.attack_cd = maxf(0.0, z.attack_cd - dt)
		z.claw_timer = maxf(0.0, z.claw_timer - dt)
		z.groan_cd -= dt
		if z.groan_cd <= 0.0:
			z.groan_cd = randf_range(5.0, 9.0)
			if player_entity and z.pos.distance_to(player_entity.pos) < 28.0:
				AudioManager.play_sfx("sfx_zombie_groan", -10.0)

		var best: Entity3D = null
		var bd := 36.0
		for c in combatants:
			if c.state == 2:
				continue
			var d := z.pos.distance_to(c.pos)
			if d < bd:
				bd = d
				best = c
		if best:
			var dv := best.pos - z.pos
			dv.y = 0
			var nd := dv.normalized()
			z.node.rotation.y = atan2(-nd.x, -nd.z)
			if bd > 1.75:
				z.node.velocity.x = nd.x * z.speed
				z.node.velocity.z = nd.z * z.speed
				z.walk_phase += dt * 9.0
			else:
				z.node.velocity.x = 0
				z.node.velocity.z = 0
				if z.attack_cd <= 0.0:
					z.attack_cd = 1.25
					z.claw_timer = 0.28
					var was_inf := best.infected
					best.infected = true
					_apply_damage(best, GameConfig.ZOMBIE_SCRATCH_DMG, -1, true)
					if best.is_player:
						AudioManager.play_sfx("sfx_zombie_claw", -1.0)
						if not was_inf:
							_hud.add_kill_feed("ZOMBIE PUNJA! INFECTED — USE ANTIDOTE!", Color(0.45, 1.0, 0.35))
		if not z.node.is_on_floor():
			z.node.velocity.y -= 18.0 * dt
		z.node.move_and_slide()
		z.pos = z.node.position
		var sw := sin(z.walk_phase) * 0.45
		z.rig["leg_l"].rotation.x = sw
		z.rig["leg_r"].rotation.x = -sw
		var arm_x := -0.7 if z.claw_timer > 0.0 else 0.0
		z.rig["arm_l"].rotation.x = arm_x
		z.rig["arm_r"].rotation.x = arm_x


func _kill_zombie(z: Zombie3D, killer_id: int) -> void:
	z.alive = false
	if is_instance_valid(z.node):
		z.node.queue_free()
	var killer := _get_combatant(killer_id)
	if killer:
		killer.zombie_kills += 1
		if killer.zombie_kills % GameConfig.ZOMBIE_KILLS_PER_SCORE == 0:
			_hud.add_kill_feed("%s: 2 ZOMBIES = +1 KILL!" % killer.display_name, Color(0.55, 1.0, 0.45))
	var r := randf()
	var drop := "antidote" if r < 0.45 else ("medkit" if r < 0.65 else ("food" if r < 0.80 else ("ammo" if r < 0.92 else "rifle")))
	_spawn_loot(drop, z.pos)
	if killer and killer.is_player:
		_hud.add_kill_feed("ZOMBIE HEADSHOT! DROPPED %s!" % drop.to_upper(), Color(0.45, 1.0, 0.92))


func _trigger_bomb() -> void:
	var alive_list: Array[Entity3D] = []
	for c in combatants:
		if c.state != 2:
			alive_list.append(c)
	var pos := Vector3(randf_range(-95, 95), 0, randf_range(-95, 95))
	if not alive_list.is_empty() and randf() < 0.72:
		var pick := alive_list[randi() % alive_list.size()]
		pos = pick.pos + Vector3(randf_range(-14, 14), 0, randf_range(-14, 14))
	pos.x = clampf(pos.x, -100, 100)
	pos.z = clampf(pos.z, -100, 100)
	pos.y = 0.08
	for b in bombs:
		if not b.active:
			b.active = true
			b.exploded = false
			b.whistled = false
			b.pos = pos
			b.fuse = 1.5
			b.max_fuse = 1.5
			b.ring_mesh.position = pos
			b.ring_mesh.visible = true
			b.bomb_mesh.position = pos + Vector3(0, 42, 0)
			b.bomb_mesh.visible = true
			b.fire_mesh.visible = false
			return


func _update_bombs(dt: float) -> void:
	var dyn_lights := bool(GameConfig.get_quality_preset()["dynamic_lights"])
	for b in bombs:
		if not b.active:
			continue
		if not b.exploded:
			b.fuse -= dt
			var frac := clampf(b.fuse / b.max_fuse, 0.0, 1.0)
			b.bomb_mesh.position = b.pos + Vector3(0, 42.0 * frac, 0)
			if not b.whistled and b.fuse <= 1.05:
				b.whistled = true
				AudioManager.play_sfx("sfx_bomb_whistle", -8.0)
			if b.fuse <= 0.0:
				b.exploded = true
				b.blast_timer = 0.58
				b.ring_mesh.visible = false
				b.bomb_mesh.visible = false
				b.fire_mesh.position = b.pos + Vector3(0, 1.6, 0)
				b.fire_mesh.visible = true
				if dyn_lights:
					b.flash_light.position = b.pos + Vector3(0, 3.2, 0)
					b.flash_light.light_energy = 10.0
				var cam_t := get_camera_target()
				var muffled := (cam_t != null and cam_t.inside_shelter)
				AudioManager.play_sfx("sfx_boom_muffled" if muffled else "sfx_boom", -2.0)
				if b.pos.distance_to(_cam.global_position) < 44.0:
					shake_mag = maxf(shake_mag, 0.22 if muffled else 0.52)
				# ZOMBIES ARE 100% BOMB-PROOF!
				for c in combatants:
					if c.state == 2 or c.inside_shelter:
						continue
					var d := Vector2(c.pos.x - b.pos.x, c.pos.z - b.pos.z).length()
					if d <= b.radius:
						_apply_damage(c, 58.0 * (1.0 - (d / b.radius) * 0.45), -1, true)
		else:
			b.blast_timer -= dt
			var a := clampf(b.blast_timer / 0.58, 0.0, 1.0)
			var sc := lerpf(b.radius * 0.92, 1.2, a)
			b.fire_mesh.scale = Vector3(sc, sc * 0.72, sc)
			b.flash_light.light_energy = 10.0 * a if dyn_lights else 0.0
			if b.blast_timer <= 0.0:
				b.active = false
				b.fire_mesh.visible = false
				b.flash_light.light_energy = 0.0


func _check_anti_teaming(dt: float) -> void:
	if not GameConfig.anti_team_enabled:
		for c in combatants:
			c.teaming_draining = false
		return
	for c in combatants:
		c.teaming_draining = false
		if c.state != 0:
			c.teaming_timer = 0.0
			continue
		var near_nf := false
		for o in combatants:
			if o.state != 0 or o.team_id == c.team_id:
				continue
			if c.pos.distance_to(o.pos) <= GameConfig.TEAMING_DIST:
				var recent := (match_elapsed - c.last_fight_time < GameConfig.TEAMING_FIGHT_RESET_SEC) or (match_elapsed - o.last_fight_time < GameConfig.TEAMING_FIGHT_RESET_SEC)
				if not recent:
					near_nf = true
					break
		if near_nf:
			c.teaming_timer += dt
			if c.teaming_timer >= GameConfig.TEAMING_GRACE_SEC:
				c.teaming_draining = true
				if c.is_player and fmod(c.teaming_timer, 1.5) < 0.26:
					AudioManager.play_sfx("sfx_teaming_warn", -4.0)
		else:
			c.teaming_timer = maxf(0.0, c.teaming_timer - dt * 1.5)


func _apply_damage(c: Entity3D, dmg: float, attacker_id: int, show_flash: bool) -> void:
	if c.state == 2 or dmg <= 0.0:
		return
	if c.spawn_shield > 0.0:
		return # Spawn shield protects player during first 8 seconds!
	if attacker_id >= 0:
		c.last_attacker_id = attacker_id
	var actual := dmg
	if c.armor > 0.0 and c.state == 0:
		var absorb := minf(c.armor, actual * 0.45)
		c.armor -= absorb
		actual -= absorb
	c.hp -= actual
	if show_flash and not c.is_player:
		c.flinch_timer = 0.9
		if c.reaction_timer <= 0.0 and randf() < 0.45:
			c.burst_pause = maxf(c.burst_pause, 0.45)
	if show_flash and c.is_player:
		_flash_alpha = maxf(_flash_alpha, 0.34)
	if c.hp <= 0.0:
		c.hp = 0.0
		if c.state == 0:
			var has_mate := false
			for m in combatants:
				if m.team_id == c.team_id and m.id != c.id and m.state == 0:
					has_mate = true
					break
			if has_mate:
				c.state = 1
				c.knock_timer = GameConfig.KNOCK_BLEEDOUT_TIME
				c.revive_progress = 0.0
				AudioManager.play_sfx("sfx_knock", -4.0)
				_hud.add_kill_feed("%s KNOCKED! (10s to revive)" % c.display_name, GameConfig.TEAM_COLORS[c.team_id])
			else:
				_eliminate_combatant(c, attacker_id, "ELIMINATED")
		elif c.state == 1:
			_eliminate_combatant(c, attacker_id, "FINISHED")


func _eliminate_combatant(c: Entity3D, killer_id: int, reason: String) -> void:
	if c.state == 2:
		return
	c.state = 2
	c.hp = 0.0
	if is_instance_valid(c.node):
		c.node.visible = false
		c.node.collision_layer = 0
	var k := _get_combatant(killer_id)
	if k and k.team_id != c.team_id:
		k.kills += 1
		_hud.add_kill_feed("%s eliminated %s (+1)" % [k.display_name, c.display_name], GameConfig.TEAM_COLORS[k.team_id])
	else:
		_hud.add_kill_feed("%s %s" % [c.display_name, reason], Color(0.95, 0.45, 0.42))
	_spawn_loot("medkit", c.pos + Vector3(-0.7, 0.4, 0))
	_spawn_loot("ammo", c.pos + Vector3(0.7, 0.4, 0))
	var any_alive := false
	for m in combatants:
		if m.team_id == c.team_id and m.state == 0:
			any_alive = true
			break
	if not any_alive:
		for m in combatants:
			if m.team_id == c.team_id and m.state == 1:
				m.state = 2
				m.hp = 0.0
				if is_instance_valid(m.node):
					m.node.visible = false


func _check_win_conditions() -> void:
	var standings := get_team_standings()
	var alive_teams := 0
	for st in standings:
		if st["alive"] > 0:
			alive_teams += 1
	var done := false
	var reason := ""
	if alive_teams <= 1:
		done = true
		reason = "LAST TEAM STANDING!"
	elif match_elapsed >= GameConfig.MATCH_DURATION:
		done = true
		reason = "10:00 TIME UP — MOST KILLS WINS!"
	if not done:
		return
	match_over = true
	var win_tid: int = standings[0]["team_id"]
	var won := (win_tid == 0)
	AudioManager.stop_bgm()
	AudioManager.play_sfx("sfx_win" if won else "sfx_lose", -2.0)
	var lines: Array[String] = [reason, ""]
	for i in range(standings.size()):
		var s: Dictionary = standings[i]
		lines.append("#%d  TEAM %s  —  %d KILLS  (Alive: %d)" % [i + 1, GameConfig.TEAM_NAMES[s["team_id"]], s["score"], s["alive"]])
	_hud.show_match_over("VICTORY! TEAM %s" % GameConfig.TEAM_NAMES[win_tid] if won else "TEAM %s WINS!" % GameConfig.TEAM_NAMES[win_tid], GameConfig.TEAM_COLORS[win_tid], "\n".join(lines))


func get_team_standings() -> Array[Dictionary]:
	var arr: Array[Dictionary] = []
	for t in range(GameConfig.total_teams):
		var k := 0
		var zk := 0
		var al := 0
		for c in combatants:
			if c.team_id != t:
				continue
			k += c.kills
			zk += c.zombie_kills
			if c.state != 2:
				al += 1
		arr.append({"team_id": t, "kills": k, "zombie_kills": zk, "score": k + (zk / GameConfig.ZOMBIE_KILLS_PER_SCORE), "alive": al})
	arr.sort_custom(func(a, b):
		if a["score"] != b["score"]:
			return a["score"] > b["score"]
		return a["alive"] > b["alive"]
	)
	return arr


func _check_loot_pickup(c: Entity3D) -> void:
	for it in loot_items:
		if it["picked"]:
			continue
		if c.pos.distance_to(it["pos"]) <= 1.95:
			it["picked"] = true
			if is_instance_valid(it["mesh"]):
				it["mesh"].visible = false
			match it["kind"]:
				"food": c.food_count += 1
				"medkit": c.medkit_count += 1
				"antidote": c.antidote_count += 1
				"ammo": c.reserve_ammo += 30
				"vest": c.armor = minf(100.0, c.armor + 50.0)
				_: c.equip_weapon(it["kind"])
			if c.is_player:
				AudioManager.play_sfx("sfx_pickup", -4.0)
				_hud.add_kill_feed("PICKED UP %s" % String(it["kind"]).to_upper(), Color(0.95, 0.96, 0.65))


func _find_reviver(kn: Entity3D) -> Entity3D:
	for c in combatants:
		if c.state != 0 or c.team_id != kn.team_id or c.id == kn.id:
			continue
		if c.pos.distance_to(kn.pos) <= GameConfig.REVIVE_RANGE:
			if c.is_player:
				if hold_revive or Input.is_physical_key_pressed(KEY_E):
					return c
			elif c.revive_target_id == kn.id:
				return c
	return null


func can_player_revive() -> bool:
	if not player_entity or player_entity.state != 0:
		return false
	for c in combatants:
		if c.team_id == 0 and c.state == 1 and c.pos.distance_to(player_entity.pos) <= GameConfig.REVIVE_RANGE:
			return true
	return false


func get_camera_target() -> Entity3D:
	if player_entity and player_entity.state != 2:
		return player_entity
	return get_spectate_target()


func get_spectate_target() -> Entity3D:
	var mates: Array[Entity3D] = []
	for c in combatants:
		if c.team_id == 0 and c.state != 2:
			mates.append(c)
	if mates.is_empty():
		for c in combatants:
			if c.state != 2:
				mates.append(c)
	if mates.is_empty():
		return null
	spectate_idx = spectate_idx % mates.size()
	return mates[spectate_idx]


func _update_camera(dt: float) -> void:
	var t := get_camera_target()
	if t == null:
		return
	var shake := Vector3(randf_range(-shake_mag, shake_mag), randf_range(-shake_mag, shake_mag), 0)
	var target_fov := 36.0 if (t.is_player and t.ads and t.state == 0) else 68.0
	_cam.fov = lerpf(_cam.fov, target_fov, clampf(dt * 12.0, 0.0, 1.0))

	var is_local_fpp := (GameConfig.fpp_mode or t.ads) and t.is_player and t.state == 0
	if t.rig.has("head"):
		t.rig["head"].visible = not is_local_fpp
		t.rig["torso"].visible = not is_local_fpp

	var crouch_off := -0.45 if t.crouching else 0.0
	if is_local_fpp:
		_cam.global_position = t.pos + Vector3(0, 1.68 + crouch_off, 0) + shake * 0.2
		_cam.rotation = Vector3(t.pitch, t.yaw, 0)
	else:
		var pivot := t.pos + Vector3(0, (1.92 + crouch_off) if t.state == 0 else 1.25, 0)
		var basis := Basis.from_euler(Vector3(t.pitch, t.yaw, 0))
		var desired := pivot + basis * Vector3(0.68, 0.36, 4.6)
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(pivot, desired, 1)
		var res := space.intersect_ray(q)
		var final_pos := desired
		if not res.is_empty():
			var hit_p: Vector3 = res["position"]
			final_pos = hit_p + (pivot - hit_p).normalized() * 0.35
		_cam.global_position = final_pos + shake * 0.22
		_cam.rotation = Vector3(t.pitch, t.yaw, 0)


func _is_inside_shelter(p: Vector3) -> bool:
	var xz := Vector2(p.x, p.z)
	for sh in shelters:
		if sh["rect"].has_point(xz):
			return true
	return false


func get_nearest_shelter_pos(p: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var bd := 1e9
	for sh in shelters:
		var cp: Vector2 = sh["rect"].get_center()
		var v := Vector3(cp.x, 0.2, cp.y)
		var d := p.distance_to(v)
		if d < bd:
			bd = d
			best = v
	return best


func _get_combatant(cid: int) -> Entity3D:
	for c in combatants:
		if c.id == cid:
			return c
	return null


func _nearest_ally(c: Entity3D, include_k: bool) -> Entity3D:
	var best: Entity3D = null
	var bd := 1e9
	for o in combatants:
		if o.team_id != c.team_id or o.id == c.id or o.state == 2:
			continue
		if not include_k and o.state == 1:
			continue
		var d := c.pos.distance_to(o.pos)
		if d < bd:
			bd = d
			best = o
	return best


func _nearest_knocked_ally(c: Entity3D) -> Entity3D:
	var best: Entity3D = null
	var bd := 1e9
	for o in combatants:
		if o.team_id == c.team_id and o.id != c.id and o.state == 1:
			var d := c.pos.distance_to(o.pos)
			if d < bd:
				bd = d
				best = o
	return best


func _nearest_visible_enemy(c: Entity3D, max_d: float, eye: Vector3) -> Entity3D:
	var best: Entity3D = null
	var bd := max_d
	for o in combatants:
		if o.team_id == c.team_id or o.state == 2:
			continue
		var d := c.pos.distance_to(o.pos)
		if d < bd and _has_los(eye, o.pos + Vector3(0, 1.15, 0)):
			bd = d
			best = o
	return best


func _nearest_zombie(c: Entity3D, max_d: float) -> Zombie3D:
	var best: Zombie3D = null
	var bd := max_d
	for z in zombies:
		if not z.alive:
			continue
		var d := c.pos.distance_to(z.pos)
		if d < bd:
			bd = d
			best = z
	return best


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_R: _on_player_reload()
			KEY_SPACE: _on_player_jump()
			KEY_C:
				if player_entity and player_entity.state == 0:
					player_entity.crouching = not player_entity.crouching
			KEY_Q:
				if player_entity and player_entity.state == 0:
					player_entity.ads = not player_entity.ads
			KEY_1: _on_player_medkit()
			KEY_2: _on_player_food()
			KEY_3: _on_player_antidote()
			KEY_V: GameConfig.fpp_mode = not GameConfig.fpp_mode
			KEY_ESCAPE: _toggle_pause()


func _on_player_reload() -> void:
	if player_entity and player_entity.start_reload():
		AudioManager.play_sfx("sfx_reload", -3.0)


func _on_player_jump() -> void:
	if player_entity and player_entity.state == 0 and player_entity.node.is_on_floor():
		player_entity.crouching = false
		player_entity.node.velocity.y = 7.4


func _on_player_medkit() -> void:
	if player_entity and player_entity.use_medkit():
		AudioManager.play_sfx("sfx_heal", -2.0)


func _on_player_food() -> void:
	if player_entity and player_entity.use_food():
		AudioManager.play_sfx("sfx_eat", -2.0)


func _on_player_antidote() -> void:
	if player_entity and player_entity.use_antidote():
		AudioManager.play_sfx("sfx_antidote", -1.0)
		_hud.add_kill_feed("INFECTION CURED!", Color(0.38, 1.0, 0.94))


func _toggle_pause() -> void:
	if match_over:
		return
	paused = not paused
	_hud.set_paused(paused)
