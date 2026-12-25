extends Node2D
## Main match controller & single-pass lightweight 2D renderer for DEAD COVER.
## Engineered to run smoothly on 1 GB RAM Android phones!

const BULLET_POOL_SIZE: int = 80
const BOMB_POOL_SIZE: int = 16
const POPUP_POOL_SIZE: int = 24

# Map data
var shelters: Array[Dictionary] = []
var walls: Array[Rect2] = []
var props: Array[Dictionary] = []
var roads: Array[Rect2] = []
var spawn_anchors: Array[Vector2] = []
var loot_spawns: Array[Vector2] = []

# Entities
var combatants: Array[Combatant] = []
var zombies: Array[Zombie] = []
var loot_items: Array[LootItem] = []
var bullets: Array[Projectile] = []
var bombs: Array[BombStrike] = []
var popups: Array[Dictionary] = [] # floating hit/headshot/loot texts

var player_entity: Combatant = null
var spectate_idx: int = 0

# Match timers & phase
var match_elapsed: float = 0.0
var last_phase: int = GameConfig.TimePhase.DAY
var match_over: bool = false
var paused: bool = false
var zombie_spawn_timer: float = 6.0
var bomb_spawn_timer: float = 0.6
var anti_team_tick: float = 0.0
var next_zombie_id: int = 1
var bomb_rng := RandomNumberGenerator.new()

# Camera & screen shake
var cam_pos: Vector2 = Vector2(1600, 1600)
var shake_mag: float = 0.0
var player_hold_revive: bool = false

# Child nodes
var _hud: Control
var _loot_layer: Node2D
var _canvas_layer: CanvasLayer
var _dark_tint: ColorRect
var _red_flash: ColorRect
var _flash_alpha: float = 0.0


func _ready() -> void:
	bomb_rng.randomize()
	var map := WorldData.build_map()
	shelters = map["shelters"]
	walls = map["walls"]
	props = map["props"]
	roads = map["roads"]
	spawn_anchors = map["spawn_anchors"]
	loot_spawns = map["loot_spawns"]

	# Initialize object pools (zero runtime alloc!)
	for i in range(BULLET_POOL_SIZE):
		bullets.append(Projectile.new())
	for i in range(BOMB_POOL_SIZE):
		bombs.append(BombStrike.new())

	_loot_layer = Node2D.new()
	add_child(_loot_layer)

	# Build UI & atmospheric screen tint layer
	_canvas_layer = CanvasLayer.new()
	add_child(_canvas_layer)

	_dark_tint = ColorRect.new()
	_dark_tint.color = Color(0, 0, 0, 0)
	_dark_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas_layer.add_child(_dark_tint)

	_red_flash = ColorRect.new()
	_red_flash.color = Color(0.95, 0.12, 0.10, 0)
	_red_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_red_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas_layer.add_child(_red_flash)

	_hud = load("res://scripts/hud.gd").new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.game_ref = self
	_canvas_layer.add_child(_hud)
	_hud.action_reload.connect(_on_player_reload)
	_hud.action_medkit.connect(_on_player_medkit)
	_hud.action_food.connect(_on_player_food)
	_hud.action_antidote.connect(_on_player_antidote)
	_hud.action_revive_changed.connect(func(h: bool): player_hold_revive = h)
	_hud.action_next_spectate.connect(_on_next_spectate)
	_hud.action_pause.connect(_toggle_pause)
	_hud.action_restart.connect(func():
		AudioManager.play_sfx("sfx_click")
		get_tree().reload_current_scene()
	)
	_hud.action_menu.connect(func():
		AudioManager.play_sfx("sfx_click")
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
	)

	_spawn_teams()
	_spawn_initial_loot()
	AudioManager.play_bgm("bgm_day")
	_hud.add_kill_feed("LOOT GUNS, FOOD & ANTIDOTE! WATCH FOR DUSK!", Color(1.0, 0.88, 0.45))


func _spawn_teams() -> void:
	combatants.clear()
	var next_id := 1
	for t in range(GameConfig.total_teams):
		var anchor: Vector2 = spawn_anchors[t % spawn_anchors.size()]
		var count := GameConfig.max_team_size
		if t == 0 and not GameConfig.add_bot_teammates:
			count = 1 # Pure Solo!
		for m in range(count):
			var offset := Vector2(cos(m * 1.57) * 44.0, sin(m * 1.57) * 44.0)
			var c := Combatant.new()
			var is_pl := (t == 0 and m == 0)
			var nm := GameConfig.player_name if is_pl else ("%s-%d" % [GameConfig.TEAM_NAMES[t], m + 1])
			c.init_entity(next_id, t, nm, _resolve_walls(anchor + offset, 17.0), is_pl)
			next_id += 1
			combatants.append(c)
			if is_pl:
				player_entity = c
				cam_pos = c.pos


func _spawn_initial_loot() -> void:
	var table: Array[String] = ["food", "food", "medkit", "antidote", "ammo", "ammo", "smg", "shotgun", "rifle", "vest"]
	for i in range(loot_spawns.size()):
		var kind := table[(i + bomb_rng.randi_range(0, 3)) % table.size()]
		_spawn_loot(kind, loot_spawns[i])
	# Guarantee food, medkit, antidote near Team 0 spawn so onboarding feels great
	if player_entity:
		_spawn_loot("food", player_entity.pos + Vector2(68, 22))
		_spawn_loot("smg", player_entity.pos + Vector2(-62, 34))
		_spawn_loot("antidote", player_entity.pos + Vector2(36, -68))


func _spawn_loot(kind: String, pos: Vector2) -> void:
	var item := LootItem.new()
	item.setup(kind, pos)
	loot_items.append(item)


func _process(delta: float) -> void:
	if paused:
		return
	var dt := minf(delta, 0.05)

	if not match_over:
		match_elapsed += dt
		_update_phase_audio_and_events(dt)
		_update_combatants(dt)
		_update_zombies(dt)
		_update_bullets(dt)
		_update_bombs(dt)
		anti_team_tick += dt
		if anti_team_tick >= 0.25:
			_check_anti_teaming(anti_team_tick)
			anti_team_tick = 0.0
		_check_win_conditions()

	# Smoothly update roof fade based on camera target
	var target := get_camera_target()
	var tpos := target.pos if target else cam_pos
	for sh in shelters:
		var inside: bool = sh["rect"].has_point(tpos)
		var goal := 0.14 if inside else 1.0
		sh["fade"] = lerpf(sh["fade"], goal, dt * 8.0)

	# Update floating popups
	for i in range(popups.size() - 1, -1, -1):
		popups[i]["t"] -= dt
		popups[i]["pos"].y -= 28.0 * dt
		if popups[i]["t"] <= 0.0:
			popups.remove_at(i)

	# Camera follow + shake
	if target:
		cam_pos = cam_pos.lerp(target.pos, dt * 8.5)
	shake_mag = maxf(0.0, shake_mag - dt * 26.0)
	_flash_alpha = maxf(0.0, _flash_alpha - dt * 2.4)
	_red_flash.color = Color(0.95, 0.12, 0.10, _flash_alpha)

	# Apply world transform centered on viewport
	var vp := get_viewport_rect().size
	var shake := Vector2(randf_range(-shake_mag, shake_mag), randf_range(-shake_mag, shake_mag))
	var world_offset := vp * 0.5 - cam_pos + shake
	position = world_offset
	queue_redraw()


