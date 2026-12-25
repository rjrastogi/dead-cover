extends Control
## PUBG / COD Mobile style 3D Touch HUD for DEAD COVER v3.0.
## Includes Top Compass, ADS Scope/Red-Dot, Crouch, Jump, Fire, Reload, Survival items,
## Clean right-edge anchoring, Spawn Shield badge, and high-contrast Spectate pill!

signal action_reload
signal action_jump
signal action_crouch_toggle
signal action_ads_toggle
signal action_medkit
signal action_food
signal action_antidote
signal action_revive_changed(holding: bool)
signal action_fire_changed(holding: bool)
signal action_next_spectate
signal action_toggle_fpp
signal action_cycle_gfx
signal action_pause
signal action_restart
signal action_menu

var game_ref: Node = null

var move_vec: Vector2 = Vector2.ZERO
var look_delta: Vector2 = Vector2.ZERO
var fire_held: bool = false
var crosshair_state: int = 0 # 0=normal, 1=enemy, 2=zombie head!

var _left_touch_id: int = -1
var _look_touch_id: int = -1
var _left_center: Vector2 = Vector2(148, 560)
var _left_knob: Vector2 = Vector2.ZERO
const JOY_RADIUS: float = 70.0

var _fire_btn: Button
var _ads_btn: Button
var _crouch_btn: Button
var _reload_btn: Button
var _jump_btn: Button
var _med_btn: Button
var _food_btn: Button
var _anti_btn: Button
var _revive_btn: Button
var _cam_btn: Button
var _gfx_btn: Button
var _mute_btn: Button
var _pause_btn: Button

var _spectate_pill: PanelContainer
var _spectate_lbl: Label
var _pause_panel: PanelContainer
var _over_panel: PanelContainer
var _over_title: Label
var _over_body: Label

var _holding_revive: bool = false
var _kill_feed: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_buttons()
	_layout_dynamic_buttons()


func _make_style(bg: Color, border: Color, radius: int = 12, bw: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	return s


func _make_btn(txt: String, bg: Color, border: Color, sz: Vector2, fs: int = 13) -> Button:
	var b := Button.new()
	b.text = txt
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _make_style(bg, border, int(minf(sz.x, sz.y) * 0.28), 2))
	b.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.12), border, int(minf(sz.x, sz.y) * 0.28), 2))
	b.add_theme_stylebox_override("pressed", _make_style(bg.lightened(0.28), Color.WHITE, int(minf(sz.x, sz.y) * 0.28), 3))
	add_child(b)
	return b


