extends Control
## Lightweight touch HUD + minimap + spectate bar + match-over screen for Dead Cover.

signal action_reload
signal action_medkit
signal action_food
signal action_antidote
signal action_revive_changed(holding: bool)
signal action_next_spectate
signal action_pause
signal action_restart
signal action_menu

var game_ref: Node = null

# Touch virtual joysticks state
var move_vec: Vector2 = Vector2.ZERO
var aim_vec: Vector2 = Vector2.ZERO
var aim_active: bool = false

var _left_touch_id: int = -1
var _right_touch_id: int = -1
var _left_center: Vector2 = Vector2(150, 560)
var _right_center: Vector2 = Vector2(1110, 560)
var _left_knob: Vector2 = Vector2.ZERO
var _right_knob: Vector2 = Vector2.ZERO
const JOY_RADIUS: float = 72.0

var _revive_btn: Button
var _med_btn: Button
var _food_btn: Button
var _anti_btn: Button
var _reload_btn: Button
var _spectate_bar: HBoxContainer
var _spectate_lbl: Label
var _over_panel: PanelContainer
var _over_title: Label
var _over_body: Label
var _pause_panel: PanelContainer
var _mute_btn: Button

var _holding_revive: bool = false
var _kill_feed: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_buttons()


func _make_style(bg: Color, border: Color, radius: int = 12, bw: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	return s


func _make_touch_btn(txt: String, bg: Color, border: Color, pos: Vector2, sz: Vector2, fs: int = 13) -> Button:
	var b := Button.new()
	b.text = txt
	b.position = pos
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _make_style(bg, border, int(sz.y * 0.28), 2))
	b.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.12), border, int(sz.y * 0.28), 2))
	b.add_theme_stylebox_override("pressed", _make_style(bg.lightened(0.24), Color.WHITE, int(sz.y * 0.28), 3))
	add_child(b)
	return b