func _update_phase_audio_and_events(dt: float) -> void:
	var info := GameConfig.get_phase_info(match_elapsed)
	var ph: int = info["phase"]
	if ph != last_phase:
		last_phase = ph
		match ph:
			GameConfig.TimePhase.DUSK:
				AudioManager.play_sfx("sfx_siren", -2.0)
				_hud.add_kill_feed("SHAAM WARNING! BOMBING IN 30 SEC — FIND ROOF!", Color(1.0, 0.62, 0.22))
			GameConfig.TimePhase.NIGHT:
				AudioManager.play_bgm("bgm_night")
				_hud.add_kill_feed("NIGHT BOMBING STARTED! HIDE UNDER COVER!", Color(1.0, 0.28, 0.28))
				bomb_spawn_timer = 0.25
			GameConfig.TimePhase.DAWN:
				AudioManager.play_bgm("bgm_day")
				_hud.add_kill_feed("BHOR (DAWN) — BOMBING STOPPED!", Color(0.55, 0.85, 1.0))
			GameConfig.TimePhase.DAY:
				_hud.add_kill_feed("DAY 2 BEGINS! MOST KILLS WINS AT 10:00!", Color(0.56, 1.0, 0.62))

	# Update atmospheric screen tint (ultra-cheap ColorRect overlay!)
	match ph:
		GameConfig.TimePhase.DAY:
			_dark_tint.color = _dark_tint.color.lerp(Color(0, 0, 0, 0.0), dt * 2.0)
		GameConfig.TimePhase.DUSK:
			_dark_tint.color = _dark_tint.color.lerp(Color(0.55, 0.22, 0.04, 0.24), dt * 2.0)
		GameConfig.TimePhase.NIGHT:
			_dark_tint.color = _dark_tint.color.lerp(Color(0.03, 0.05, 0.14, 0.56), dt * 2.2)
		GameConfig.TimePhase.DAWN:
			_dark_tint.color = _dark_tint.color.lerp(Color(0.45, 0.34, 0.24, 0.18), dt * 1.8)

	# Random bomb-proof zombies can spawn ANY TIME (even during fights & night bombing!)
	zombie_spawn_timer -= dt
	if zombie_spawn_timer <= 0.0:
		zombie_spawn_timer = randf_range(GameConfig.ZOMBIE_SPAWN_MIN, GameConfig.ZOMBIE_SPAWN_MAX)
		if ph == GameConfig.TimePhase.NIGHT:
			zombie_spawn_timer *= 0.65
		_spawn_random_zombie()

	# Bombing runs ONLY during the 1:00 Night window!
	if ph == GameConfig.TimePhase.NIGHT:
		bomb_spawn_timer -= dt
		if bomb_spawn_timer <= 0.0:
			bomb_spawn_timer = 0.62 if GameConfig.low_fx_mode else 0.45
			_trigger_bomb_strike()


func _spawn_random_zombie() -> void:
	var alive_count := 0
	for z in zombies:
		if z.alive:
			alive_count += 1
	if alive_count >= GameConfig.MAX_ZOMBIES:
		return
	var target := get_camera_target()
	var center := target.pos if target else Vector2(1600, 1600)
	var ang := randf() * TAU
	var dist := randf_range(340.0, 740.0)
	var p := (center + Vector2(cos(ang), sin(ang)) * dist).clamp(Vector2(100, 100), GameConfig.MAP_SIZE - Vector2(100, 100))
	p = _resolve_walls(p, 18.0)

	var z := Zombie.new()
	z.spawn(next_zombie_id, p)
	next_zombie_id += 1
	zombies.append(z)
	AudioManager.play_sfx_2d("sfx_zombie_groan", p, cam_pos, 780.0, -4.0, randf_range(0.88, 1.12))


func _trigger_bomb_strike() -> void:
	var alive_list: Array[Combatant] = []
	for c in combatants:
		if c.state != Combatant.LifeState.DEAD:
			alive_list.append(c)
	var pos := Vector2(randf_range(200, 3000), randf_range(200, 3000))
	if not alive_list.is_empty() and randf() < 0.72:
		var pick := alive_list[bomb_rng.randi() % alive_list.size()]
		pos = pick.pos + Vector2(randf_range(-210, 210), randf_range(-210, 210))
	pos = pos.clamp(Vector2(120, 120), GameConfig.MAP_SIZE - Vector2(120, 120))
	for b in bombs:
		if not b.active:
			b.spawn(pos, 130.0, 1.45)
			return


func _update_combatants(dt: float) -> void:
	for c in combatants:
		if c.state == Combatant.LifeState.DEAD:
			continue
		c.fire_cd = maxf(0.0, c.fire_cd - dt)
		c.muzzle_flash = maxf(0.0, c.muzzle_flash - dt)
		c.hit_flash = maxf(0.0, c.hit_flash - dt)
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

		# Hunger & Infection survival drains (while alive)
		if c.state == Combatant.LifeState.ALIVE:
			c.hunger = maxf(0.0, c.hunger - GameConfig.HUNGER_DRAIN_PER_SEC * dt)
			if c.hunger <= 0.0:
				_apply_damage(c, GameConfig.STARVE_HP_DRAIN * dt, -1, -1, false)
			if c.infected:
				c.infection_tick += dt
				_apply_damage(c, GameConfig.INFECTION_HP_DRAIN * dt, -1, -1, false)
			if c.teaming_draining:
				_apply_damage(c, GameConfig.TEAMING_HP_DRAIN * dt, -1, -1, false)

		# Input (player vs bot)
		if c.is_player:
			_drive_player(c, dt)
		else:
			_drive_bot(c, dt)

		# Move with circle-vs-AABB wall collision
		var sp := c.speed
		if c.state == Combatant.LifeState.KNOCKED:
			sp = 42.0
		elif c.hunger < 15.0:
			sp *= 0.80
		if c.move_dir.length_squared() > 0.01:
			var np := (c.pos + c.move_dir.normalized() * sp * dt).clamp(Vector2(24, 24), GameConfig.MAP_SIZE - Vector2(24, 24))
			c.pos = _resolve_walls(np, c.radius)
			c.walk_phase += dt * 10.0

		# Auto-pickup loot nearby when alive
		if c.state == Combatant.LifeState.ALIVE:
			_check_loot_pickup(c)

	# Process Knock & Revive exact rules (touch pauses 10s bar!)
	for c in combatants:
		if c.state != Combatant.LifeState.KNOCKED:
			continue
		var reviver: Combatant = _find_active_reviver(c)
		if reviver != null:
			# PAUSE 10s bleed-out bar exactly where it is!
			c.being_revived = true
			c.revive_progress += dt
			if c.revive_progress >= GameConfig.REVIVE_DURATION:
				c.state = Combatant.LifeState.ALIVE
				c.hp = GameConfig.REVIVE_HP_AFTER # Low HP! Must heal/eat immediately!
				c.knock_timer = GameConfig.KNOCK_BLEEDOUT_TIME
				c.revive_progress = 0.0
				c.being_revived = false
				AudioManager.play_sfx_2d("sfx_revive", c.pos, cam_pos)
				_add_popup(c.pos + Vector2(0, -30), "REVIVED! LOW HP!", Color(0.38, 1.0, 0.56))
				_hud.add_kill_feed("%s revived %s!" % [reviver.display_name, c.display_name], Color(0.45, 1.0, 0.62))
		else:
			# Resume decreasing bleed-out timer from exact paused spot!
			c.being_revived = false
			c.revive_progress = maxf(0.0, c.revive_progress - dt * 0.4)
			c.knock_timer -= dt
			if c.knock_timer <= 0.0:
				_eliminate_combatant(c, c.last_attacker_id, c.last_attacker_team, "BLED OUT")