func _build_buttons() -> void:
	_fire_btn = _make_btn("FIRE", Color(0.86, 0.24, 0.16, 0.88), Color(1.0, 0.78, 0.34), Vector2(104, 104), 20)
	_fire_btn.button_down.connect(func():
		fire_held = true
		action_fire_changed.emit(true)
	)
	_fire_btn.button_up.connect(func():
		fire_held = false
		action_fire_changed.emit(false)
	)

	_ads_btn = _make_btn("SCOPE", Color(0.18, 0.28, 0.42, 0.86), Color(0.55, 0.86, 1.0), Vector2(72, 54), 12)
	_ads_btn.pressed.connect(func(): action_ads_toggle.emit())

	_jump_btn = _make_btn("JUMP", Color(0.18, 0.26, 0.34, 0.82), Color(0.65, 0.85, 1.0), Vector2(68, 54), 12)
	_jump_btn.pressed.connect(func(): action_jump.emit())

	_crouch_btn = _make_btn("CROUCH", Color(0.24, 0.26, 0.20, 0.84), Color(0.88, 0.82, 0.48), Vector2(76, 48), 11)
	_crouch_btn.pressed.connect(func(): action_crouch_toggle.emit())

	_reload_btn = _make_btn("RELOAD", Color(0.16, 0.20, 0.28, 0.84), Color(0.82, 0.88, 0.98), Vector2(78, 46), 11)
	_reload_btn.pressed.connect(func(): action_reload.emit())

	_med_btn = _make_btn("MED\n0", Color(0.12, 0.36, 0.22, 0.88), Color(0.32, 0.96, 0.56), Vector2(64, 52), 11)
	_med_btn.pressed.connect(func(): action_medkit.emit())

	_food_btn = _make_btn("FOOD\n0", Color(0.38, 0.20, 0.12, 0.88), Color(0.98, 0.58, 0.34), Vector2(64, 52), 11)
	_food_btn.pressed.connect(func(): action_food.emit())

	_anti_btn = _make_btn("CURE\n0", Color(0.10, 0.34, 0.36, 0.88), Color(0.38, 0.98, 0.92), Vector2(64, 52), 11)
	_anti_btn.pressed.connect(func(): action_antidote.emit())

	_revive_btn = _make_btn("HOLD\nREVIVE", Color(0.14, 0.52, 0.26, 0.96), Color(0.56, 1.0, 0.66), Vector2(158, 64), 16)
	_revive_btn.visible = false
	_revive_btn.button_down.connect(func():
		_holding_revive = true
		action_revive_changed.emit(true)
	)
	_revive_btn.button_up.connect(func():
		_holding_revive = false
		action_revive_changed.emit(false)
	)

	_cam_btn = _make_btn("TPP", Color(0.16, 0.24, 0.36, 0.88), Color(0.45, 0.78, 1.0), Vector2(58, 34), 12)
	_cam_btn.pressed.connect(func(): action_toggle_fpp.emit())

	_gfx_btn = _make_btn("HIGH", Color(0.24, 0.20, 0.34, 0.88), Color(0.76, 0.58, 1.0), Vector2(62, 34), 12)
	_gfx_btn.pressed.connect(func(): action_cycle_gfx.emit())

	_mute_btn = _make_btn("SFX", Color(0.14, 0.16, 0.22, 0.88), Color(0.58, 0.68, 0.84), Vector2(54, 34), 12)
	_mute_btn.pressed.connect(func():
		var m := AudioManager.toggle_mute()
		_mute_btn.text = "MUTE" if m else "SFX"
	)

	_pause_btn = _make_btn("II", Color(0.14, 0.16, 0.22, 0.88), Color(0.92, 0.72, 0.34), Vector2(44, 34), 14)
	_pause_btn.pressed.connect(func(): action_pause.emit())

	# High-contrast Spectate Pill (fixes bright background readability!)
	_spectate_pill = PanelContainer.new()
	_spectate_pill.visible = false
	_spectate_pill.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_spectate_pill.offset_left = -225
	_spectate_pill.offset_right = 225
	_spectate_pill.offset_top = -84
	_spectate_pill.offset_bottom = -20
	_spectate_pill.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.12, 0.90), Color(0.98, 0.78, 0.32), 14, 2))
	add_child(_spectate_pill)

	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 12)
	_spectate_pill.add_child(sh)

	_spectate_lbl = Label.new()
	_spectate_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spectate_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spectate_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_spectate_lbl.add_theme_font_size_override("font_size", 17)
	_spectate_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	sh.add_child(_spectate_lbl)

	var next_cam := Button.new()
	next_cam.text = "NEXT CAM >"
	next_cam.custom_minimum_size = Vector2(126, 42)
	next_cam.add_theme_stylebox_override("normal", _make_style(Color(0.18, 0.30, 0.46, 0.96), Color(0.45, 0.78, 1.0), 10, 2))
	next_cam.pressed.connect(func(): action_next_spectate.emit())
	sh.add_child(next_cam)

	# Pause Panel
	_pause_panel = PanelContainer.new()
	_pause_panel.visible = false
	_pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	_pause_panel.offset_left = -200
	_pause_panel.offset_right = 200
	_pause_panel.offset_top = -155
	_pause_panel.offset_bottom = 155
	_pause_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.10, 0.15, 0.96), Color(0.95, 0.70, 0.30), 16, 3))
	add_child(_pause_panel)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 12)
	_pause_panel.add_child(pv)
	var pt := Label.new()
	pt.text = "PAUSED"
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pt.add_theme_font_size_override("font_size", 26)
	pv.add_child(pt)
	for pair in [["RESUME", Color(0.16, 0.46, 0.28), "pause"], ["SWITCH GRAPHICS", Color(0.24, 0.24, 0.42), "gfx"], ["RESTART MATCH", Color(0.70, 0.34, 0.14), "restart"], ["EXIT TO MENU", Color(0.32, 0.16, 0.18), "menu"]]:
		var b := Button.new()
		b.text = pair[0]
		b.custom_minimum_size = Vector2(0, 44)
		b.add_theme_stylebox_override("normal", _make_style(pair[1], Color(0.9, 0.9, 0.95, 0.65), 10, 2))
		var act: String = pair[2]
		b.pressed.connect(func():
			match act:
				"pause": action_pause.emit()
				"gfx": action_cycle_gfx.emit()
				"restart": action_restart.emit()
				"menu": action_menu.emit()
		)
		pv.add_child(b)

	# Match Over Panel
	_over_panel = PanelContainer.new()
	_over_panel.visible = false
	_over_panel.set_anchors_preset(Control.PRESET_CENTER)
	_over_panel.offset_left = -300
	_over_panel.offset_right = 300
	_over_panel.offset_top = -205
	_over_panel.offset_bottom = 205
	_over_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.10, 0.15, 0.97), Color(1.0, 0.76, 0.28), 18, 3))
	add_child(_over_panel)
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 12)
	_over_panel.add_child(ov)
	_over_title = Label.new()
	_over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_over_title.add_theme_font_size_override("font_size", 32)
	ov.add_child(_over_title)
	_over_body = Label.new()
	_over_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_over_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_over_body.add_theme_font_size_override("font_size", 16)
	ov.add_child(_over_body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	ov.add_child(row)
	var ab := Button.new()
	ab.text = "PLAY AGAIN"
	ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ab.custom_minimum_size = Vector2(0, 50)
	ab.add_theme_stylebox_override("normal", _make_style(Color(0.82, 0.30, 0.14), Color(1.0, 0.78, 0.32), 10, 2))
	ab.pressed.connect(func(): action_restart.emit())
	row.add_child(ab)
	var mb := Button.new()
	mb.text = "MAIN MENU"
	mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mb.custom_minimum_size = Vector2(0, 50)
	mb.add_theme_stylebox_override("normal", _make_style(Color(0.18, 0.24, 0.34), Color(0.46, 0.68, 0.94), 10, 2))
	mb.pressed.connect(func(): action_menu.emit())
	row.add_child(mb)


func _layout_dynamic_buttons() -> void:
	var vp := get_viewport_rect().size
	if vp.x < 100.0:
		return
	_pause_btn.position = Vector2(vp.x - 56, 10)
	_mute_btn.position = Vector2(vp.x - 114, 10)
	_gfx_btn.position = Vector2(vp.x - 180, 10)
	_cam_btn.position = Vector2(vp.x - 242, 10)

	# Bottom-right PUBG cluster
	_fire_btn.position = Vector2(vp.x - 128, vp.y - 160)
	_ads_btn.position = Vector2(vp.x - 170, vp.y - 226)
	_jump_btn.position = Vector2(vp.x - 86, vp.y - 226)
	_reload_btn.position = Vector2(vp.x - 216, vp.y - 98)
	_crouch_btn.position = Vector2(vp.x - 216, vp.y - 152)
	_med_btn.position = Vector2(vp.x - 294, vp.y - 102)
	_food_btn.position = Vector2(vp.x - 294, vp.y - 160)
	_anti_btn.position = Vector2(vp.x - 366, vp.y - 102)
	_revive_btn.position = Vector2(vp.x * 0.5 - 79, vp.y - 180)


func set_paused(p: bool) -> void:
	_pause_panel.visible = p


func show_match_over(winner_text: String, winner_col: Color, body_text: String) -> void:
	_over_title.text = winner_text
	_over_title.add_theme_color_override("font_color", winner_col)
	_over_body.text = body_text
	_over_panel.visible = true
	_revive_btn.visible = false
	_spectate_pill.visible = false


func add_kill_feed(msg: String, col: Color = Color.WHITE) -> void:
	_kill_feed.push_front({"msg": msg, "col": col, "t": 4.2})
	if _kill_feed.size() > 4:
		_kill_feed.pop_back()


func consume_look_delta() -> Vector2:
	var d := look_delta
	look_delta = Vector2.ZERO
	return d


func _input(event: InputEvent) -> void:
	if _pause_panel.visible or _over_panel.visible:
		return
	var vp := get_viewport_rect().size
	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		if ev.pressed:
			if ev.position.x < vp.x * 0.36 and ev.position.y > vp.y * 0.34 and _left_touch_id == -1:
				_left_touch_id = ev.index
				_left_center = ev.position
				_left_knob = Vector2.ZERO
			elif ev.position.x >= vp.x * 0.36 and _look_touch_id == -1 and not _over_btn(ev.position):
				_look_touch_id = ev.index
		else:
			if ev.index == _left_touch_id:
				_left_touch_id = -1
				_left_knob = Vector2.ZERO
				move_vec = Vector2.ZERO
			elif ev.index == _look_touch_id:
				_look_touch_id = -1
	elif event is InputEventScreenDrag:
		var dr := event as InputEventScreenDrag
		if dr.index == _left_touch_id:
			var d := dr.position - _left_center
			if d.length() > JOY_RADIUS:
				d = d.normalized() * JOY_RADIUS
			_left_knob = d
			move_vec = d / JOY_RADIUS
		elif dr.index == _look_touch_id:
			look_delta += dr.relative


func _over_btn(p: Vector2) -> bool:
	for b in [_fire_btn, _ads_btn, _jump_btn, _crouch_btn, _reload_btn, _med_btn, _food_btn, _anti_btn, _revive_btn, _cam_btn, _gfx_btn, _mute_btn, _pause_btn]:
		if b.visible and b.get_global_rect().has_point(p):
			return true
	return false


func _process(delta: float) -> void:
	_layout_dynamic_buttons()
	for i in range(_kill_feed.size() - 1, -1, -1):
		_kill_feed[i]["t"] -= delta
		if _kill_feed[i]["t"] <= 0.0:
			_kill_feed.remove_at(i)
	_cam_btn.text = "FPP" if GameConfig.fpp_mode else "TPP"
	_gfx_btn.text = ["LOW", "MED", "HIGH"][GameConfig.graphics_quality]

	if game_ref:
		var p = game_ref.player_entity
		if p:
			var alive: bool = (p.state == 0) and not _over_panel.visible
			for b in [_fire_btn, _ads_btn, _jump_btn, _crouch_btn, _reload_btn, _med_btn, _food_btn, _anti_btn]:
				b.visible = alive
			_ads_btn.text = "SCOPE\nON" if p.ads else "SCOPE"
			_crouch_btn.text = "STAND" if p.crouching else "CROUCH"
			_med_btn.text = "MED\n%d" % p.medkit_count
			_food_btn.text = "FOOD\n%d" % p.food_count
			_anti_btn.text = "CURE\n%d" % p.antidote_count
			_anti_btn.modulate = Color(1.0, 1.0, 0.45 + 0.55 * sin(Time.get_ticks_msec() * 0.012)) if (p.infected and p.antidote_count > 0) else Color.WHITE
			var can_rev: bool = game_ref.can_player_revive()
			_revive_btn.visible = alive and can_rev
			if not can_rev and _holding_revive:
				_holding_revive = false
				action_revive_changed.emit(false)
			if p.state == 2 and not _over_panel.visible:
				var spec = game_ref.get_spectate_target()
				_spectate_pill.visible = true
				_spectate_lbl.text = "SPECTATING: %s" % (spec.display_name if spec else "TEAM OUT")
			else:
				_spectate_pill.visible = false
	queue_redraw()


func _draw() -> void:
	if not game_ref or _over_panel.visible:
		return
	var font := ThemeDB.fallback_font
	var vp := get_viewport_rect().size
	var p = game_ref.player_entity
	var cam_target = game_ref.get_camera_target()
	var info: Dictionary = GameConfig.get_phase_info(game_ref.match_elapsed)

	# 1. Center Crosshair / Red-Dot ADS Optic!
	if p and p.state == 0:
		var c := vp * 0.5
		var cc := Color(1, 1, 1, 0.90)
		if crosshair_state == 1:
			cc = Color(1.0, 0.24, 0.20, 0.98)
		elif crosshair_state == 2:
			cc = Color(0.42, 1.0, 0.22, 0.98)
		if p.ads:
			# Crisp PUBG-style Red-Dot Sight ring!
			draw_arc(c, 52.0, 0, TAU, 32, Color(0.10, 0.12, 0.14, 0.85), 6.0)
			draw_arc(c, 48.0, 0, TAU, 32, Color(0.45, 0.86, 1.0, 0.35), 2.0)
			draw_circle(c, 4.0, Color(1.0, 0.18, 0.16, 0.96) if crosshair_state != 2 else Color(0.42, 1.0, 0.22, 0.98))
		else:
			var gap := 7.0
			var ln := 11.0
			draw_line(c + Vector2(-gap - ln, 0), c + Vector2(-gap, 0), cc, 2.5)
			draw_line(c + Vector2(gap, 0), c + Vector2(gap + ln, 0), cc, 2.5)
			draw_line(c + Vector2(0, -gap - ln), c + Vector2(0, -gap), cc, 2.5)
			draw_line(c + Vector2(0, gap), c + Vector2(0, gap + ln), cc, 2.5)
			draw_circle(c, 2.2, cc)
		if crosshair_state == 2:
			draw_string(font, c + Vector2(-42, -26), "HEADSHOT!", HORIZONTAL_ALIGNMENT_CENTER, 84, 12, Color(0.55, 1.0, 0.30))

	# 2. Top-center Match Timer + PUBG Compass strip!
	var bw := 284.0
	var bx := (vp.x - bw) * 0.5
	var pcol := Color(0.24, 0.62, 0.34, 0.92)
	if info["phase"] == GameConfig.TimePhase.DUSK: pcol = Color(0.94, 0.46, 0.12, 0.96)
	elif info["phase"] == GameConfig.TimePhase.NIGHT: pcol = Color(0.90, 0.16, 0.18, 0.96)
	elif info["phase"] == GameConfig.TimePhase.DAWN: pcol = Color(0.44, 0.66, 0.90, 0.92)
	draw_rect(Rect2(bx, 8, bw, 46), Color(0.06, 0.08, 0.12, 0.80))
	draw_rect(Rect2(bx, 8, bw, 46), pcol, false, 2.2)
	draw_string(font, Vector2(bx, 27), "%s  •  %s" % [GameConfig.format_time(info["match_left"]), info["label"]], HORIZONTAL_ALIGNMENT_CENTER, bw, 14, Color.WHITE)
	draw_string(font, Vector2(bx, 46), "NEXT: %s in %s" % [info["next_label"], GameConfig.format_time(info["time_to_next"])], HORIZONTAL_ALIGNMENT_CENTER, bw, 11, Color(0.92, 0.94, 0.98))

	# Compact compass line below timer
	if cam_target:
		var yaw_deg: int = posmod(int(round(rad_to_deg(-cam_target.yaw))), 360)
		var dirs: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
		var dname: String = dirs[int(round(float(yaw_deg) / 45.0)) % 8]
		draw_rect(Rect2(bx + 62, 57, 160, 18), Color(0.05, 0.07, 0.10, 0.68))
		draw_string(font, Vector2(bx + 62, 70), "◀  %s  %03d°  ▶" % [dname, yaw_deg], HORIZONTAL_ALIGNMENT_CENTER, 160, 11, Color(0.96, 0.92, 0.72))

	# 3. Top-left clean status card
	if cam_target:
		draw_rect(Rect2(14, 10, 246, 116), Color(0.06, 0.08, 0.12, 0.80))
		draw_string(font, Vector2(24, 29), "%s  |  K:%d  Z:%d" % [cam_target.display_name, cam_target.kills, cam_target.zombie_kills], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GameConfig.TEAM_COLORS[cam_target.team_id])
		_draw_bar(Rect2(24, 36, 226, 16), cam_target.hp / cam_target.max_hp, Color(0.90, 0.24, 0.22), "HP %d / %d" % [int(ceilf(cam_target.hp)), int(cam_target.max_hp)], font)
		_draw_bar(Rect2(24, 56, 226, 14), cam_target.hunger / GameConfig.MAX_HUNGER, Color(0.95, 0.60, 0.18), "FOOD %d%%" % int(cam_target.hunger), font)
		var w: Dictionary = cam_target.get_weapon()
		var rtxt := "RELOADING..." if cam_target.reload_timer > 0.0 else "%s  %d/%d" % [w["name"], cam_target.mag_ammo, cam_target.reserve_ammo]
		draw_string(font, Vector2(24, 89), rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.92, 0.64))
		if cam_target.armor > 0.0:
			draw_string(font, Vector2(182, 89), "VEST %d" % int(cam_target.armor), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.55, 0.84, 1.0))

		var safe: bool = cam_target.inside_shelter
		var s_col := Color(0.16, 0.78, 0.42, 0.94) if safe else (Color(0.92, 0.18, 0.18, 0.94) if info["phase"] == GameConfig.TimePhase.NIGHT else Color(0.32, 0.38, 0.48, 0.78))
		var s_txt := "SAFE — ROOF COVER" if safe else ("EXPOSED! FIND ROOF!" if info["phase"] == GameConfig.TimePhase.NIGHT else ("FIND COVER SOON!" if info["phase"] == GameConfig.TimePhase.DUSK else "OPEN SKY"))
		draw_rect(Rect2(24, 98, 226, 20), s_col)
		draw_string(font, Vector2(24, 112), s_txt, HORIZONTAL_ALIGNMENT_CENTER, 226, 11, Color.WHITE)

	# 4. Alerts (Spawn Shield / Infection / Anti-Teaming / Knock)
	var ay := 134.0
	if p and p.state == 0 and p.spawn_shield > 0.0:
		draw_rect(Rect2(14, ay, 246, 24), Color(0.16, 0.50, 0.88, 0.92))
		draw_string(font, Vector2(14, ay + 17), "SPAWN SHIELD: %.0fs (LOOT SAFE!)" % ceilf(p.spawn_shield), HORIZONTAL_ALIGNMENT_CENTER, 246, 11, Color.WHITE)
		ay += 28.0
	if p and p.state == 0 and p.infected:
		draw_rect(Rect2(14, ay, 246, 24), Color(0.18, 0.62, 0.22, 0.94))
		draw_string(font, Vector2(14, ay + 17), "INFECTED! TAP CURE (ANTIDOTE)", HORIZONTAL_ALIGNMENT_CENTER, 246, 11, Color.WHITE)
		ay += 28.0
	if p and p.teaming_draining:
		draw_rect(Rect2(14, ay, 246, 24), Color(0.88, 0.14, 0.14, 0.95))
		draw_string(font, Vector2(14, ay + 17), "ANTI-TEAMING! FIRE OR LOSE HP!", HORIZONTAL_ALIGNMENT_CENTER, 246, 11, Color.WHITE)
		ay += 28.0
	if p and p.state == 1:
		var bw2 := 340.0
		var bx2 := (vp.x - bw2) * 0.5
		var by2 := vp.y * 0.68
		var txt := "PAUSED — TEAMMATE REVIVING!" if p.being_revived else "KNOCKED! BLEEDING OUT: %.1fs" % p.knock_timer
		draw_rect(Rect2(bx2, by2, bw2, 42), Color(0.12, 0.04, 0.04, 0.92))
		_draw_bar(Rect2(bx2 + 8, by2 + 8, bw2 - 16, 26), p.knock_timer / GameConfig.KNOCK_BLEEDOUT_TIME, Color(0.24, 0.90, 0.52) if p.being_revived else Color(0.96, 0.22, 0.22), txt, font)

	for i in range(_kill_feed.size()):
		draw_string(font, Vector2(18, ay + 14 + i * 18), _kill_feed[i]["msg"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, _kill_feed[i]["col"])

	# 5. Minimap (scaled to 220x220m town!)
	var ms := 120.0
	var mx := vp.x - ms - 14.0
	var my := 52.0
	draw_rect(Rect2(mx, my, ms, ms), Color(0.08, 0.12, 0.09, 0.85))
	var sc := ms / 220.0
	var to_mm := func(wx: float, wz: float) -> Vector2:
		return Vector2(mx + (wx + 110.0) * sc, my + (wz + 110.0) * sc)
	for rd in game_ref.roads:
		var r: Rect2 = rd
		draw_rect(Rect2(to_mm.call(r.position.x, r.position.y), r.size * sc), Color(0.30, 0.32, 0.36))
	var sh_col := Color(0.26, 0.92, 0.54) if (info["phase"] == GameConfig.TimePhase.DUSK or info["phase"] == GameConfig.TimePhase.NIGHT) else Color(0.76, 0.58, 0.38)
	for sh in game_ref.shelters:
		var r2: Rect2 = sh["rect"]
		draw_rect(Rect2(to_mm.call(r2.position.x, r2.position.y), Vector2(maxf(3.0, r2.size.x * sc), maxf(3.0, r2.size.y * sc))), sh_col)
	for c in game_ref.combatants:
		if c.state == 2:
			continue
		if p and c.team_id != p.team_id and c.pos.distance_to(p.pos) > 48.0:
			continue
		draw_circle(to_mm.call(c.pos.x, c.pos.z), 3.0 if c.is_player else 2.2, GameConfig.TEAM_COLORS[c.team_id])
	for z in game_ref.zombies:
		if z.alive and p and z.pos.distance_to(p.pos) < 42.0:
			draw_circle(to_mm.call(z.pos.x, z.pos.z), 2.0, Color(0.45, 1.0, 0.32))
	draw_rect(Rect2(mx, my, ms, ms), Color(0.80, 0.85, 0.92, 0.72), false, 1.5)

	# 6. Team Scoreboard
	var scores: Array[Dictionary] = game_ref.get_team_standings()
	var sy_pos := my + ms + 8.0
	for i in range(scores.size()):
		var st: Dictionary = scores[i]
		draw_rect(Rect2(mx, sy_pos + i * 19, ms, 17), Color(0.06, 0.08, 0.12, 0.78))
		draw_rect(Rect2(mx, sy_pos + i * 19, 4, 17), GameConfig.TEAM_COLORS[st["team_id"]])
		draw_string(font, Vector2(mx + 8, sy_pos + i * 19 + 12), "%s K:%d (%d)" % [GameConfig.TEAM_NAMES[st["team_id"]], st["score"], st["alive"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)

	# 7. Left Move Joystick
	if p and p.state == 0:
		var lc := _left_center if _left_touch_id != -1 else Vector2(128, vp.y - 128)
		draw_circle(lc, JOY_RADIUS, Color(1, 1, 1, 0.10))
		draw_arc(lc, JOY_RADIUS, 0, TAU, 24, Color(1, 1, 1, 0.34), 2.0)
		draw_circle(lc + _left_knob, 27.0, Color(0.88, 0.95, 1.0, 0.48))
		draw_string(font, lc + Vector2(-24, JOY_RADIUS + 18), "MOVE", HORIZONTAL_ALIGNMENT_CENTER, 48, 11, Color(1, 1, 1, 0.6))


func _draw_bar(r: Rect2, frac: float, col: Color, txt: String, font: Font) -> void:
	draw_rect(r, Color(0.16, 0.18, 0.22))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(frac, 0.0, 1.0), r.size.y)), col)
	draw_string(font, Vector2(r.position.x, r.position.y + r.size.y - 3.0), txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, Color.WHITE)
