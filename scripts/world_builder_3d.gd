extends RefCounted
## Rich 220x220m PUBG-style 3D Indian Town with PBR Normal Maps, Mountain Skyline,
## Detailed Houses (windows + furniture), Buses, Cars, Bus Stop Chhatris, Petrol Pump,
## Sandbag Barricades, Jersey Barriers, Oil Barrels, Tall Grass Bushes & Streetlights.

class_name WorldBuilder3D

static func _load_pbr(tex_name: String, uv_scale: Vector3 = Vector3(1, 1, 1), rough: float = 0.88, tint: Color = Color.WHITE, normal_scale: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.roughness = rough
	m.albedo_color = tint
	var p := "res://assets/textures/%s.png" % tex_name
	if ResourceLoader.exists(p):
		m.albedo_texture = load(p)
		m.uv1_scale = uv_scale
	var np := "res://assets/textures/%s_normal.png" % tex_name
	if ResourceLoader.exists(np):
		m.normal_enabled = true
		m.normal_texture = load(np)
		m.normal_scale = normal_scale
	return m


static func _color_mat(c: Color, rough: float = 0.60, metallic: float = 0.08, emissive: bool = false, em_mult: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metallic
	if emissive:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = em_mult
	return m


static func _add_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, collide: bool = true, layer: int = 1, rot_y: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = layer
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


static func _add_cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, segs: int = 10, collide: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = maxf(r_top, r_bot)
		shape.height = h
		cs.shape = shape
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


static func build_world(root: Node3D) -> Dictionary:
	var shelters: Array[Dictionary] = []
	var roads: Array[Rect2] = []
	var loot_spawns: Array[Vector3] = []
	var night_lamps: Array[MeshInstance3D] = []

	var m_grass := _load_pbr("grass", Vector3(34, 34, 1), 0.96, Color.WHITE, 0.8)
	var m_dirt := _load_pbr("dirt", Vector3(10, 10, 1), 0.96, Color.WHITE, 1.0)
	var m_asphalt := _load_pbr("asphalt", Vector3(2, 24, 1), 0.90, Color.WHITE, 1.2)
	var m_asphalt_h := _load_pbr("asphalt", Vector3(24, 2, 1), 0.90, Color.WHITE, 1.2)
	var m_brick := _load_pbr("brick", Vector3(3.5, 1.6, 1), 0.90, Color.WHITE, 1.4)
	var m_plaster := _load_pbr("plaster", Vector3(3, 1.5, 1), 0.92, Color.WHITE, 0.9)
	var m_roof := _load_pbr("roof_tile", Vector3(4, 3, 1), 0.85, Color.WHITE, 1.4)
	var m_tin := _load_pbr("tin_roof", Vector3(4, 2, 1), 0.65, Color.WHITE, 1.6)
	var m_floor := _load_pbr("floor_tile", Vector3(5, 5, 1), 0.78)
	var m_crate := _load_pbr("wood_crate", Vector3(1, 1, 1), 0.86, Color.WHITE, 1.3)
	var m_sandbag := _load_pbr("sandbag", Vector3(2, 1, 1), 0.95, Color.WHITE, 1.5)
	var m_leaves := _load_pbr("leaves", Vector3(2, 2, 1), 0.92)
	var m_bark := _color_mat(Color(0.28, 0.19, 0.12), 0.95)
	var m_curb := _color_mat(Color(0.56, 0.54, 0.50), 0.92)
	var m_steel := _color_mat(Color(0.22, 0.24, 0.28), 0.45, 0.55)
	var m_tire := _color_mat(Color(0.08, 0.08, 0.09), 0.92)
	var m_stripe := _color_mat(Color(0.92, 0.76, 0.22), 0.78)
	var m_wood := _color_mat(Color(0.42, 0.28, 0.16), 0.86)
	var m_barrel_r := _color_mat(Color(0.68, 0.16, 0.14), 0.55, 0.35)
	var m_barrel_g := _color_mat(Color(0.20, 0.40, 0.24), 0.62, 0.30)
	var m_mountain := _color_mat(Color(0.28, 0.34, 0.32), 0.98)
	var m_headlight := _color_mat(Color(1.0, 0.95, 0.76), 0.2, 0.1, true, 1.4)
	var m_glass := _color_mat(Color(0.18, 0.32, 0.42, 0.68), 0.12, 0.45)
	m_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var m_lamp_bulb := _color_mat(Color(1.0, 0.92, 0.65), 0.2, 0.0, true, 0.2)

	# 1. Ground plane (220 x 220m) + far skirt
	_add_box(root, Vector3(0, -0.3, 0), Vector3(230, 0.6, 230), m_grass, true, 1)

	# Perimeter walls (concrete fence) + Distant Mountain Skyline Ring!
	for side in [
		[Vector3(0, 1.8, -110), Vector3(222, 3.6, 1.4)],
		[Vector3(0, 1.8, 110), Vector3(222, 3.6, 1.4)],
		[Vector3(-110, 1.8, 0), Vector3(1.4, 3.6, 222)],
		[Vector3(110, 1.8, 0), Vector3(1.4, 3.6, 222)],
	]:
		_add_box(root, side[0], side[1], m_plaster, true, 1)

	var mrng := RandomNumberGenerator.new()
	mrng.seed = 9090
	for i in range(28):
		var ang := float(i) * (TAU / 28.0)
		var dist := mrng.randf_range(138.0, 162.0)
		var mh := mrng.randf_range(26.0, 62.0)
		var mr := mrng.randf_range(28.0, 48.0)
		_add_cyl(root, Vector3(cos(ang) * dist, mh * 0.42, sin(ang) * dist), mrng.randf_range(4.0, 12.0), mr, mh, m_mountain, 7, false)

	# 2. Cross Asphalt Highways + Concrete Curbs + Yellow Stripes
	_add_box(root, Vector3(0, 0.03, 0), Vector3(220, 0.06, 13), m_asphalt_h, false)
	_add_box(root, Vector3(0, 0.03, 0), Vector3(13, 0.06, 220), m_asphalt, false)
	roads.append(Rect2(-110, -6.5, 220, 13))
	roads.append(Rect2(-6.5, -110, 13, 220))

	var sp := -102.0
	while sp <= 102.0:
		if absf(sp) > 8.5:
			_add_box(root, Vector3(sp, 0.07, 0), Vector3(3.8, 0.02, 0.30), m_stripe, false)
			_add_box(root, Vector3(0, 0.07, sp), Vector3(0.30, 0.02, 3.8), m_stripe, false)
		sp += 8.0

	for off in [-7.0, 7.0]:
		_add_box(root, Vector3(-60, 0.14, off), Vector3(100, 0.22, 0.9), m_curb, false)
		_add_box(root, Vector3(60, 0.14, off), Vector3(100, 0.22, 0.9), m_curb, false)
		_add_box(root, Vector3(off, 0.14, -60), Vector3(0.9, 0.22, 100), m_curb, false)
		_add_box(root, Vector3(off, 0.14, 60), Vector3(0.9, 0.22, 100), m_curb, false)

	# Highway streetlights + sandbag checkpoints
	for lp in [Vector3(-28, 0, -7.8), Vector3(28, 0, -7.8), Vector3(-28, 0, 7.8), Vector3(28, 0, 7.8),
			Vector3(-68, 0, -7.8), Vector3(68, 0, 7.8), Vector3(-7.8, 0, -34), Vector3(7.8, 0, 34),
			Vector3(-7.8, 0, -72), Vector3(7.8, 0, 72)]:
		_add_cyl(root, lp + Vector3(0, 3.8, 0), 0.10, 0.16, 7.6, m_steel, 6, true)
		var arm_z := 1.0 if lp.z < 0 else -1.0
		_add_box(root, lp + Vector3(0, 7.45, arm_z), Vector3(0.24, 0.18, 2.2), m_steel, false)
		var bulb := _add_box(root, lp + Vector3(0, 7.3, arm_z * 1.7), Vector3(0.6, 0.18, 0.7), m_lamp_bulb, false)
		night_lamps.append(bulb)

	# Tactical Sandbag Barricades & Jersey Barriers along crossroads
	for sb_pos in [
		[Vector3(-12, 0.6, -12), 0.0], [Vector3(12, 0.6, 12), 0.0],
		[Vector3(12, 0.6, -12), PI * 0.5], [Vector3(-12, 0.6, 12), PI * 0.5],
		[Vector3(-34, 0.6, 0.5), PI * 0.5], [Vector3(38, 0.6, -1.2), PI * 0.5],
	]:
		_add_box(root, sb_pos[0], Vector3(4.2, 1.2, 1.1), m_sandbag, true, 1, sb_pos[1])

	# Helper: Detailed 3D House with doors, windows, furniture & pitched roof
	var add_house := func(cx: float, cz: float, w: float, d: float, wall_mat: Material, roof_mat: Material, label: String, open_sides: Array):
		var h := 4.0
		var t := 0.48
		var door_w := 3.0
		_add_box(root, Vector3(cx, 0.02, cz), Vector3(w + 6.5, 0.04, d + 6.5), m_dirt, false)
		_add_box(root, Vector3(cx, 0.08, cz), Vector3(w, 0.14, d), m_floor, false)

		for side in ["north", "south", "west", "east"]:
			var is_open: bool = side in open_sides
			if side == "north" or side == "south":
				var z: float = cz + (-d * 0.5 if side == "north" else d * 0.5)
				if is_open:
					var seg: float = (w - door_w) * 0.5
					_add_box(root, Vector3(cx - (door_w + seg) * 0.5, h * 0.5, z), Vector3(seg, h, t), wall_mat, true, 1)
					_add_box(root, Vector3(cx + (door_w + seg) * 0.5, h * 0.5, z), Vector3(seg, h, t), wall_mat, true, 1)
					_add_box(root, Vector3(cx, h - 0.55, z), Vector3(door_w, 1.1, t), wall_mat, true, 1)
					# Door frame trim
					_add_box(root, Vector3(cx - door_w * 0.5, 1.45, z), Vector3(0.18, 2.9, t + 0.12), m_wood, false)
					_add_box(root, Vector3(cx + door_w * 0.5, 1.45, z), Vector3(0.18, 2.9, t + 0.12), m_wood, false)
				else:
					_add_box(root, Vector3(cx, h * 0.5, z), Vector3(w, h, t), wall_mat, true, 1)
					# Window sill & dark window frame decoration
					_add_box(root, Vector3(cx, 2.0, z + (0.28 if side == "south" else -0.28)), Vector3(2.8, 1.4, 0.12), m_glass, false)
					_add_box(root, Vector3(cx, 1.25, z + (0.34 if side == "south" else -0.34)), Vector3(3.1, 0.16, 0.30), m_curb, false)
			else:
				var x: float = cx + (-w * 0.5 if side == "west" else w * 0.5)
				if is_open:
					var seg: float = (d - door_w) * 0.5
					_add_box(root, Vector3(x, h * 0.5, cz - (door_w + seg) * 0.5), Vector3(t, h, seg), wall_mat, true, 1)
					_add_box(root, Vector3(x, h * 0.5, cz + (door_w + seg) * 0.5), Vector3(t, h, seg), wall_mat, true, 1)
					_add_box(root, Vector3(x, h - 0.55, cz), Vector3(t, 1.1, door_w), wall_mat, true, 1)
				else:
					_add_box(root, Vector3(x, h * 0.5, cz), Vector3(t, h, d), wall_mat, true, 1)

		# Overhanging roof + pitched cap + ridge beam
		_add_box(root, Vector3(cx, h + 0.25, cz), Vector3(w + 1.8, 0.45, d + 1.8), roof_mat, true, 1)
		_add_box(root, Vector3(cx, h + 0.88, cz), Vector3(w * 0.72, 0.85, d * 0.72), roof_mat, false)
		_add_box(root, Vector3(cx, h + 1.38, cz), Vector3(w * 0.74, 0.18, 0.38), m_curb, false)

		# Interior table + wooden crate (feels like a real room!)
		_add_box(root, Vector3(cx - w * 0.26, 0.48, cz - d * 0.26), Vector3(2.0, 0.9, 1.2), m_wood, true, 1)
		_add_box(root, Vector3(cx + w * 0.28, 0.55, cz + d * 0.24), Vector3(1.1, 1.1, 1.1), m_crate, true, 1)

		shelters.append({"type": "house", "label": label, "rect": Rect2(cx - w * 0.5, cz - d * 0.5, w, d)})
		loot_spawns.append(Vector3(cx - 2.2, 0.4, cz + 1.6))
		loot_spawns.append(Vector3(cx + 2.0, 0.4, cz - 1.6))

	# Helper: Detailed Indian City Bus (headlights, grille, racing stripe, tires, open doorway!)
	var add_bus := func(cx: float, cz: float, horiz: bool, paint: Color):
		var br := Node3D.new()
		br.position = Vector3(cx, 0, cz)
		br.rotation.y = 0.0 if horiz else PI * 0.5
		root.add_child(br)
		var m_paint := _color_mat(paint, 0.42, 0.30)
		var l := 12.0
		var w := 3.4
		_add_box(br, Vector3(0, 0.45, 0), Vector3(l, 0.24, w), m_floor, false)
		_add_box(br, Vector3(0, 3.45, 0), Vector3(l + 0.2, 0.30, w + 0.14), m_paint, true, 1)
		_add_box(br, Vector3(0, 3.68, 0), Vector3(7.0, 0.20, 2.2), m_steel, false) # Roof luggage rack
		_add_box(br, Vector3(-l * 0.5, 1.35, 0), Vector3(0.32, 1.7, w), m_paint, true, 1)
		_add_box(br, Vector3(l * 0.5, 1.35, 0), Vector3(0.32, 1.7, w), m_paint, true, 1)
		_add_box(br, Vector3(-l * 0.5 - 0.16, 0.9, -1.1), Vector3(0.12, 0.34, 0.5), m_headlight, false)
		_add_box(br, Vector3(-l * 0.5 - 0.16, 0.9, 1.1), Vector3(0.12, 0.34, 0.5), m_headlight, false)
		_add_box(br, Vector3(-l * 0.5, 2.65, 0), Vector3(0.16, 1.2, w - 0.32), m_glass, false)
		_add_box(br, Vector3(l * 0.5, 2.65, 0), Vector3(0.16, 1.2, w - 0.32), m_glass, false)
		for sz_sign in [-1.0, 1.0]:
			var z: float = float(sz_sign) * (w * 0.5)
			_add_box(br, Vector3(-3.8, 1.3, z), Vector3(4.4, 1.55, 0.26), m_paint, true, 1)
			_add_box(br, Vector3(3.8, 1.3, z), Vector3(4.4, 1.55, 0.26), m_paint, true, 1)
			_add_box(br, Vector3(-3.8, 1.3, z + float(sz_sign) * 0.14), Vector3(4.4, 0.22, 0.04), m_stripe, false)
			_add_box(br, Vector3(3.8, 1.3, z + float(sz_sign) * 0.14), Vector3(4.4, 0.22, 0.04), m_stripe, false)
			_add_box(br, Vector3(-3.8, 2.65, z), Vector3(4.2, 1.1, 0.14), m_glass, false)
			_add_box(br, Vector3(3.8, 2.65, z), Vector3(4.2, 1.1, 0.14), m_glass, false)
		for wx in [-4.0, 0.0, 4.0]:
			for wz in [-w * 0.52, w * 0.52]:
				_add_cyl(br, Vector3(wx, 0.54, wz), 0.56, 0.56, 0.44, m_tire, 10, false).rotation.x = PI * 0.5
		var r := Rect2(cx - l * 0.5, cz - w * 0.5, l, w) if horiz else Rect2(cx - w * 0.5, cz - l * 0.5, w, l)
		shelters.append({"type": "bus", "label": "BUS", "rect": r})
		loot_spawns.append(Vector3(cx, 0.65, cz))

	# Helper: Detailed Car / SUV with headlights & bumpers
	var add_car := func(cx: float, cz: float, horiz: bool, paint: Color):
		var cr := Node3D.new()
		cr.position = Vector3(cx, 0, cz)
		cr.rotation.y = 0.0 if horiz else PI * 0.5
		root.add_child(cr)
		var m_p := _color_mat(paint, 0.36, 0.42)
		_add_box(cr, Vector3(0, 0.65, 0), Vector3(5.8, 0.92, 2.9), m_p, true, 1)
		_add_box(cr, Vector3(0, 2.28, 0), Vector3(3.8, 0.24, 2.68), m_p, true, 1)
		_add_box(cr, Vector3(-1.8, 1.56, 0), Vector3(0.18, 1.12, 2.38), m_glass, false)
		_add_box(cr, Vector3(1.8, 1.56, 0), Vector3(0.18, 1.12, 2.38), m_glass, false)
		_add_box(cr, Vector3(-2.92, 0.72, -0.9), Vector3(0.12, 0.26, 0.5), m_headlight, false)
		_add_box(cr, Vector3(-2.92, 0.72, 0.9), Vector3(0.12, 0.26, 0.5), m_headlight, false)
		for wx in [-1.9, 1.9]:
			for wz in [-1.46, 1.46]:
				_add_cyl(cr, Vector3(wx, 0.42, wz), 0.44, 0.44, 0.34, m_tire, 10, false).rotation.x = PI * 0.5
		var r := Rect2(cx - 2.9, cz - 1.5, 5.8, 3.0) if horiz else Rect2(cx - 1.5, cz - 2.9, 3.0, 5.8)
		shelters.append({"type": "car", "label": "CAR", "rect": r})
		loot_spawns.append(Vector3(cx + (0.0 if horiz else 2.5), 0.4, cz + (2.5 if horiz else 0.0)))

	# Helper: Detailed Bus Stop Shed / Chhatri / Petrol Pump Canopy
	var add_shed := func(cx: float, cz: float, w: float, d: float, h: float, label: String, roof_tint: Color):
		_add_box(root, Vector3(cx, 0.06, cz), Vector3(w + 0.8, 0.12, d + 0.8), m_curb, false)
		var mr := _load_pbr("tin_roof", Vector3(3.5, 2, 1), 0.62, roof_tint, 1.7)
		_add_box(root, Vector3(cx, h, cz), Vector3(w + 1.0, 0.24, d + 1.0), mr, true, 1)
		for px in [-w * 0.45, w * 0.45]:
			for pz in [-d * 0.45, d * 0.45]:
				_add_cyl(root, Vector3(cx + px, h * 0.5, cz + pz), 0.13, 0.15, h, m_steel, 8, true)
		if label == "BUS STOP":
			_add_box(root, Vector3(cx, 0.50, cz - d * 0.30), Vector3(w * 0.60, 0.16, 0.65), m_wood, true, 1)
		shelters.append({"type": "shed", "label": label, "rect": Rect2(cx - w * 0.5, cz - d * 0.5, w, d)})
		loot_spawns.append(Vector3(cx, 0.4, cz + 0.8))

	# Helper: Lush layered 3D Tree
	var add_tree := func(pos: Vector3, sc: float):
		_add_cyl(root, pos + Vector3(0, 2.2 * sc, 0), 0.28 * sc, 0.44 * sc, 4.4 * sc, m_bark, 7, true)
		for tier in [[Vector3(0, 4.8, 0), 2.9], [Vector3(0.8, 6.2, -0.5), 2.2], [Vector3(-0.7, 6.5, 0.6), 1.9], [Vector3(0, 7.6, 0), 1.5]]:
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = float(tier[1]) * sc
			sm.height = float(tier[1]) * 1.4 * sc
			sm.radial_segments = 9
			sm.rings = 5
			mi.mesh = sm
			mi.material_override = m_leaves
			mi.position = pos + tier[0] * sc
			root.add_child(mi)

	# ---- CENTRAL HIGHWAY BUS STAND ----
	add_bus.call(-16.0, -2.8, true, Color(0.90, 0.68, 0.14))
	add_bus.call(17.0, 2.8, true, Color(0.18, 0.46, 0.78))
	add_shed.call(-16.0, -11.5, 10.0, 5.4, 3.5, "BUS STOP", Color(0.84, 0.96, 0.92))
	add_shed.call(17.0, 11.5, 10.0, 5.4, 3.5, "BUS STOP", Color(0.98, 0.86, 0.76))
	add_car.call(-1.5, -21.0, false, Color(0.76, 0.18, 0.16))
	add_car.call(3.2, 21.0, true, Color(0.20, 0.58, 0.34))

	# ---- NW COLONY (Team 0 Blue starts safely here!) ----
	add_house.call(-56.0, -52.0, 14.0, 11.0, m_brick, m_roof, "HOUSE", ["south", "east"])
	add_house.call(-34.0, -68.0, 13.0, 10.0, m_plaster, m_tin, "HOUSE", ["south", "west"])
	add_shed.call(-44.0, -34.0, 8.0, 6.2, 3.3, "CHHATRI", Color(0.98, 0.80, 0.58))
	add_car.call(-68.0, -26.0, true, Color(0.84, 0.84, 0.86))

	# ---- NE BAZAAR (Team 1 Red) ----
	add_house.call(52.0, -50.0, 15.0, 11.0, m_brick, m_roof, "BAZAAR", ["south", "west", "east"])
	add_house.call(76.0, -32.0, 12.5, 10.0, m_plaster, m_tin, "CLINIC", ["west", "south"])
	add_shed.call(48.0, -24.0, 9.0, 6.2, 3.4, "CHHATRI", Color(0.76, 0.90, 0.98))
	add_bus.call(78.0, -62.0, false, Color(0.82, 0.22, 0.20))

	# ---- SW CAMP (Team 2 Gold) ----
	add_house.call(-54.0, 52.0, 14.0, 10.5, m_plaster, m_roof, "DEPOT", ["north", "east"])
	add_house.call(-78.0, 28.0, 12.0, 9.5, m_brick, m_tin, "HUT", ["east", "south"])
	add_shed.call(-32.0, 44.0, 8.0, 6.2, 3.3, "CHHATRI", Color(0.96, 0.76, 0.84))
	add_car.call(-48.0, 22.0, true, Color(0.22, 0.42, 0.78))

	# ---- SE DHABA & PETROL PUMP (Team 3 Violet) ----
	add_shed.call(38.0, 32.0, 14.5, 8.2, 4.5, "PETROL PUMP", Color(1.0, 0.72, 0.70))
	_add_box(root, Vector3(34.5, 1.05, 32.0), Vector3(1.1, 2.1, 0.8), m_barrel_r, true, 1)
	_add_box(root, Vector3(41.5, 1.05, 32.0), Vector3(1.1, 2.1, 0.8), m_barrel_r, true, 1)
	add_house.call(62.0, 52.0, 14.5, 10.5, m_brick, m_roof, "DHABA", ["north", "west", "south"])
	add_car.call(60.0, 22.0, false, Color(0.86, 0.56, 0.16))
	add_bus.call(38.0, 68.0, true, Color(0.92, 0.72, 0.16))

	# Extra houses for North & South teams (Teams 4 & 5)
	add_house.call(0.0, -76.0, 13.0, 10.0, m_brick, m_tin, "GUARD HOUSE", ["south", "west"])
	add_house.call(0.0, 76.0, 13.0, 10.0, m_plaster, m_roof, "OUTPOST", ["north", "east"])

	# Tactical Crates, Oil Barrels, Bushes & Trees across the 220x220m map!
	var rng := RandomNumberGenerator.new()
	rng.seed = 202630
	for i in range(96):
		var px := rng.randf_range(-100.0, 100.0)
		var pz := rng.randf_range(-100.0, 100.0)
		if absf(px) < 11.0 or absf(pz) < 11.0:
			continue
		var near_sh := false
		for sh in shelters:
			if sh["rect"].grow(5.5).has_point(Vector2(px, pz)):
				near_sh = true
				break
		if near_sh:
			continue
		if i % 5 == 0:
			# Wooden crate + optional oil barrel beside it
			_add_box(root, Vector3(px, 0.95, pz), Vector3(1.9, 1.9, 1.9), m_crate, true, 1, rng.randf_range(0, PI))
			if i % 10 == 0:
				_add_cyl(root, Vector3(px + 1.5, 0.65, pz), 0.42, 0.42, 1.3, m_barrel_r if i % 20 == 0 else m_barrel_g, 9, true)
				loot_spawns.append(Vector3(px - 1.6, 0.4, pz))
		elif i % 3 == 0:
			# Low foliage bush (classic PUBG grass/shrub cover!)
			var bm := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = rng.randf_range(1.1, 1.9)
			sm.height = rng.randf_range(1.2, 2.0)
			sm.radial_segments = 7
			sm.rings = 4
			bm.mesh = sm
			bm.material_override = m_leaves
			bm.position = Vector3(px, 0.55, pz)
			root.add_child(bm)
		else:
			add_tree.call(Vector3(px, 0, pz), rng.randf_range(0.95, 1.55))

	# 6 WIDE-APART safe team spawns (no instant spawn deaths!)
	var spawn_anchors: Array[Vector3] = [
		Vector3(-56, 0.2, -38),  # Team 0: Blue (NW colony)
		Vector3(56, 0.2, -38),   # Team 1: Red (NE bazaar)
		Vector3(-56, 0.2, 38),   # Team 2: Gold (SW camp)
		Vector3(56, 0.2, 38),    # Team 3: Violet (SE dhaba/petrol)
		Vector3(0, 0.2, -62),    # Team 4: Coral (North guard house)
		Vector3(0, 0.2, 62),     # Team 5: Mint (South outpost)
	]

	return {
		"shelters": shelters,
		"roads": roads,
		"spawn_anchors": spawn_anchors,
		"loot_spawns": loot_spawns,
		"night_lamps": night_lamps,
	}