func _drive_player(c: Combatant, _dt: float) -> void:
	if c.state == Combatant.LifeState.DEAD:
		return
	var kb_move := Vector2(
		Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
		Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
	)
	if Input.is_physical_key_pressed(KEY_D): kb_move.x += 1.0
	if Input.is_physical_key_pressed(KEY_A): kb_move.x -= 1.0
	if Input.is_physical_key_pressed(KEY_S): kb_move.y += 1.0
	if Input.is_physical_key_pressed(KEY_W): kb_move.y -= 1.0

	c.move_dir = _hud.move_vec if _hud.move_vec.length() > 0.08 else kb_move.limit_length(1.0)
	if c.state != Combatant.LifeState.ALIVE:
		return

	# Aim & fire: right touch joystick OR desktop mouse
	var want_fire := false
	if _hud.aim_active and _hud.aim_vec.length() > 0.1:
		c.aim_dir = _hud.aim_vec
		want_fire = true
	elif Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _hud._left_touch_id == -1:
		var mpos := get_local_mouse_position()
		var d := mpos - c.pos
		if d.length() > 10.0:
			c.aim_dir = d.normalized()
		want_fire = true
	elif c.move_dir.length() > 0.1:
		c.aim_dir = c.move_dir.normalized()

	if want_fire:
		_try_fire(c)


func _drive_bot(c: Combatant, dt: float) -> void:
	if c.state == Combatant.LifeState.KNOCKED:
		# Crawl toward nearest alive teammate
		var ally := _nearest_ally(c, false)
		c.move_dir = (ally.pos - c.pos).normalized() if ally else Vector2.ZERO
		return

	c.ai_timer -= dt
	if c.ai_timer <= 0.0:
		c.ai_timer = 0.22 + randf() * 0.14
		# Use survival items smartly
		if c.infected and c.antidote_count > 0:
			c.use_antidote()
		if c.hp < c.max_hp * 0.55 and c.medkit_count > 0:
			c.use_medkit()
		if c.hunger < 45.0 and c.food_count > 0:
			c.use_food()
		if c.mag_ammo == 0:
			c.start_reload()

		var info := GameConfig.get_phase_info(match_elapsed)
		var need_shelter: bool = (info["phase"] == GameConfig.TimePhase.DUSK or info["phase"] == GameConfig.TimePhase.NIGHT)

		# Priority 1: revive nearby knocked teammate if safe
		var knocked_ally := _nearest_knocked_ally(c)
		if knocked_ally != null and knocked_ally.pos.distance_to(c.pos) < 340.0:
			var d := knocked_ally.pos - c.pos
			c.move_dir = d.normalized() if d.length() > 42.0 else Vector2.ZERO
			c.revive_target_id = knocked_ally.id
			c.ai_fire_want = false
			return
		c.revive_target_id = -1

		# Priority 2: seek shelter during Dusk / Night Bombing
		if need_shelter and not c.inside_shelter:
			var sp := get_nearest_shelter_pos(c.pos)
			c.move_dir = (sp - c.pos).normalized()
			c.ai_wander_target = sp
		else:
			# Priority 3: fight nearest enemy or zombie head!
			var enemy := _nearest_enemy(c, 580.0)
			var zomb := _nearest_zombie(c, 360.0)
			c.ai_fire_want = false
			if zomb != null and (enemy == null or zomb.pos.distance_to(c.pos) < 200.0):
				var aim_p := zomb.get_head_pos()
				var d := aim_p - c.pos
				c.aim_dir = d.normalized().rotated(randf_range(-c.aim_err, c.aim_err))
				c.ai_fire_want = true
				c.move_dir = -d.normalized() if d.length() < 110.0 else Vector2.ZERO
			elif enemy != null:
				var d := enemy.pos - c.pos
				c.aim_dir = d.normalized().rotated(randf_range(-c.aim_err, c.aim_err))
				c.ai_fire_want = _has_line_of_sight(c.pos, enemy.pos)
				if not need_shelter:
					if d.length() > 240.0:
						c.move_dir = d.normalized()
					elif d.length() < 115.0:
						c.move_dir = -d.normalized()
					else:
						c.move_dir = Vector2(-d.y, d.x).normalized() * (1.0 if (c.id % 2 == 0) else -1.0)
				else:
					c.move_dir = Vector2.ZERO
			else:
				# Grab nearby loot or patrol map
				var loot := _nearest_loot(c.pos, 260.0)
				if loot != null and not need_shelter:
					c.move_dir = (loot.position - c.pos).normalized()
				elif c.pos.distance_to(c.ai_wander_target) < 60.0:
					c.ai_wander_target = Vector2(randf_range(260, 2940), randf_range(260, 2940))
				else:
					c.move_dir = (c.ai_wander_target - c.pos).normalized()
				if c.move_dir.length() > 0.1:
					c.aim_dir = c.move_dir.normalized()

	if c.ai_fire_want:
		_try_fire(c)


func _try_fire(c: Combatant) -> void:
	if c.fire_cd > 0.0 or c.reload_timer > 0.0:
		return
	if c.mag_ammo <= 0:
		c.start_reload()
		if c.is_player:
			AudioManager.play_sfx("sfx_reload", -4.0)
		return
	var w := c.get_weapon()
	c.mag_ammo -= 1
	c.fire_cd = w["fire_rate"]
	c.muzzle_flash = 0.06
	c.last_fight_time = match_elapsed
	c.teaming_timer = 0.0
	c.teaming_draining = false

	var pellets := int(w["pellets"])
	var muzzle := c.pos + c.aim_dir * 22.0
	for p_i in range(pellets):
		var spread := randf_range(-float(w["spread"]), float(w["spread"]))
		var dir := c.aim_dir.rotated(spread)
		_spawn_bullet(muzzle, dir, float(w["speed"]), float(w["dmg"]) * c.dmg_mult, float(w["range"]), c.id, c.team_id, w["color"])

	AudioManager.play_sfx_2d(w["sfx"], c.pos, cam_pos, 860.0, -3.0, randf_range(0.95, 1.06))
	if c.is_player:
		shake_mag = maxf(shake_mag, 3.0 if pellets > 1 else 1.6)
	if c.mag_ammo == 0 and c.reserve_ammo > 0:
		c.start_reload()
		if c.is_player:
			AudioManager.play_sfx("sfx_reload", -4.0)


func _spawn_bullet(pos: Vector2, dir: Vector2, speed: float, dmg: float, max_r: float, owner_id: int, team_id: int, col: Color) -> void:
	for b in bullets:
		if not b.active:
			b.spawn(pos, dir, speed, dmg, max_r, owner_id, team_id, col)
			return