func _build_buttons() -> void:
	# Compact right-side touch action buttons (placed around right aim joystick)
	_reload_btn = _make_touch_btn("RELOAD", Color(0.16, 0.22, 0.30, 0.85), Color(0.75, 0.85, 0.98), Vector2(1062, 412), Vector2(96, 44), 13)
	_reload_btn.pressed.connect(func(): action_reload.emit())

	_med_btn = _make_touch_btn("MED\n0", Color(0.12, 0.34, 0.22, 0.88), Color(0.32, 0.96, 0.56), Vector2(920, 520), Vector2(74, 62), 12)
	_med_btn.pressed.connect(func(): action_medkit.emit())

	_food_btn = _make_touch_btn("FOOD\n0", Color(0.36, 0.18, 0.14, 0.88), Color(0.98, 0.52, 0.36), Vector2(920, 594), Vector2(74, 62), 12)
	_food_btn.pressed.connect(func(): action_food.emit())

	_anti_btn = _make_touch_btn("CURE\n0", Color(0.10, 0.32, 0.34, 0.88), Color(0.38, 0.98, 0.92), Vector2(834, 594), Vector2(76, 62), 12)
	_anti_btn.pressed.connect(func(): action_antidote.emit())

	_revive_btn = _make_touch_btn("HOLD\nREVIVE", Color(0.14, 0.48, 0.24, 0.95), Color(0.56, 1.0, 0.66), Vector2(560, 515), Vector2(160, 68), 16)
	_revive_btn.visible = false
	_revive_btn.button_down.connect(func():
		_holding_revive = true
		action_revive_changed.emit(true)
	)
	_revive_btn.button_up.connect(func():
		_holding_revive = false
		action_revive_changed.emit(false)
	)

	# Top-right utility buttons (below minimap/scoreboard)
	_mute_btn = _make_touch_btn("SFX", Color(0.14, 0.16, 0.22, 0.82), Color(0.52, 0.62, 0.78), Vector2(1062, 16), Vector2(58, 36), 12)
	_mute_btn.pressed.connect(func():
		var m := AudioManager.toggle_mute()
		_mute_btn.text = "MUTE" if m else "SFX"
	)

	var pause_btn := _make_touch_btn("II", Color(0.14, 0.16, 0.22, 0.82), Color(0.82, 0.68, 0.42), Vector2(1126, 16), Vector2(46, 36), 14)
	pause_btn.pressed.connect(func(): action_pause.emit())

	# Spectate bar (shown when player is DEAD & teammates alive)
	_spectate_bar = HBoxContainer.new()
	_spectate_bar.visible = false
	_spectate_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_spectate_bar.offset_left = -220
	_spectate_bar.offset_right = 220
	_spectate_bar.offset_top = -90
	_spectate_bar.offset_bottom = -28
	_spectate_bar.add_theme_constant_override("separation", 12)
	add_child(_spectate_bar)

	_spectate_lbl = Label.new()
	_spectate_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spectate_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spectate_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_spectate_lbl.add_theme_font_size_override("font_size", 18)
	_spectate_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	_spectate_bar.add_child(_spectate_lbl)

	var next_cam := Button.new()
	next_cam.text = "NEXT CAM >"
	next_cam.custom_minimum_size = Vector2(138, 48)
	next_cam.add_theme_stylebox_override("normal", _make_style(Color(0.18, 0.28, 0.42, 0.92), Color(0.45, 0.78, 1.0), 10, 2))
	next_cam.pressed.connect(func(): action_next_spectate.emit())
	_spectate_bar.add_child(next_cam)

	# Pause overlay
	_pause_panel = PanelContainer.new()
	_pause_panel.visible = false
	_pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	_pause_panel.offset_left = -190
	_pause_panel.offset_right = 190
	_pause_panel.offset_top = -130
	_pause_panel.offset_bottom = 130
	_pause_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.10, 0.15, 0.96), Color(0.95, 0.70, 0.30), 16, 3))
	add_child(_pause_panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 14)
	_pause_panel.add_child(pv)
	var ptitle := Label.new()
	ptitle.text = "PAUSED"
	ptitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ptitle.add_theme_font_size_override("font_size", 28)
	pv.add_child(ptitle)
	var resume_b := Button.new()
	resume_b.text = "RESUME"
	resume_b.custom_minimum_size = Vector2(0, 48)
	resume_b.add_theme_stylebox_override("normal", _make_style(Color(0.16, 0.46, 0.28), Color(0.46, 0.95, 0.62), 10, 2))
	resume_b.pressed.connect(func(): action_pause.emit())
	pv.add_child(resume_b)
	var restart_b := Button.new()
	restart_b.text = "RESTART MATCH"
	restart_b.custom_minimum_size = Vector2(0, 48)
	restart_b.add_theme_stylebox_override("normal", _make_style(Color(0.70, 0.34, 0.14), Color(1.0, 0.72, 0.36), 10, 2))
	restart_b.pressed.connect(func(): action_restart.emit())
	pv.add_child(restart_b)
	var menu_b := Button.new()
	menu_b.text = "EXIT TO MENU"
	menu_b.custom_minimum_size = Vector2(0, 44)
	menu_b.add_theme_stylebox_override("normal", _make_style(Color(0.32, 0.16, 0.18), Color(0.92, 0.42, 0.42), 10, 2))
	menu_b.pressed.connect(func(): action_menu.emit())
	pv.add_child(menu_b)

	# Match Over overlay
	_over_panel = PanelContainer.new()
	_over_panel.visible = false
	_over_panel.set_anchors_preset(Control.PRESET_CENTER)
	_over_panel.offset_left = -300
	_over_panel.offset_right = 300
	_over_panel.offset_top = -210
	_over_panel.offset_bottom = 210
	_over_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.10, 0.15, 0.97), Color(1.0, 0.76, 0.28), 18, 3))
	add_child(_over_panel)

	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 12)
	_over_panel.add_child(ov)

	_over_title = Label.new()
	_over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_over_title.add_theme_font_size_override("font_size", 34)
	ov.add_child(_over_title)

	_over_body = Label.new()
	_over_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_over_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_over_body.add_theme_font_size_override("font_size", 16)
	ov.add_child(_over_body)

	var ob_row := HBoxContainer.new()
	ob_row.add_theme_constant_override("separation", 14)
	ov.add_child(ob_row)
	var again_b := Button.new()
	again_b.text = "PLAY AGAIN"
	again_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	again_b.custom_minimum_size = Vector2(0, 52)
	again_b.add_theme_stylebox_override("normal", _make_style(Color(0.82, 0.30, 0.14), Color(1.0, 0.78, 0.32), 10, 2))
	again_b.pressed.connect(func(): action_restart.emit())
	ob_row.add_child(again_b)
	var back_b := Button.new()
	back_b.text = "MAIN MENU"
	back_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_b.custom_minimum_size = Vector2(0, 52)
	back_b.add_theme_stylebox_override("normal", _make_style(Color(0.18, 0.24, 0.34), Color(0.46, 0.68, 0.94), 10, 2))
	back_b.pressed.connect(func(): action_menu.emit())
	ob_row.add_child(back_b)


