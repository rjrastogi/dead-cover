extends Control
## Main Menu & Team Lobby for DEAD COVER.

var _teams_lbl: Label
var _size_lbl: Label
var _diff_lbl: Label
var _teammate_btn: Button
var _antiteam_btn: Button
var _lowfx_btn: Button
var _mute_btn: Button
var _modal: PanelContainer
var _modal_title: Label
var _modal_body: Label


func _ready() -> void:
	AudioManager.play_bgm("bgm_day")
	_build_ui()
	_refresh_labels()


func _make_style(bg: Color, border: Color, radius: int = 12, bw: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func _make_button(text: String, bg: Color, border: Color, font_size: int = 18, min_sz: Vector2 = Vector2(0, 44)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _make_style(bg, border, 10, 2))
	b.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.12), border.lightened(0.15), 10, 2))
	b.add_theme_stylebox_override("pressed", _make_style(bg.darkened(0.16), border, 10, 2))
	return b


func _build_ui() -> void:
	# Atmospheric dark storm gradient background
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.09, 0.13)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# Decorative amber glow behind title
	var glow := ColorRect.new()
	glow.color = Color(0.75, 0.24, 0.10, 0.14)
	glow.set_anchors_preset(Control.PRESET_TOP_WIDE)
	glow.offset_bottom = 260
	add_child(glow)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 16)
	margin.add_child(root_v)

	# Top bar: Title + utility buttons
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	root_v.add_child(top)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title_box)

	var title := Label.new()
	title.text = "DEAD COVER"
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.62))
	title_box.add_child(title)

	var sub := Label.new()
	sub.text = "v4.0 BGMI REALISM  •  Sculpted PBR Soldiers & Zombies  •  Human-Like Casual Bots  •  ADS & Crouch"
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color(0.72, 0.78, 0.86))
	title_box.add_child(sub)

	var rules_btn := _make_button("RULES", Color(0.18, 0.24, 0.34), Color(0.42, 0.60, 0.86), 16, Vector2(105, 42))
	rules_btn.pressed.connect(func():
		AudioManager.play_sfx("sfx_click")
		_show_modal("DEAD COVER — RULES",
			"• MATCH: 10:00 total  |  4:00 Day 1 → 0:30 Shaam (Warning) → 1:00 Night BOMBING → 0:30 Bhor → 4:00 Day 2.\n" +
			"• WIN: Last team standing wins immediately — ya 10:00 par sabse zyada kills wali team jeetegi!\n" +
			"• BOMBING COVER: Ghar, Bus, Car, Bus Stop Shed / Chhatri ke niche raho (GREEN SAFE icon).\n" +
			"• ZOMBIES: Bomb-proof! Random spawn. Sirf MAATHE (red target) par goli lagne se marenge! 2 zombie kills = +1 kill.\n" +
			"• INFECTION: Zombie punja maarne se infection (slow HP drain) hoga — ANTIDOTE se theek hoga! Zombie loot drop karte hain.\n" +
			"• KNOCK / REVIVE: 10s bleed-out bar teammate touch karne par PAUSE hoga! 5.5s revive → low HP (15) par uthoge.\n" +
			"• SPECTATE: Marne ke baad teammates ka match live dekho.\n" +
			"• ANTI-TEAMING: Alag team ke saath bina firing ke paas raho to HP dheere-dheere kam hogi!"
		)
	)
	top.add_child(rules_btn)

	_mute_btn = _make_button("SFX: ON", Color(0.18, 0.24, 0.34), Color(0.42, 0.60, 0.86), 16, Vector2(115, 42))
	_mute_btn.pressed.connect(func():
		var m := AudioManager.toggle_mute()
		_mute_btn.text = "SFX: OFF" if m else "SFX: ON"
		if not m:
			AudioManager.play_sfx("sfx_click")
	)
	top.add_child(_mute_btn)

	# Main split: Left = Match Settings card, Right = Play modes & Launch
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 24)
	root_v.add_child(mid)

	# Left card: Team & Match Config
	var cfg_panel := PanelContainer.new()
	cfg_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cfg_panel.size_flags_stretch_ratio = 1.25
	cfg_panel.add_theme_stylebox_override("panel", _make_style(Color(0.12, 0.14, 0.20, 0.96), Color(0.30, 0.38, 0.52), 14, 2))
	mid.add_child(cfg_panel)

	var cfg_v := VBoxContainer.new()
	cfg_v.add_theme_constant_override("separation", 14)
	cfg_panel.add_child(cfg_v)

	var cfg_hdr := Label.new()
	cfg_hdr.text = "TEAM & MATCH SETUP"
	cfg_hdr.add_theme_font_size_override("font_size", 21)
	cfg_hdr.add_theme_color_override("font_color", Color(0.95, 0.72, 0.32))
	cfg_v.add_child(cfg_hdr)

	# Teams row (4..6)
	var r1 := _make_row("TOTAL TEAMS (4–6):", cfg_v)
	var tm_minus := _make_button("−", Color(0.20, 0.24, 0.32), Color(0.45, 0.55, 0.72), 22, Vector2(52, 42))
	_teams_lbl = Label.new()
	_teams_lbl.custom_minimum_size = Vector2(90, 0)
	_teams_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_teams_lbl.add_theme_font_size_override("font_size", 20)
	var tm_plus := _make_button("+", Color(0.20, 0.24, 0.32), Color(0.45, 0.55, 0.72), 22, Vector2(52, 42))
	tm_minus.pressed.connect(func():
		AudioManager.play_sfx("sfx_click")
		GameConfig.total_teams = maxi(4, GameConfig.total_teams - 1)
		_refresh_labels()
	)
	tm_plus.pressed.connect(func():
		AudioManager.play_sfx("sfx_click")
		GameConfig.total_teams = mini(6, GameConfig.total_teams + 1)
		_refresh_labels()
	)
	r1.add_child(tm_minus)
	r1.add_child(_teams_lbl)
	r1.add_child(tm_plus)

	# Team Size row (1..4)
	var r2 := _make_row("PLAYERS / TEAM (Max 4):", cfg_v)
	var sz_minus := _make_button("−", Color(0.20, 0.24, 0.32), Color(0.45, 0.55, 0.72), 22, Vector2(52, 42))
	_size_lbl = Label.new()
	_size_lbl.custom_minimum_size = Vector2(90, 0)
	_size_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_size_lbl.add_theme_font_size_override("font_size", 20)
	var sz_plus := _make_button("+", Color(0.20, 0.24, 0.32), Color(0.45, 0.55, 0.72), 22, Vector2(52, 42))
	sz_minus.pressed.connect(func():
		AudioManager.play_sfx("sfx_click")
		GameConfig.max_team_size = maxi(1, GameConfig.max_team_size - 1)
		_refresh_labels()
	)
	sz_plus.pressed.connect(func():
		AudioManager.play_sfx("sfx_click")
		GameConfig.max_team_size = mini(4, GameConfig.max_team_size + 1)
		_refresh_labels()
	)
	r2.add_child(sz_minus)
	r2.add_child(_size_lbl)
	r2.add_child(sz_plus)

	# Enemy bot strength row
	var r3 := _make_row("ENEMY BOT POWER:", cfg_v)
	var d_prev := _make_button("<", Color(0.20, 0.24, 0.32), Color(0.45, 0.55, 0.72), 20, Vector2(46, 42))
	_diff_lbl = Label.new()
	_diff_lbl.custom_minimum_size = Vector2(140, 0)
	_diff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_diff_lbl.add_theme_font_size_override("font_size", 17)
	_diff_lbl.add_theme_color_override("font_color", Color(1.0, 0.52, 0.38))
	var d_next := _make_button(">", Color(0.20, 0.24, 0.32), Color(0.45, 0.55, 0.72), 20, Vector2(46, 42))
	d_prev.pressed.connect(func():
		AudioManager.play_sfx("sfx_click")
		GameConfig.bot_difficulty = (GameConfig.bot_difficulty + 2) % 3
		_refresh_labels()
	)
	d_next.pressed.connect(func():
		AudioManager.play_sfx("sfx_click")
		GameConfig.bot_difficulty = (GameConfig.bot_difficulty + 1) % 3
		_refresh_labels()
	)
	r3.add_child(d_prev)
	r3.add_child(_diff_lbl)
	r3.add_child(d_next)

	# Toggles row
	var toggles := HBoxContainer.new()
	toggles.add_theme_constant_override("separation", 10)
	cfg_v.add_child(toggles)

	_teammate_btn = _make_button("", Color(0.16, 0.36, 0.28), Color(0.32, 0.82, 0.58), 15, Vector2(0, 44))
	_teammate_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_teammate_btn.pressed.connect(func():
		AudioManager.play_sfx("sfx_click")
		GameConfig.add_bot_teammates = not GameConfig.add_bot_teammates
		_refresh_labels()
	)
	toggles.add_child(_teammate_btn)

	_antiteam_btn = _make_button("", Color(0.34, 0.20, 0.20), Color(0.92, 0.42, 0.36), 15, Vector2(0, 44))
	_antiteam_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_antiteam_btn.pressed.connect(func():
		AudioManager.play_sfx("sfx_click")
		GameConfig.anti_team_enabled = not GameConfig.anti_team_enabled
		_refresh_labels()
	)
	toggles.add_child(_antiteam_btn)

	var gfx_row := HBoxContainer.new()
	gfx_row.add_theme_constant_override("separation", 10)
	cfg_v.add_child(gfx_row)

	_lowfx_btn = _make_button("", Color(0.20, 0.24, 0.38), Color(0.55, 0.72, 0.98), 15, Vector2(0, 44))
	_lowfx_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lowfx_btn.pressed.connect(func():
		AudioManager.play_sfx("sfx_click")
		GameConfig.graphics_quality = (GameConfig.graphics_quality + 1) % 3
		_refresh_labels()
	)
	gfx_row.add_child(_lowfx_btn)

	var cam_btn := _make_button("CAM: TPP (PUBG)", Color(0.18, 0.30, 0.34), Color(0.38, 0.88, 0.86), 15, Vector2(180, 44))
	cam_btn.pressed.connect(func():
		AudioManager.play_sfx("sfx_click")
		GameConfig.fpp_mode = not GameConfig.fpp_mode
		cam_btn.text = "CAM: FPP (COD)" if GameConfig.fpp_mode else "CAM: TPP (PUBG)"
	)
	gfx_row.add_child(cam_btn)

	# Right panel: Modes & Play button
	var mode_v := VBoxContainer.new()
	mode_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_v.size_flags_stretch_ratio = 0.85
	mode_v.add_theme_constant_override("separation", 14)
	mode_v.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_child(mode_v)

	var play_btn := _make_button("PLAY NOW\n(SOLO / BOT TEAMS)", Color(0.86, 0.32, 0.14), Color(1.0, 0.78, 0.32), 24, Vector2(0, 108))
	play_btn.pressed.connect(func():
		AudioManager.play_sfx("sfx_click")
		GameConfig.play_mode = "solo"
		get_tree().change_scene_to_file("res://scenes/game.tscn")
	)
	mode_v.add_child(play_btn)

	var lan_btn := _make_button("WI-FI / HOTSPOT LAN\n(Phase 2 — Coming Next)", Color(0.16, 0.26, 0.36), Color(0.36, 0.66, 0.90), 17, Vector2(0, 74))
	lan_btn.pressed.connect(func():
		AudioManager.play_sfx("sfx_click")
		_show_modal("HOTSPOT / WI-FI LAN (PHASE 2)",
			"Phase 1 (Core Game + SFX/BGM + Bots + Bombing + Zombies) ready hai!\n\n" +
			"Phase 2 update mein direct phone-to-phone Wi-Fi / Hotspot LAN add hoga:\n" +
			"• Bina internet 2–6+ players connect\n" +
			"• Auto room discovery + Host IP fallback\n" +
			"• 4–6 teams + Elite Bot team fill!\n\n" +
			"Abhi 'PLAY NOW' dabakar Solo ya Bot Teammates ke saath khelo!"
		)
	)
	mode_v.add_child(lan_btn)

	var online_btn := _make_button("ONLINE MULTIPLAYER\n(Phase 3 — Server Update)", Color(0.18, 0.20, 0.30), Color(0.54, 0.44, 0.82), 17, Vector2(0, 74))
	online_btn.pressed.connect(func():
		AudioManager.play_sfx("sfx_click")
		_show_modal("ONLINE MULTIPLAYER (PHASE 3)",
			"Phase 3 update mein internet se alag-alag jagah ke players ke saath Room Code & Matchmaking milega!\n\n" +
			"Future updates mein Quick Mode (2–3 min) aur 3D Graphics mode bhi aayega."
		)
	)
	mode_v.add_child(online_btn)

	var ver := Label.new()
	ver.text = "v4.0 BGMI REALISM  •  Human-Like Bots  •  Auto Graphics (LOW / MED / HIGH)  •  Godot 4.8"
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver.add_theme_font_size_override("font_size", 13)
	ver.add_theme_color_override("font_color", Color(0.56, 0.62, 0.72))
	root_v.add_child(ver)

	# Modal popup (hidden by default)
	_modal = PanelContainer.new()
	_modal.visible = false
	_modal.set_anchors_preset(Control.PRESET_CENTER)
	_modal.offset_left = -360
	_modal.offset_right = 360
	_modal.offset_top = -220
	_modal.offset_bottom = 220
	_modal.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.11, 0.16, 0.98), Color(0.95, 0.68, 0.28), 16, 3))
	add_child(_modal)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 14)
	_modal.add_child(mv)

	_modal_title = Label.new()
	_modal_title.add_theme_font_size_override("font_size", 24)
	_modal_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.44))
	mv.add_child(_modal_title)

	_modal_body = Label.new()
	_modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modal_body.add_theme_font_size_override("font_size", 16)
	_modal_body.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	mv.add_child(_modal_body)

	var close_btn := _make_button("CLOSE", Color(0.75, 0.26, 0.18), Color(1.0, 0.62, 0.42), 18, Vector2(0, 46))
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("sfx_click")
		_modal.visible = false
	)
	mv.add_child(close_btn)


func _make_row(label_text: String, parent: VBoxContainer) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 17)
	lbl.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
	h.add_child(lbl)
	parent.add_child(h)
	return h


func _refresh_labels() -> void:
	_teams_lbl.text = "%d TEAMS" % GameConfig.total_teams
	_size_lbl.text = "%d / TEAM" % GameConfig.max_team_size
	_diff_lbl.text = GameConfig.DIFFICULTY_NAMES[GameConfig.bot_difficulty]
	if GameConfig.add_bot_teammates:
		_teammate_btn.text = "MY TEAM: +%d BOTS" % maxi(0, GameConfig.max_team_size - 1)
	else:
		_teammate_btn.text = "MY TEAM: PURE SOLO"
	_antiteam_btn.text = "ANTI-TEAMING: %s" % ("ON" if GameConfig.anti_team_enabled else "OFF")
	_lowfx_btn.text = "GFX: %s" % GameConfig.QUALITY_NAMES[GameConfig.graphics_quality]


func _show_modal(t: String, b: String) -> void:
	_modal_title.text = t
	_modal_body.text = b
	_modal.visible = true