func _update_bullets(dt: float) -> void:
	for b in bullets:
		if not b.active:
			continue
		b.prev_pos = b.pos
		var step := b.vel * dt
		b.pos += step
		b.range_left -= step.length()
		if b.range_left <= 0.0 or b.pos.x < 0 or b.pos.y < 0 or b.pos.x > GameConfig.MAP_SIZE.x or b.pos.y > GameConfig.MAP_SIZE.y:
			b.active = false
			continue

		# Wall hit
		var wall_hit := false
		for w in walls:
			if w.has_point(b.pos):
				wall_hit = true
				break
		if wall_hit:
			b.active = false
			continue

		# Check Zombies FIRST (HEADSHOT-ONLY mechanic!)
		var z_hit := false
		for z in zombies:
			if not z.alive:
				continue
			if b.pos.distance_to(z.get_head_pos()) <= z.head_radius + 1.5:
				# HEADSHOT! Kills/damages zombie!
				z.hp -= b.dmg * 1.45
				z.hit_flash = 0.14
				b.active = false
				z_hit = true
				AudioManager.play_sfx_2d("sfx_headshot", z.pos, cam_pos, 720.0, -2.0)
				_add_popup(z.get_head_pos() + Vector2(0, -14), "HEADSHOT!", Color(1.0, 0.90, 0.25))
				if z.hp <= 0.0:
					_kill_zombie(z, b.owner_id, b.team_id)
				break
			elif b.pos.distance_to(z.pos) <= z.body_radius:
				# Body shot bounces off with zero damage!
				z.body_ping_flash = 0.14
				b.active = false
				z_hit = true
				AudioManager.play_sfx_2d("sfx_body_ping", z.pos, cam_pos, 520.0, -5.0)
				_add_popup(z.pos + Vector2(0, -26), "HEAD ONLY!", Color(0.82, 0.86, 0.90))
				break
		if z_hit:
			continue

		# Check enemy combatants
		for c in combatants:
			if c.state == Combatant.LifeState.DEAD or c.team_id == b.team_id:
				continue
			if b.pos.distance_to(c.pos) <= c.radius + 4.0:
				b.active = false
				_apply_damage(c, b.dmg, b.owner_id, b.team_id, true)
				AudioManager.play_sfx_2d("sfx_hit", c.pos, cam_pos, 600.0, -4.0)
				# Reset anti-teaming timers on real combat!
				var attacker := _get_combatant(b.owner_id)
				if attacker:
					attacker.last_fight_time = match_elapsed
					attacker.teaming_draining = false
				c.last_fight_time = match_elapsed
				c.teaming_draining = false
				break


func _update_zombies(dt: float) -> void:
	for z in zombies:
		if not z.alive:
			continue
		z.attack_cd = maxf(0.0, z.attack_cd - dt)
		z.claw_anim = maxf(0.0, z.claw_anim - dt)
		z.hit_flash = maxf(0.0, z.hit_flash - dt)
		z.body_ping_flash = maxf(0.0, z.body_ping_flash - dt)
		z.groan_cd -= dt
		if z.groan_cd <= 0.0:
			z.groan_cd = randf_range(5.0, 9.0)
			AudioManager.play_sfx_2d("sfx_zombie_groan", z.pos, cam_pos, 520.0, -10.0, randf_range(0.85, 1.15))

		# Find nearest living/knocked player or bot (zombies rush into shelters too!)
		var best: Combatant = null
		var best_d := 640.0
		for c in combatants:
			if c.state == Combatant.LifeState.DEAD:
				continue
			var d := z.pos.distance_to(c.pos)
			if d < best_d:
				best_d = d
				best = c
		if best:
			var dv := best.pos - z.pos
			z.face_dir = dv.normalized()
			if best_d > 34.0:
				z.pos = _resolve_walls((z.pos + z.face_dir * z.speed * dt).clamp(Vector2(24, 24), GameConfig.MAP_SIZE - Vector2(24, 24)), z.body_radius)
				z.walk_phase += dt * 8.0
			elif z.attack_cd <= 0.0:
				# ZOMBIE CLAW SCRATCH (PUNJA) -> DAMAGE + INFECTION!
				z.attack_cd = 1.15
				z.claw_anim = 0.25
				var was_inf := best.infected
				best.infected = true
				_apply_damage(best, GameConfig.ZOMBIE_SCRATCH_DMG, -1, -1, true)
				AudioManager.play_sfx_2d("sfx_zombie_claw", best.pos, cam_pos, 640.0, -2.0)
				if not was_inf and best.is_player:
					_add_popup(best.pos + Vector2(0, -34), "INFECTED! FIND ANTIDOTE!", Color(0.42, 1.0, 0.36))
					_hud.add_kill_feed("ZOMBIE SCRATCHED YOU! USE ANTIDOTE!", Color(0.45, 1.0, 0.35))


func _kill_zombie(z: Zombie, killer_id: int, killer_team: int) -> void:
	z.alive = false
	var killer := _get_combatant(killer_id)
	if killer:
		killer.zombie_kills += 1
		if killer.zombie_kills % GameConfig.ZOMBIE_KILLS_PER_SCORE == 0:
			_hud.add_kill_feed("%s: 2 ZOMBIES = +1 KILL!" % killer.display_name, Color(0.55, 1.0, 0.45))
	elif killer_team >= 0:
		pass

	# Drop loot (high chance of ANTIDOTE as requested!)
	var r := randf()
	var drop := "antidote"
	if r < 0.42:
		drop = "antidote"
	elif r < 0.62:
		drop = "medkit"
	elif r < 0.78:
		drop = "food"
	elif r < 0.90:
		drop = "ammo"
	else:
		drop = "rifle"
	_spawn_loot(drop, z.pos)
	_add_popup(z.pos, "+LOOT: %s" % drop.to_upper(), Color(0.45, 0.98, 0.92))


func _update_bombs(dt: float) -> void:
	for b in bombs:
		if not b.active:
			continue
		if not b.exploded:
			b.fuse -= dt
			if not b.whistled and b.fuse <= 1.05:
				b.whistled = true
				AudioManager.play_sfx_2d("sfx_bomb_whistle", b.pos, cam_pos, 900.0, -6.0)
			if b.fuse <= 0.0:
				b.exploded = true
				b.blast_timer = 0.45
				var target := get_camera_target()
				var muffled: bool = (target != null and target.inside_shelter)
				AudioManager.play_sfx_2d("sfx_boom_muffled" if muffled else "sfx_boom", b.pos, cam_pos, 1100.0, -1.0, randf_range(0.92, 1.08))
				if b.pos.distance_to(cam_pos) < 580.0:
					shake_mag = maxf(shake_mag, 5.0 if muffled else 10.5)
				# Apply damage ONLY to combatants NOT under a roof/shelter!
				# ZOMBIES ARE 100% IMMUNE TO BOMBS!
				for c in combatants:
					if c.state == Combatant.LifeState.DEAD or c.inside_shelter:
						continue
					var d := c.pos.distance_to(b.pos)
					if d <= b.radius:
						var falloff := 1.0 - (d / b.radius) * 0.45
						_apply_damage(c, 58.0 * falloff, -1, -1, true)
		else:
			b.blast_timer -= dt
			if b.blast_timer <= 0.0:
				b.active = false