func set_paused(p: bool) -> void:
	_pause_panel.visible = p


func show_match_over(winner_text: String, winner_col: Color, body_text: String) -> void:
	_over_title.text = winner_text
	_over_title.add_theme_color_override("font_color", winner_col)
	_over_body.text = body_text
	_over_panel.visible = true
	_revive_btn.visible = false
	_spectate_bar.visible = false


func add_kill_feed(msg: String, col: Color = Color.WHITE) -> void:
	_kill_feed.push_front({"msg": msg, "col": col, "t": 4.2})
	if _kill_feed.size() > 4:
		_kill_feed.pop_back()


func _input(event: InputEvent) -> void:
	if _pause_panel.visible or _over_panel.visible:
		return
	var vp := get_viewport_rect().size
	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		if ev.pressed:
			if ev.position.x < vp.x * 0.42 and ev.position.y > vp.y * 0.36 and _left_touch_id == -1:
				_left_touch_id = ev.index
				_left_center = ev.position
				_left_knob = Vector2.ZERO
			elif ev.position.x > vp.x * 0.58 and ev.position.y > vp.y * 0.56 and _right_touch_id == -1:
				# Skip if tapping action buttons
				if not _over_btn(ev.position):
					_right_touch_id = ev.index
					_right_center = ev.position
					_right_knob = Vector2.ZERO
					aim_active = true
		else:
			if ev.index == _left_touch_id:
				_left_touch_id = -1
				_left_knob = Vector2.ZERO
				move_vec = Vector2.ZERO
			elif ev.index == _right_touch_id:
				_right_touch_id = -1
				_right_knob = Vector2.ZERO
				aim_active = false
	elif event is InputEventScreenDrag:
		var dr := event as InputEventScreenDrag
		if dr.index == _left_touch_id:
			var d := dr.position - _left_center
			if d.length() > JOY_RADIUS:
				d = d.normalized() * JOY_RADIUS
			_left_knob = d
			move_vec = d / JOY_RADIUS
		elif dr.index == _right_touch_id:
			var d2 := dr.position - _right_center
			if d2.length() > JOY_RADIUS:
				d2 = d2.normalized() * JOY_RADIUS
			_right_knob = d2
			if d2.length() > 8.0:
				aim_vec = d2.normalized()


func _over_btn(p: Vector2) -> bool:
	for b in [_med_btn, _food_btn, _anti_btn, _reload_btn, _revive_btn]:
		if b.visible and b.get_global_rect().has_point(p):
			return true
	return false


func _process(delta: float) -> void:
	for i in range(_kill_feed.size() - 1, -1, -1):
		_kill_feed[i]["t"] -= delta
		if _kill_feed[i]["t"] <= 0.0:
			_kill_feed.remove_at(i)
	if game_ref:
		var p = game_ref.player_entity
		if p:
			var show_controls: bool = (p.state == Combatant.LifeState.ALIVE) and not _over_panel.visible
			_reload_btn.visible = show_controls
			_med_btn.visible = show_controls
			_food_btn.visible = show_controls
			_anti_btn.visible = show_controls
			_med_btn.text = "MED\n%d" % p.medkit_count
			_food_btn.text = "FOOD\n%d" % p.food_count
			_anti_btn.text = "CURE\n%d" % p.antidote_count
			if p.infected and p.antidote_count > 0:
				_anti_btn.modulate = Color(1.0, 1.0, 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.012))
			else:
				_anti_btn.modulate = Color.WHITE
			var can_rev: bool = game_ref.can_player_revive()
			_revive_btn.visible = show_controls and can_rev
			if not can_rev and _holding_revive:
				_holding_revive = false
				action_revive_changed.emit(false)

			if p.state == Combatant.LifeState.DEAD and not _over_panel.visible:
				var spec = game_ref.get_spectate_target()
				_spectate_bar.visible = true
				_spectate_lbl.text = "SPECTATING: %s" % (spec.display_name if spec else "TEAM OUT")
			else:
				_spectate_bar.visible = false
	queue_redraw()