func _check_anti_teaming(dt: float) -> void:
	if not GameConfig.anti_team_enabled:
		for c in combatants:
			c.teaming_draining = false
		return
	for c in combatants:
		c.teaming_draining = false
		if c.state != Combatant.LifeState.ALIVE:
			c.teaming_timer = 0.0
			continue
		var near_non_fighting_enemy := false
		for other in combatants:
			if other.state != Combatant.LifeState.ALIVE or other.team_id == c.team_id:
				continue
			if c.pos.distance_to(other.pos) <= GameConfig.TEAMING_DIST:
				var recent_fight := (match_elapsed - c.last_fight_time < GameConfig.TEAMING_FIGHT_RESET_SEC) or (match_elapsed - other.last_fight_time < GameConfig.TEAMING_FIGHT_RESET_SEC)
				if not recent_fight:
					near_non_fighting_enemy = true
					break
		if near_non_fighting_enemy:
			c.teaming_timer += dt
			if c.teaming_timer >= GameConfig.TEAMING_GRACE_SEC:
				c.teaming_draining = true
				if c.is_player and fmod(c.teaming_timer, 1.5) < 0.26:
					AudioManager.play_sfx("sfx_teaming_warn", -4.0)
		else:
			c.teaming_timer = maxf(0.0, c.teaming_timer - dt * 1.5)


func _apply_damage(c: Combatant, dmg: float, attacker_id: int, attacker_team: int, show_flash: bool) -> void:
	if c.state == Combatant.LifeState.DEAD or dmg <= 0.0:
		return
	if attacker_id >= 0:
		c.last_attacker_id = attacker_id
		c.last_attacker_team = attacker_team
	var actual := dmg
	if c.armor > 0.0 and c.state == Combatant.LifeState.ALIVE:
		var absorb := minf(c.armor, actual * 0.45)
		c.armor -= absorb
		actual -= absorb
	c.hp -= actual
	if show_flash:
		c.hit_flash = 0.12
		if c.is_player:
			_flash_alpha = maxf(_flash_alpha, 0.34)
	if c.hp <= 0.0:
		c.hp = 0.0
		if c.state == Combatant.LifeState.ALIVE:
			# Check if at least 1 other teammate is alive to potentially revive
			var has_alive_mate := false
			for m in combatants:
				if m.team_id == c.team_id and m.id != c.id and m.state == Combatant.LifeState.ALIVE:
					has_alive_mate = true
					break
			if has_alive_mate:
				c.state = Combatant.LifeState.KNOCKED
				c.knock_timer = GameConfig.KNOCK_BLEEDOUT_TIME
				c.revive_progress = 0.0
				AudioManager.play_sfx_2d("sfx_knock", c.pos, cam_pos)
				_hud.add_kill_feed("%s KNOCKED! (10s to revive)" % c.display_name, GameConfig.TEAM_COLORS[c.team_id])
			else:
				_eliminate_combatant(c, attacker_id, attacker_team, "ELIMINATED")
		elif c.state == Combatant.LifeState.KNOCKED:
			_eliminate_combatant(c, attacker_id, attacker_team, "FINISHED")


func _eliminate_combatant(c: Combatant, killer_id: int, _killer_team: int, reason: String) -> void:
	if c.state == Combatant.LifeState.DEAD:
		return
	c.state = Combatant.LifeState.DEAD
	c.hp = 0.0
	var killer := _get_combatant(killer_id)
	if killer and killer.team_id != c.team_id:
		killer.kills += 1
		_hud.add_kill_feed("%s eliminated %s (+1)" % [killer.display_name, c.display_name], GameConfig.TEAM_COLORS[killer.team_id])
	else:
		_hud.add_kill_feed("%s %s" % [c.display_name, reason], Color(0.95, 0.45, 0.42))
	# Drop loot pack
	_spawn_loot("medkit", c.pos + Vector2(-14, 0))
	_spawn_loot("ammo", c.pos + Vector2(14, 0))
	if c.infected:
		_spawn_loot("antidote", c.pos + Vector2(0, 14))
	# If this was the last ALIVE member of the team, eliminate any KNOCKED teammates too!
	var any_alive := false
	for m in combatants:
		if m.team_id == c.team_id and m.state == Combatant.LifeState.ALIVE:
			any_alive = true
			break
	if not any_alive:
		for m in combatants:
			if m.team_id == c.team_id and m.state == Combatant.LifeState.KNOCKED:
				m.state = Combatant.LifeState.DEAD
				m.hp = 0.0


func _check_win_conditions() -> void:
	var standings := get_team_standings()
	var alive_teams: Array[Dictionary] = []
	for st in standings:
		if st["alive"] > 0:
			alive_teams.append(st)

	var done := false
	var reason := ""
	if alive_teams.size() <= 1:
		done = true
		reason = "LAST TEAM STANDING!"
	elif match_elapsed >= GameConfig.MATCH_DURATION:
		done = true
		reason = "10:00 TIME UP — MOST KILLS WINS!"

	if not done:
		return
	match_over = true
	var winner: Dictionary = standings[0]
	var win_tid: int = winner["team_id"]
	var won := (win_tid == 0)
	AudioManager.stop_bgm()
	AudioManager.play_sfx("sfx_win" if won else "sfx_lose", -2.0)

	var lines: Array[String] = [reason, ""]
	for i in range(standings.size()):
		var s: Dictionary = standings[i]
		lines.append("#%d  TEAM %s  —  %d KILLS  (Alive: %d)" % [i + 1, GameConfig.TEAM_NAMES[s["team_id"]], s["score"], s["alive"]])
	var title := "VICTORY! TEAM %s" % GameConfig.TEAM_NAMES[win_tid] if won else "TEAM %s WINS!" % GameConfig.TEAM_NAMES[win_tid]
	_hud.show_match_over(title, GameConfig.TEAM_COLORS[win_tid], "\n".join(lines))


func get_team_standings() -> Array[Dictionary]:
	var arr: Array[Dictionary] = []
	for t in range(GameConfig.total_teams):
		var k := 0
		var zk := 0
		var alive := 0
		for c in combatants:
			if c.team_id != t:
				continue
			k += c.kills
			zk += c.zombie_kills
			if c.state != Combatant.LifeState.DEAD:
				alive += 1
		var total_score := k + (zk / GameConfig.ZOMBIE_KILLS_PER_SCORE)
		arr.append({"team_id": t, "kills": k, "zombie_kills": zk, "score": total_score, "alive": alive})
	arr.sort_custom(func(a, b):
		if a["score"] != b["score"]:
			return a["score"] > b["score"]
		return a["alive"] > b["alive"]
	)
	return arr


func _check_loot_pickup(c: Combatant) -> void:
	for item in loot_items:
		if item.picked:
			continue
		if c.pos.distance_to(item.position) <= 30.0:
			item.picked = true
			match item.kind:
				"food": c.food_count += 1
				"medkit": c.medkit_count += 1
				"antidote": c.antidote_count += 1
				"ammo": c.reserve_ammo += item.amount
				"vest": c.armor = minf(100.0, c.armor + float(item.amount))
				_:
					c.equip_weapon(item.kind)
			if c.is_player:
				AudioManager.play_sfx("sfx_pickup", -4.0)
				_add_popup(item.position + Vector2(0, -16), "+%s" % item.kind.to_upper(), Color(0.95, 0.96, 0.65))


func _find_active_reviver(knocked: Combatant) -> Combatant:
	for c in combatants:
		if c.state != Combatant.LifeState.ALIVE or c.team_id != knocked.team_id or c.id == knocked.id:
			continue
		if c.pos.distance_to(knocked.pos) <= GameConfig.REVIVE_RANGE:
			if c.is_player:
				if player_hold_revive or Input.is_physical_key_pressed(KEY_E):
					return c
			else:
				if c.revive_target_id == knocked.id:
					return c
	return null


func can_player_revive() -> bool:
	if not player_entity or player_entity.state != Combatant.LifeState.ALIVE:
		return false
	for c in combatants:
		if c.team_id == player_entity.team_id and c.state == Combatant.LifeState.KNOCKED and c.pos.distance_to(player_entity.pos) <= GameConfig.REVIVE_RANGE:
			return true
	return false


func get_camera_target() -> Combatant:
	if player_entity and player_entity.state != Combatant.LifeState.DEAD:
		return player_entity
	return get_spectate_target()


func get_spectate_target() -> Combatant:
	var mates: Array[Combatant] = []
	for c in combatants:
		if c.team_id == 0 and c.state != Combatant.LifeState.DEAD:
			mates.append(c)
	if mates.is_empty():
		# Watch any alive player if entire team died
		for c in combatants:
			if c.state != Combatant.LifeState.DEAD:
				mates.append(c)
	if mates.is_empty():
		return null
	spectate_idx = spectate_idx % mates.size()
	return mates[spectate_idx]


func _is_inside_shelter(p: Vector2) -> bool:
	for sh in shelters:
		if sh["rect"].has_point(p):
			return true
	return false


func get_nearest_shelter_pos(p: Vector2) -> Vector2:
	var best := Vector2(1600, 1600)
	var best_d := 1e9
	for sh in shelters:
		var cp: Vector2 = sh["rect"].get_center()
		var d := p.distance_to(cp)
		if d < best_d:
			best_d = d
			best = cp
	return best


func _resolve_walls(p: Vector2, r: float) -> Vector2:
	var res := p
	for w in walls:
		var cx := clampf(res.x, w.position.x, w.end.x)
		var cy := clampf(res.y, w.position.y, w.end.y)
		var dx := res.x - cx
		var dy := res.y - cy
		var d2 := dx * dx + dy * dy
		if d2 < r * r:
			var d := sqrt(d2)
			if d > 0.001:
				var push := (r - d) / d
				res.x += dx * push
				res.y += dy * push
			else:
				res.y -= r
	return res


func _has_line_of_sight(a: Vector2, b: Vector2) -> bool:
	var steps := 6
	for i in range(1, steps):
		var pt := a.lerp(b, float(i) / float(steps))
		for w in walls:
			if w.has_point(pt):
				return false
	return true


func _get_combatant(cid: int) -> Combatant:
	for c in combatants:
		if c.id == cid:
			return c
	return null


func _nearest_ally(c: Combatant, include_knocked: bool) -> Combatant:
	var best: Combatant = null
	var bd := 1e9
	for o in combatants:
		if o.team_id != c.team_id or o.id == c.id or o.state == Combatant.LifeState.DEAD:
			continue
		if not include_knocked and o.state == Combatant.LifeState.KNOCKED:
			continue
		var d := c.pos.distance_to(o.pos)
		if d < bd:
			bd = d
			best = o
	return best


func _nearest_knocked_ally(c: Combatant) -> Combatant:
	var best: Combatant = null
	var bd := 1e9
	for o in combatants:
		if o.team_id == c.team_id and o.id != c.id and o.state == Combatant.LifeState.KNOCKED:
			var d := c.pos.distance_to(o.pos)
			if d < bd:
				bd = d
				best = o
	return best


func _nearest_enemy(c: Combatant, max_d: float) -> Combatant:
	var best: Combatant = null
	var bd := max_d
	for o in combatants:
		if o.team_id == c.team_id or o.state == Combatant.LifeState.DEAD:
			continue
		var d := c.pos.distance_to(o.pos)
		if d < bd:
			bd = d
			best = o
	return best


func _nearest_zombie(c: Combatant, max_d: float) -> Zombie:
	var best: Zombie = null
	var bd := max_d
	for z in zombies:
		if not z.alive:
			continue
		var d := c.pos.distance_to(z.pos)
		if d < bd:
			bd = d
			best = z
	return best


func _nearest_loot(p: Vector2, max_d: float) -> LootItem:
	var best: LootItem = null
	var bd := max_d
	for it in loot_items:
		if it.picked:
			continue
		var d := p.distance_to(it.position)
		if d < bd:
			bd = d
			best = it
	return best


func _add_popup(pos: Vector2, txt: String, col: Color) -> void:
	if popups.size() >= POPUP_POOL_SIZE:
		popups.pop_front()
	popups.append({"pos": pos, "txt": txt, "col": col, "t": 0.95})


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_R: _on_player_reload()
			KEY_1: _on_player_medkit()
			KEY_2: _on_player_food()
			KEY_3: _on_player_antidote()
			KEY_TAB: _on_next_spectate()
			KEY_ESCAPE: _toggle_pause()


func _on_player_reload() -> void:
	if player_entity and player_entity.start_reload():
		AudioManager.play_sfx("sfx_reload", -3.0)


func _on_player_medkit() -> void:
	if player_entity and player_entity.use_medkit():
		AudioManager.play_sfx("sfx_heal", -2.0)
		_add_popup(player_entity.pos + Vector2(0, -28), "+52 HP", Color(0.32, 1.0, 0.56))


func _on_player_food() -> void:
	if player_entity and player_entity.use_food():
		AudioManager.play_sfx("sfx_eat", -2.0)
		_add_popup(player_entity.pos + Vector2(0, -28), "+FOOD!", Color(1.0, 0.72, 0.34))


func _on_player_antidote() -> void:
	if player_entity and player_entity.use_antidote():
		AudioManager.play_sfx("sfx_antidote", -1.0)
		_add_popup(player_entity.pos + Vector2(0, -30), "CURED!", Color(0.38, 1.0, 0.94))


func _on_next_spectate() -> void:
	spectate_idx += 1
	AudioManager.play_sfx("sfx_click", -4.0)


func _toggle_pause() -> void:
	if match_over:
		return
	paused = not paused
	_hud.set_paused(paused)