func _draw() -> void:
	if not game_ref or _over_panel.visible:
		return
	var font := ThemeDB.fallback_font
	var vp := get_viewport_rect().size
	var p = game_ref.player_entity
	var cam_target = game_ref.get_camera_target()
	var info: Dictionary = GameConfig.get_phase_info(game_ref.match_elapsed)

	# Keep utility buttons anchored to right edge on wide screens
	_mute_btn.position = Vector2(vp.x - 196, 16)

	# 1. Top-center Match Timer + Phase Banner
	var bw := 290.0
	var bx := (vp.x - bw) * 0.5
	var phase_col := Color(0.24, 0.62, 0.34, 0.88)
	if info["phase"] == GameConfig.TimePhase.DUSK:
		phase_col = Color(0.92, 0.46, 0.12, 0.94)
	elif info["phase"] == GameConfig.TimePhase.NIGHT:
		phase_col = Color(0.86, 0.16, 0.18, 0.94)
	elif info["phase"] == GameConfig.TimePhase.DAWN:
		phase_col = Color(0.42, 0.66, 0.88, 0.90)
	draw_rect(Rect2(bx, 10, bw, 56), Color(0.06, 0.08, 0.12, 0.85))
	draw_rect(Rect2(bx, 10, bw, 56), phase_col, false, 2.5)
	draw_string(font, Vector2(bx, 34), "%s  •  %s" % [GameConfig.format_time(info["match_left"]), info["label"]], HORIZONTAL_ALIGNMENT_CENTER, bw, 16, Color.WHITE)
	draw_string(font, Vector2(bx, 56), "NEXT: %s in %s" % [info["next_label"], GameConfig.format_time(info["time_to_next"])], HORIZONTAL_ALIGNMENT_CENTER, bw, 12, Color(0.92, 0.92, 0.96))

	# 2. Top-left player status (HP, Hunger, Armor, SAFE/EXPOSED, Weapon)
	if cam_target:
		draw_rect(Rect2(14, 12, 240, 104), Color(0.06, 0.08, 0.12, 0.80))
		draw_string(font, Vector2(24, 30), "%s  |  K:%d  Z:%d" % [cam_target.display_name, cam_target.kills, cam_target.zombie_kills], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GameConfig.TEAM_COLORS[cam_target.team_id])
		# HP bar
		_draw_bar(Rect2(24, 38, 218, 14), cam_target.hp / cam_target.max_hp, Color(0.92, 0.24, 0.24), "HP %d" % int(ceilf(cam_target.hp)), font)
		# Hunger bar
		_draw_bar(Rect2(24, 57, 218, 12), cam_target.hunger / GameConfig.MAX_HUNGER, Color(0.96, 0.62, 0.20), "FOOD %d" % int(cam_target.hunger), font)
		# Armor + Weapon
		var w: Dictionary = cam_target.get_weapon()
		var rtxt := "RELOADING..." if cam_target.reload_timer > 0.0 else "%s  %d/%d" % [w["name"], cam_target.mag_ammo, cam_target.reserve_ammo]
		draw_string(font, Vector2(24, 88), rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.94, 0.68))
		if cam_target.armor > 0.0:
			draw_string(font, Vector2(180, 88), "ARM %d" % int(cam_target.armor), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.55, 0.80, 1.0))

		# Shelter SAFE / EXPOSED badge
		var safe: bool = cam_target.inside_shelter
		var s_col := Color(0.18, 0.78, 0.44, 0.92) if safe else (Color(0.92, 0.18, 0.18, 0.92) if info["phase"] == GameConfig.TimePhase.NIGHT else Color(0.32, 0.38, 0.48, 0.78))
		var s_txt := "SAFE (ROOF COVER)" if safe else ("EXPOSED! FIND COVER!" if info["phase"] == GameConfig.TimePhase.NIGHT else ("SEEK COVER SOON!" if info["phase"] == GameConfig.TimePhase.DUSK else "OPEN SKY"))
		draw_rect(Rect2(24, 96, 218, 18), s_col)
		draw_string(font, Vector2(24, 110), s_txt, HORIZONTAL_ALIGNMENT_CENTER, 218, 11, Color.WHITE)

	# 3. Alerts (Infection / Knocked / Anti-Teaming)
	var ay := 130.0
	if p and p.state == Combatant.LifeState.ALIVE and p.infected:
		draw_rect(Rect2(14, ay, 240, 26), Color(0.18, 0.62, 0.22, 0.92))
		draw_string(font, Vector2(14, ay + 18), "INFECTED! USE ANTIDOTE (CURE)", HORIZONTAL_ALIGNMENT_CENTER, 240, 12, Color.WHITE)
		ay += 32.0
	if p and p.teaming_draining:
		draw_rect(Rect2(14, ay, 240, 26), Color(0.86, 0.14, 0.14, 0.95))
		draw_string(font, Vector2(14, ay + 18), "ANTI-TEAMING! FIRE OR LOSE HP!", HORIZONTAL_ALIGNMENT_CENTER, 240, 11, Color.WHITE)
		ay += 32.0
	if p and p.state == Combatant.LifeState.KNOCKED:
		var bw2 := 340.0
		var bx2 := (vp.x - bw2) * 0.5
		var by2 := vp.y * 0.66
		var txt := "PAUSED — TEAMMATE REVIVING!" if p.being_revived else "KNOCKED! BLEEDING OUT: %.1fs" % p.knock_timer
		draw_rect(Rect2(bx2, by2, bw2, 42), Color(0.12, 0.04, 0.04, 0.92))
		_draw_bar(Rect2(bx2 + 8, by2 + 8, bw2 - 16, 26), p.knock_timer / GameConfig.KNOCK_BLEEDOUT_TIME, Color(0.24, 0.90, 0.52) if p.being_revived else Color(0.96, 0.22, 0.22), txt, font)

	# 4. Kill Feed (below top-left panel)
	for i in range(_kill_feed.size()):
		var kf: Dictionary = _kill_feed[i]
		draw_string(font, Vector2(18, 134 + i * 18 + (ay - 130.0)), kf["msg"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, kf["col"])

	# 5. Minimap (top-right)
	var ms := 124.0
	var mx := vp.x - ms - 14.0
	var my := 60.0
	draw_rect(Rect2(mx, my, ms, ms), Color(0.08, 0.12, 0.09, 0.85))
	var sx := ms / GameConfig.MAP_SIZE.x
	var sy := ms / GameConfig.MAP_SIZE.y
	# Roads
	for rd in game_ref.roads:
		draw_rect(Rect2(mx + rd.position.x * sx, my + rd.position.y * sy, maxf(1.5, rd.size.x * sx), maxf(1.5, rd.size.y * sy)), Color(0.28, 0.30, 0.34))
	# Shelters (highlighted green/amber during Dusk/Night!)
	var sh_col := Color(0.28, 0.88, 0.56) if (info["phase"] == GameConfig.TimePhase.DUSK or info["phase"] == GameConfig.TimePhase.NIGHT) else Color(0.72, 0.58, 0.42)
	for sh in game_ref.shelters:
		var r: Rect2 = sh["rect"]
		draw_rect(Rect2(mx + r.position.x * sx, my + r.position.y * sy, maxf(3.0, r.size.x * sx), maxf(3.0, r.size.y * sy)), sh_col)
	# Alive combatants (teammates always shown, enemies shown if near)
	for c in game_ref.combatants:
		if c.state == Combatant.LifeState.DEAD:
			continue
		if p and c.team_id != p.team_id and c.pos.distance_to(p.pos) > 580.0:
			continue
		draw_circle(Vector2(mx + c.pos.x * sx, my + c.pos.y * sy), 3.0 if c.is_player else 2.2, GameConfig.TEAM_COLORS[c.team_id])
	# Zombies near player
	for z in game_ref.zombies:
		if z.alive and p and z.pos.distance_to(p.pos) < 560.0:
			draw_circle(Vector2(mx + z.pos.x * sx, my + z.pos.y * sy), 2.0, Color(0.45, 1.0, 0.35))
	draw_rect(Rect2(mx, my, ms, ms), Color(0.75, 0.80, 0.88, 0.7), false, 1.5)

	# 6. Team Kill Scoreboard (below minimap)
	var scores: Array[Dictionary] = game_ref.get_team_standings()
	var sy_pos := my + ms + 12.0
	for i in range(scores.size()):
		var st: Dictionary = scores[i]
		draw_rect(Rect2(mx, sy_pos + i * 20, ms, 18), Color(0.06, 0.08, 0.12, 0.78))
		var tcol: Color = GameConfig.TEAM_COLORS[st["team_id"]]
		draw_rect(Rect2(mx, sy_pos + i * 20, 4, 18), tcol)
		var line := "%s  K:%d  (%d)" % [GameConfig.TEAM_NAMES[st["team_id"]], st["score"], st["alive"]]
		draw_string(font, Vector2(mx + 8, sy_pos + i * 20 + 13), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)

	# 7. Nearest shelter directional arrow during Dusk/Night when exposed!
	if p and p.state == Combatant.LifeState.ALIVE and not p.inside_shelter and (info["phase"] == GameConfig.TimePhase.DUSK or info["phase"] == GameConfig.TimePhase.NIGHT):
		var target_pos: Vector2 = game_ref.get_nearest_shelter_pos(p.pos)
		var dvec: Vector2 = target_pos - p.pos
		if dvec.length() > 40.0:
			var nd: Vector2 = dvec.normalized()
			var ac: Vector2 = vp * 0.5 + nd * 120.0
			var perp: Vector2 = Vector2(-nd.y, nd.x)
			draw_colored_polygon(PackedVector2Array([ac + nd * 18, ac - nd * 8 + perp * 11, ac - nd * 8 - perp * 11]), Color(0.28, 0.98, 0.56, 0.92))
			draw_string(font, ac + Vector2(-36, 26), "SHELTER %dm" % int(dvec.length() / 10.0), HORIZONTAL_ALIGNMENT_CENTER, 72, 11, Color(0.45, 1.0, 0.68))

	# 8. Draw virtual joysticks (when player alive)
	if p and p.state == Combatant.LifeState.ALIVE:
		var lc := _left_center if _left_touch_id != -1 else Vector2(142, vp.y - 142)
		var rc := _right_center if _right_touch_id != -1 else Vector2(vp.x - 142, vp.y - 142)
		draw_circle(lc, JOY_RADIUS, Color(1, 1, 1, 0.10))
		draw_arc(lc, JOY_RADIUS, 0, TAU, 24, Color(1, 1, 1, 0.30), 2.0)
		draw_circle(lc + _left_knob, 28.0, Color(0.85, 0.94, 1.0, 0.45))
		draw_string(font, lc + Vector2(-24, JOY_RADIUS + 18), "MOVE", HORIZONTAL_ALIGNMENT_CENTER, 48, 11, Color(1, 1, 1, 0.55))

		draw_circle(rc, JOY_RADIUS, Color(1.0, 0.38, 0.24, 0.12))
		draw_arc(rc, JOY_RADIUS, 0, TAU, 24, Color(1.0, 0.56, 0.32, 0.40), 2.0)
		draw_circle(rc + _right_knob, 28.0, Color(1.0, 0.48, 0.28, 0.58 if aim_active else 0.38))
		draw_string(font, rc + Vector2(-36, JOY_RADIUS + 18), "AIM/FIRE", HORIZONTAL_ALIGNMENT_CENTER, 72, 11, Color(1, 0.85, 0.72, 0.65))


func _draw_bar(r: Rect2, frac: float, col: Color, txt: String, font: Font) -> void:
	draw_rect(r, Color(0.18, 0.20, 0.24))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(frac, 0.0, 1.0), r.size.y)), col)
	draw_string(font, Vector2(r.position.x, r.position.y + r.size.y - 2.0), txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 10, Color.WHITE)