# ============================================================
# ULTRA-FAST SINGLE-PASS 2D RENDERER (1 GB RAM FRIENDLY!)
# ============================================================
func _draw() -> void:
	var vp := get_viewport_rect().size
	var view_rect := Rect2(cam_pos - vp * 0.55, vp * 1.1)
	var font := ThemeDB.fallback_font

	# 1. Ground terrain
	draw_rect(Rect2(Vector2.ZERO, GameConfig.MAP_SIZE), Color(0.24, 0.34, 0.21))
	# Border danger fence
	draw_rect(Rect2(Vector2.ZERO, GameConfig.MAP_SIZE), Color(0.68, 0.20, 0.16), false, 10.0)

	# 2. Roads with dashed lane lines
	for rd in roads:
		if not rd.intersects(view_rect):
			continue
		draw_rect(rd, Color(0.23, 0.25, 0.28))
		draw_rect(rd, Color(0.56, 0.56, 0.52), false, 3.0)
		if rd.size.x > rd.size.y:
			var x := rd.position.x + 24.0
			while x < rd.end.x - 24.0:
				draw_line(Vector2(x, rd.get_center().y), Vector2(x + 36.0, rd.get_center().y), Color(0.88, 0.80, 0.42, 0.65), 3.0)
				x += 80.0
		else:
			var y := rd.position.y + 24.0
			while y < rd.end.y - 24.0:
				draw_line(Vector2(rd.get_center().x, y), Vector2(rd.get_center().x, y + 36.0), Color(0.88, 0.80, 0.42, 0.65), 3.0)
				y += 80.0

	# 3. Shelter interior floors (drawn under characters)
	for sh in shelters:
		var r: Rect2 = sh["rect"]
		if not r.intersects(view_rect):
			continue
		match sh["type"]:
			"house":
				draw_rect(r, Color(0.46, 0.42, 0.36))
			"bus":
				draw_rect(r, Color(0.30, 0.32, 0.36))
				# Bus seats hint
				var x := r.position.x + 24.0
				while x < r.end.x - 28.0:
					draw_rect(Rect2(x, r.position.y + 16, 18, 16), Color(0.52, 0.28, 0.24))
					draw_rect(Rect2(x, r.end.y - 32, 18, 16), Color(0.52, 0.28, 0.24))
					x += 34.0
			"car":
				draw_rect(r, Color(0.28, 0.30, 0.34))
			"shed":
				draw_rect(r, Color(0.34, 0.36, 0.32, 0.72))
				# 4 corner pillars
				for pt in [r.position, Vector2(r.end.x - 6, r.position.y), Vector2(r.position.x, r.end.y - 6), r.end - Vector2(6, 6)]:
					draw_rect(Rect2(pt, Vector2(6, 6)), Color(0.18, 0.20, 0.24))

	# 4. Solid Walls & Crates
	for w in walls:
		if not w.intersects(view_rect):
			continue
		draw_rect(w, Color(0.28, 0.24, 0.20))
		draw_rect(w, Color(0.12, 0.11, 0.10), false, 1.5)

	# 4.5 Loot items (drawn under players and fading shelter roofs!)
	for it in loot_items:
		if it.picked or not view_rect.has_point(it.position):
			continue
		var lp: Vector2 = it.position
		var y_off := sin(Time.get_ticks_msec() * 0.004 + lp.x) * 2.2
		var lcol: Color = LootItem.COLORS.get(it.kind, Color.WHITE)
		draw_circle(lp + Vector2(0, 5), 13.0, Color(0, 0, 0, 0.30))
		draw_circle(lp + Vector2(0, y_off), 14.0, Color(lcol.r, lcol.g, lcol.b, 0.25))
		draw_arc(lp + Vector2(0, y_off), 13.0, 0, TAU, 16, lcol, 2.0)
		match it.kind:
			"medkit":
				draw_rect(Rect2(lp + Vector2(-8, -6 + y_off), Vector2(16, 12)), Color(0.96, 0.97, 0.98))
				draw_rect(Rect2(lp + Vector2(-2, -4 + y_off), Vector2(4, 8)), Color(0.92, 0.22, 0.22))
				draw_rect(Rect2(lp + Vector2(-4, -2 + y_off), Vector2(8, 4)), Color(0.92, 0.22, 0.22))
			"antidote":
				draw_rect(Rect2(lp + Vector2(-3.5, -8 + y_off), Vector2(7, 14)), Color(0.22, 0.96, 0.88))
				draw_rect(Rect2(lp + Vector2(-5, -10 + y_off), Vector2(10, 3)), Color.WHITE)
			"food":
				draw_circle(lp + Vector2(0, y_off), 7.5, Color(0.96, 0.30, 0.24))
				draw_line(lp + Vector2(0, -7 + y_off), lp + Vector2(3, -12 + y_off), Color(0.32, 0.80, 0.28), 2.0)
			"ammo":
				draw_rect(Rect2(lp + Vector2(-8, -5 + y_off), Vector2(16, 10)), Color(0.34, 0.42, 0.22))
				draw_rect(Rect2(lp + Vector2(-5, -2.5 + y_off), Vector2(2.5, 5)), Color(0.98, 0.82, 0.24))
				draw_rect(Rect2(lp + Vector2(-1, -2.5 + y_off), Vector2(2.5, 5)), Color(0.98, 0.82, 0.24))
				draw_rect(Rect2(lp + Vector2(3, -2.5 + y_off), Vector2(2.5, 5)), Color(0.98, 0.82, 0.24))
			"vest":
				draw_rect(Rect2(lp + Vector2(-7, -8 + y_off), Vector2(14, 16)), Color(0.28, 0.48, 0.88))
			_:
				draw_rect(Rect2(lp + Vector2(-10, -2.5 + y_off), Vector2(20, 4.5)), Color(0.16, 0.18, 0.22))
				draw_rect(Rect2(lp + Vector2(-8, -1.5 + y_off), Vector2(13, 2.5)), lcol)
		draw_string(font, lp + Vector2(-18, -15 + y_off), LootItem.LABELS.get(it.kind, ""), HORIZONTAL_ALIGNMENT_CENTER, 36, 9, Color.WHITE)

	# 5. Bomb warning rings (under characters)
	for b in bombs:
		if not b.active or not view_rect.has_point(b.pos):
			continue
		if not b.exploded:
			var frac := 1.0 - clampf(b.fuse / b.max_fuse, 0.0, 1.0)
			draw_circle(b.pos, b.radius, Color(0.95, 0.16, 0.12, 0.14 + 0.22 * frac))
			draw_arc(b.pos, b.radius, 0, TAU, 24, Color(1.0, 0.28, 0.18, 0.92), 2.5)
			draw_circle(b.pos, b.radius * frac, Color(1.0, 0.32, 0.16, 0.22))
		else:
			var a := clampf(b.blast_timer / 0.45, 0.0, 1.0)
			draw_circle(b.pos, b.radius * (1.05 - a * 0.25), Color(1.0, 0.56, 0.14, a * 0.85))
			draw_circle(b.pos, b.radius * 0.55, Color(1.0, 0.94, 0.48, a * 0.92))

	# 6. Zombies (3/4 top-down with clear RED/YELLOW HEADSHOT TARGET!)
	for z in zombies:
		if not z.alive or not view_rect.has_point(z.pos):
			continue
		var bob := sin(z.walk_phase) * 2.0
		var body_col := Color(1, 1, 1) if z.body_ping_flash > 0.0 else Color(0.24, 0.48, 0.28)
		draw_circle(z.pos + Vector2(0, 6), 15.0, Color(0, 0, 0, 0.35))
		# Outstretched arms
		var perp := Vector2(-z.face_dir.y, z.face_dir.x)
		draw_line(z.pos + perp * 9.0, z.pos + perp * 8.0 + z.face_dir * (20.0 + (12.0 if z.claw_anim > 0.0 else 0.0)), Color(0.32, 0.62, 0.34), 6.0)
		draw_line(z.pos - perp * 9.0, z.pos - perp * 8.0 + z.face_dir * (20.0 + (12.0 if z.claw_anim > 0.0 else 0.0)), Color(0.32, 0.62, 0.34), 6.0)
		draw_circle(z.pos + Vector2(0, bob), z.body_radius, body_col)
		# Distinct head above torso!
		var hp_pos := z.get_head_pos() + Vector2(0, bob)
		var head_col := Color(1.0, 0.28, 0.28) if z.hit_flash > 0.0 else Color(0.46, 0.80, 0.42)
		draw_circle(hp_pos, z.head_radius, head_col)
		draw_arc(hp_pos, z.head_radius + 2.0, 0, TAU, 16, Color(1.0, 0.26, 0.22, 0.90), 2.0)
		# Glowing eyes
		draw_circle(hp_pos + Vector2(-4, -1), 2.2, Color(1.0, 0.95, 0.25))
		draw_circle(hp_pos + Vector2(4, -1), 2.2, Color(1.0, 0.95, 0.25))
		if z.claw_anim > 0.0:
			draw_arc(z.pos + z.face_dir * 26.0, 18.0, -0.8, 0.8, 10, Color(1.0, 0.16, 0.16, 0.92), 3.0)
		# Tiny zombie HP bar
		draw_rect(Rect2(z.pos.x - 16, z.pos.y - 34, 32, 4), Color(0.1, 0.1, 0.1))
		draw_rect(Rect2(z.pos.x - 16, z.pos.y - 34, 32 * (z.hp / z.max_hp), 4), Color(0.42, 0.98, 0.32))

	# 7. Combatants (Players & Bots)
	for c in combatants:
		if c.state == Combatant.LifeState.DEAD or not view_rect.has_point(c.pos):
			continue
		var tc: Color = GameConfig.TEAM_COLORS[c.team_id]
		var draw_c := Color.WHITE if c.hit_flash > 0.0 else tc
		draw_circle(c.pos + Vector2(0, 6), 16.0, Color(0, 0, 0, 0.36))
		if c.infected:
			draw_arc(c.pos, 24.0, 0, TAU, 18, Color(0.38, 1.0, 0.28, 0.80), 2.5)
		if c.teaming_draining:
			draw_arc(c.pos, 28.0, 0, TAU, 18, Color(1.0, 0.14, 0.14, 0.95), 3.0)
		if c.state == Combatant.LifeState.KNOCKED:
			# Crawling knocked silhouette + bleed-out bar
			draw_circle(c.pos, 15.0, draw_c.darkened(0.3))
			draw_circle(c.get_head_pos() + Vector2(0, 5), 10.0, Color(0.95, 0.78, 0.62))
			var bcol := Color(0.32, 0.96, 0.56) if c.being_revived else Color(0.96, 0.24, 0.22)
			draw_rect(Rect2(c.pos.x - 20, c.pos.y - 32, 40, 6), Color(0.1, 0.1, 0.1))
			draw_rect(Rect2(c.pos.x - 20, c.pos.y - 32, 40 * (c.knock_timer / GameConfig.KNOCK_BLEEDOUT_TIME), 6), bcol)
			if c.being_revived:
				draw_arc(c.pos, 28.0, -PI * 0.5, -PI * 0.5 + TAU * (c.revive_progress / GameConfig.REVIVE_DURATION), 20, Color(0.38, 1.0, 0.62), 4.0)
		else:
			# Gun + body + head
			var gun_end := c.pos + c.aim_dir * 26.0
			draw_line(c.pos + c.aim_dir * 6.0, gun_end, Color(0.14, 0.15, 0.18), 5.0)
			if c.muzzle_flash > 0.0:
				draw_circle(gun_end, 8.0, Color(1.0, 0.90, 0.35, 0.92))
			draw_circle(c.pos, c.radius, draw_c)
			draw_circle(c.get_head_pos(), 10.5, Color(0.96, 0.80, 0.64))
			draw_arc(c.get_head_pos(), 10.5, PI, TAU, 12, tc.darkened(0.2), 3.0)
			# Player ring
			if c.is_player:
				draw_arc(c.pos, 22.0, 0, TAU, 20, Color(1, 1, 1, 0.65), 1.8)
			# Tiny HP bar above bots/teammates
			if not c.is_player:
				draw_rect(Rect2(c.pos.x - 16, c.pos.y - 32, 32, 4), Color(0.1, 0.1, 0.1))
				draw_rect(Rect2(c.pos.x - 16, c.pos.y - 32, 32 * (c.hp / c.max_hp), 4), tc)
		draw_string(font, Vector2(c.pos.x - 32, c.pos.y - 38), c.display_name, HORIZONTAL_ALIGNMENT_CENTER, 64, 10, Color.WHITE)

	# 8. Pooled Bullets
	for b in bullets:
		if not b.active or not view_rect.has_point(b.pos):
			continue
		draw_line(b.prev_pos, b.pos, b.color, 3.0)
		draw_circle(b.pos, 2.5, Color.WHITE)

	# 9. Trees (soft canopies)
	for pr in props:
		if pr["kind"] != "tree" or not view_rect.has_point(pr["pos"]):
			continue
		var r: float = pr["r"]
		draw_circle(pr["pos"] + Vector2(4, 6), r, Color(0, 0, 0, 0.25))
		draw_circle(pr["pos"], r, Color(0.14, 0.40, 0.18))
		draw_circle(pr["pos"] + Vector2(-5, -5), r * 0.68, Color(0.20, 0.52, 0.24))

	# 10. Overhead Shelter Roofs (SMOOTHLY FADE when player/spectated is inside!)
	for sh in shelters:
		var r: Rect2 = sh["rect"]
		if not r.intersects(view_rect):
			continue
		var alpha: float = sh["fade"]
		var rc: Color = sh["roof_color"]
		var c_roof := Color(rc.r, rc.g, rc.b, alpha)
		draw_rect(r, c_roof)
		draw_rect(r, Color(0.08, 0.08, 0.10, alpha * 0.85), false, 3.0)
		if sh["type"] == "house":
			# Pitched roof ridge line
			draw_line(Vector2(r.position.x + 8, r.get_center().y), Vector2(r.end.x - 8, r.get_center().y), Color(1, 1, 1, 0.18 * alpha), 3.0)
		elif sh["type"] == "bus":
			draw_rect(Rect2(r.position + Vector2(12, 10), r.size - Vector2(24, 20)), Color(1, 1, 1, 0.12 * alpha))
		elif sh["type"] == "shed":
			# Striped chhatri / bus stop tarp
			var x := r.position.x + 12.0
			while x < r.end.x - 8.0:
				draw_rect(Rect2(x, r.position.y + 4, 16, r.size.y - 8), Color(1, 1, 1, 0.14 * alpha))
				x += 34.0
		if alpha > 0.35:
			draw_string(font, Vector2(r.position.x, r.get_center().y + 5), sh["label"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, Color(1, 1, 1, alpha * 0.85))

	# 11. Floating popups (HEADSHOT!, HEAD ONLY!, CURED!, REVIVED!)
	for pp in popups:
		var a := clampf(pp["t"] / 0.95, 0.0, 1.0)
		var col: Color = pp["col"]
		draw_string(font, pp["pos"] - Vector2(45, 0), pp["txt"], HORIZONTAL_ALIGNMENT_CENTER, 90, 13, Color(col.r, col.g, col.b, a))
