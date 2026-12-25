extends RefCounted
## Builds a realistic, textured 160x160m 3D town (PUBG/COD style) with Houses,
## Parked Buses, Cars, Bus Stop Sheds / Chhatris, Petrol Pump, Roads, Crates, and Trees.

class_name WorldBuilder3D

static func _load_mat(tex_name: String, uv_scale: Vector3 = Vector3(1, 1, 1), rough: float = 0.88, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.roughness = rough
	m.albedo_color = tint
	var p := "res://assets/textures/%s.png" % tex_name
	if ResourceLoader.exists(p):
		m.albedo_texture = load(p)
		m.uv1_scale = uv_scale
	return m


static func _color_mat(c: Color, rough: float = 0.65, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metallic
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


static func build_world(root: Node3D) -> Dictionary:
	var shelters: Array[Dictionary] = []
	var roads: Array[Rect2] = []
	var loot_spawns: Array[Vector3] = []
	var night_lamps: Array[MeshInstance3D] = []

	var m_grass := _load_mat("grass", Vector3(26, 26, 1), 0.96)
	var m_dirt := _load_mat("dirt", Vector3(8, 8, 1), 0.96)
	var m_asphalt := _load_mat("asphalt", Vector3(2, 18, 1), 0.90)
	var m_asphalt_h := _load_mat("asphalt", Vector3(18, 2, 1), 0.90)
	var m_brick := _load_mat("brick", Vector3(3, 1.5, 1), 0.90)
	var m_plaster := _load_mat("plaster", Vector3(3, 1.5, 1), 0.92)
	var m_roof := _load_mat("roof_tile", Vector3(4, 3, 1), 0.85)
	var m_tin := _load_mat("tin_roof", Vector3(3, 2, 1), 0.72)
	var m_floor := _load_mat("floor_tile", Vector3(4, 4, 1), 0.80)
	var m_crate := _load_mat("wood_crate", Vector3(1, 1, 1), 0.86)
	var m_leaves := _load_mat("leaves", Vector3(2, 2, 1), 0.90)
	var m_bark := _color_mat(Color(0.32, 0.22, 0.14), 0.95)
	var m_curb := _color_mat(Color(0.56, 0.56, 0.54), 0.92)
	var m_steel := _color_mat(Color(0.24, 0.27, 0.30), 0.5, 0.45)
	var m_tire := _color_mat(Color(0.10, 0.10, 0.11), 0.92)
	var m_glass := _color_mat(Color(0.22, 0.36, 0.46, 0.72), 0.15, 0.3)
	m_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var m_stripe := _color_mat(Color(0.92, 0.78, 0.24), 0.8)
	var m_lamp_bulb := StandardMaterial3D.new()
	m_lamp_bulb.albedo_color = Color(1.0, 0.92, 0.65)
	m_lamp_bulb.emission_enabled = true
	m_lamp_bulb.emission = Color(1.0, 0.82, 0.42)
	m_lamp_bulb.emission_energy_multiplier = 0.2

	# 1. Ground plane (160 x 160m)
	_add_box(root, Vector3(0, -0.25, 0), Vector3(168, 0.5, 168), m_grass, true, 1)

	# Perimeter concrete compound walls (no black void!)
	for side in [
		[Vector3(0, 2.2, -80), Vector3(162, 4.4, 1.4)],
		[Vector3(0, 2.2, 80), Vector3(162, 4.4, 1.4)],
		[Vector3(-80, 2.2, 0), Vector3(1.4, 4.4, 162)],
		[Vector3(80, 2.2, 0), Vector3(1.4, 4.4, 162)],
	]:
		_add_box(root, side[0], side[1], m_plaster, true, 1)

	# 2. Cross Asphalt Highways (raised slightly above grass)
	_add_box(root, Vector3(0, 0.03, 0), Vector3(160, 0.06, 12), m_asphalt_h, false)
	_add_box(root, Vector3(0, 0.03, 0), Vector3(12, 0.06, 160), m_asphalt, false)
	roads.append(Rect2(-80, -6, 160, 12))
	roads.append(Rect2(-6, -80, 12, 160))

	# Dashed yellow road stripes
	var p := -74.0
	while p <= 74.0:
		if absf(p) > 7.5:
			_add_box(root, Vector3(p, 0.07, 0), Vector3(3.4, 0.02, 0.28), m_stripe, false)
			_add_box(root, Vector3(0, 0.07, p), Vector3(0.28, 0.02, 3.4), m_stripe, false)
		p += 7.5

	# Sidewalk curbs along highway
	for off in [-6.5, 6.5]:
		_add_box(root, Vector3(-44, 0.14, off), Vector3(72, 0.22, 0.8), m_curb, false)
		_add_box(root, Vector3(44, 0.14, off), Vector3(72, 0.22, 0.8), m_curb, false)
		_add_box(root, Vector3(off, 0.14, -44), Vector3(0.8, 0.22, 72), m_curb, false)
		_add_box(root, Vector3(off, 0.14, 44), Vector3(0.8, 0.22, 72), m_curb, false)

	# Highway streetlights
	for lp in [Vector3(-24, 0, -7.2), Vector3(24, 0, -7.2), Vector3(-24, 0, 7.2), Vector3(24, 0, 7.2),
			Vector3(-7.2, 0, -28), Vector3(7.2, 0, 28), Vector3(-52, 0, 7.2), Vector3(52, 0, -7.2)]:
		_add_box(root, lp + Vector3(0, 3.4, 0), Vector3(0.22, 6.8, 0.22), m_steel, true, 1)
		_add_box(root, lp + Vector3(0, 6.6, 0.8 if lp.z < 0 else -0.8), Vector3(0.24, 0.22, 1.8), m_steel, false)
		var bulb := _add_box(root, lp + Vector3(0, 6.45, 1.4 if lp.z < 0 else -1.4), Vector3(0.5, 0.2, 0.6), m_lamp_bulb, false)
		night_lamps.append(bulb)

	# Helper: REAL 3D House with doors, interior floor, brick/plaster walls, pitched roof
	var add_house := func(cx: float, cz: float, w: float, d: float, wall_mat: Material, roof_mat: Material, label: String, open_sides: Array):
		var h := 3.8
		var t := 0.45
		var door_w := 2.9
		# Dirt apron outside + tiled floor inside
		_add_box(root, Vector3(cx, 0.02, cz), Vector3(w + 5.0, 0.04, d + 5.0), m_dirt, false)
		_add_box(root, Vector3(cx, 0.08, cz), Vector3(w, 0.14, d), m_floor, false)
		# Build 4 walls with doorway gaps
		for side in ["north", "south", "west", "east"]:
			var is_open: bool = side in open_sides
			if side == "north" or side == "south":
				var z := cz + (-d * 0.5 if side == "north" else d * 0.5)
				if is_open:
					var seg := (w - door_w) * 0.5
					_add_box(root, Vector3(cx - (door_w + seg) * 0.5, h * 0.5, z), Vector3(seg, h, t), wall_mat, true, 1)
					_add_box(root, Vector3(cx + (door_w + seg) * 0.5, h * 0.5, z), Vector3(seg, h, t), wall_mat, true, 1)
					_add_box(root, Vector3(cx, h - 0.55, z), Vector3(door_w, 1.1, t), wall_mat, true, 1) # Lintel above door
				else:
					_add_box(root, Vector3(cx, h * 0.5, z), Vector3(w, h, t), wall_mat, true, 1)
			else:
				var x := cx + (-w * 0.5 if side == "west" else w * 0.5)
				if is_open:
					var seg := (d - door_w) * 0.5
					_add_box(root, Vector3(x, h * 0.5, cz - (door_w + seg) * 0.5), Vector3(t, h, seg), wall_mat, true, 1)
					_add_box(root, Vector3(x, h * 0.5, cz + (door_w + seg) * 0.5), Vector3(t, h, seg), wall_mat, true, 1)
					_add_box(root, Vector3(x, h - 0.55, cz), Vector3(t, 1.1, door_w), wall_mat, true, 1)
				else:
					_add_box(root, Vector3(x, h * 0.5, cz), Vector3(t, h, d), wall_mat, true, 1)

		# Overhanging flat/pitched roof slab (protects from bombing!)
		_add_box(root, Vector3(cx, h + 0.25, cz), Vector3(w + 1.4, 0.45, d + 1.4), roof_mat, true, 1)
		_add_box(root, Vector3(cx, h + 0.85, cz), Vector3(w * 0.68, 0.8, d * 0.68), roof_mat, false)

		shelters.append({"type": "house", "label": label, "rect": Rect2(cx - w * 0.5, cz - d * 0.5, w, d)})
		loot_spawns.append(Vector3(cx - 2.0, 0.5, cz - 1.2))
		loot_spawns.append(Vector3(cx + 2.2, 0.5, cz + 1.2))

	# Helper: REAL 3D Parked City Bus (walk inside through open side door!)
	var add_bus := func(cx: float, cz: float, horiz: bool, paint: Color):
		var bus_root := Node3D.new()
		bus_root.position = Vector3(cx, 0, cz)
		bus_root.rotation.y = 0.0 if horiz else PI * 0.5
		root.add_child(bus_root)

		var m_paint := _color_mat(paint, 0.48, 0.25)
		var l := 11.4
		var w := 3.2
		# Floor & Roof
		_add_box(bus_root, Vector3(0, 0.45, 0), Vector3(l, 0.25, w), m_floor, false)
		_add_box(bus_root, Vector3(0, 3.35, 0), Vector3(l + 0.2, 0.28, w + 0.1), m_paint, true, 1)
		# Front & back walls + glass windshield
		_add_box(bus_root, Vector3(-l * 0.5, 1.3, 0), Vector3(0.3, 1.6, w), m_paint, true, 1)
		_add_box(bus_root, Vector3(l * 0.5, 1.3, 0), Vector3(0.3, 1.6, w), m_paint, true, 1)
		_add_box(bus_root, Vector3(-l * 0.5, 2.55, 0), Vector3(0.18, 1.2, w - 0.3), m_glass, false)
		_add_box(bus_root, Vector3(l * 0.5, 2.55, 0), Vector3(0.18, 1.2, w - 0.3), m_glass, false)
		# Side lower panels with wide center open doorway!
		for sz_sign in [-1.0, 1.0]:
			var z: float = float(sz_sign) * (w * 0.5)
			_add_box(bus_root, Vector3(-3.6, 1.3, z), Vector3(4.2, 1.5, 0.25), m_paint, true, 1)
			_add_box(bus_root, Vector3(3.6, 1.3, z), Vector3(4.2, 1.5, 0.25), m_paint, true, 1)
			_add_box(bus_root, Vector3(-3.6, 2.6, z), Vector3(4.0, 1.1, 0.14), m_glass, false)
			_add_box(bus_root, Vector3(3.6, 2.6, z), Vector3(4.0, 1.1, 0.14), m_glass, false)
		# 6 tires
		for wx in [-3.8, 0.0, 3.8]:
			for wz in [-w * 0.52, w * 0.52]:
				_add_box(bus_root, Vector3(wx, 0.52, wz), Vector3(1.1, 1.0, 0.42), m_tire, false)

		var r := Rect2(cx - l * 0.5, cz - w * 0.5, l, w) if horiz else Rect2(cx - w * 0.5, cz - l * 0.5, w, l)
		shelters.append({"type": "bus", "label": "BUS", "rect": r})
		loot_spawns.append(Vector3(cx, 0.7, cz))

	# Helper: REAL 3D Car / SUV shelter
	var add_car := func(cx: float, cz: float, horiz: bool, paint: Color):
		var cr := Node3D.new()
		cr.position = Vector3(cx, 0, cz)
		cr.rotation.y = 0.0 if horiz else PI * 0.5
		root.add_child(cr)
		var m_p := _color_mat(paint, 0.42, 0.35)
		_add_box(cr, Vector3(0, 0.65, 0), Vector3(5.6, 0.9, 2.8), m_p, true, 1)
		_add_box(cr, Vector3(0, 2.25, 0), Vector3(3.6, 0.22, 2.6), m_p, true, 1)
		_add_box(cr, Vector3(-1.7, 1.55, 0), Vector3(0.16, 1.1, 2.3), m_glass, false)
		_add_box(cr, Vector3(1.7, 1.55, 0), Vector3(0.16, 1.1, 2.3), m_glass, false)
		for wx in [-1.8, 1.8]:
			for wz in [-1.42, 1.42]:
				_add_box(cr, Vector3(wx, 0.4, wz), Vector3(0.82, 0.8, 0.32), m_tire, false)
		var r := Rect2(cx - 2.8, cz - 1.5, 5.6, 3.0) if horiz else Rect2(cx - 1.5, cz - 2.8, 3.0, 5.6)
		shelters.append({"type": "car", "label": "CAR", "rect": r})
		loot_spawns.append(Vector3(cx + (0.0 if horiz else 2.2), 0.5, cz + (2.2 if horiz else 0.0)))

	# Helper: Open-sided 3D Bus Stop Shed / Chhatri / Petrol Canopy
	var add_shed := func(cx: float, cz: float, w: float, d: float, h: float, label: String, roof_tint: Color):
		_add_box(root, Vector3(cx, 0.05, cz), Vector3(w + 0.6, 0.1, d + 0.6), m_curb, false)
		var mr := _load_mat("tin_roof", Vector3(3, 2, 1), 0.68, roof_tint)
		_add_box(root, Vector3(cx, h, cz), Vector3(w + 0.8, 0.24, d + 0.8), mr, true, 1)
		for px in [-w * 0.45, w * 0.45]:
			for pz in [-d * 0.45, d * 0.45]:
				_add_box(root, Vector3(cx + px, h * 0.5, cz + pz), Vector3(0.28, h, 0.28), m_steel, true, 1)
		# Waiting bench inside bus stop
		if label == "BUS STOP":
			_add_box(root, Vector3(cx, 0.48, cz - d * 0.28), Vector3(w * 0.55, 0.14, 0.6), m_crate, false)
		shelters.append({"type": "shed", "label": label, "rect": Rect2(cx - w * 0.5, cz - d * 0.5, w, d)})
		loot_spawns.append(Vector3(cx, 0.5, cz))

	# Helper: Realistic layered 3D Tree
	var add_tree := func(pos: Vector3, scale_f: float):
		_add_box(root, pos + Vector3(0, 2.0 * scale_f, 0), Vector3(0.7 * scale_f, 4.0 * scale_f, 0.7 * scale_f), m_bark, true, 1)
		for tier in [[Vector3(0, 4.5, 0), 2.7], [Vector3(0.5, 5.9, -0.3), 2.0], [Vector3(-0.3, 7.0, 0.2), 1.35]]:
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = float(tier[1]) * scale_f
			sm.height = float(tier[1]) * 1.45 * scale_f
			sm.radial_segments = 8
			sm.rings = 5
			mi.mesh = sm
			mi.material_override = m_leaves
			mi.position = pos + tier[0] * scale_f
			root.add_child(mi)

	# ---- CENTRAL HIGHWAY BUS STAND ----
	add_bus.call(-14.0, -2.5, true, Color(0.92, 0.70, 0.12))
	add_bus.call(15.0, 2.6, true, Color(0.18, 0.48, 0.78))
	add_shed.call(-14.0, -10.5, 9.0, 5.2, 3.4, "BUS STOP", Color(0.85, 0.95, 0.92))
	add_shed.call(15.0, 10.5, 9.0, 5.2, 3.4, "BUS STOP", Color(0.98, 0.85, 0.78))
	add_car.call(-1.5, -18.0, false, Color(0.76, 0.18, 0.18))
	add_car.call(3.2, 18.0, true, Color(0.22, 0.62, 0.36))

	# ---- NW COLONY (Houses + Chhatri) ----
	add_house.call(-38.0, -34.0, 13.0, 10.0, m_brick, m_roof, "HOUSE", ["south", "east"])
	add_house.call(-18.0, -48.0, 12.0, 9.5, m_plaster, m_tin, "HOUSE", ["south", "west"])
	add_shed.call(-24.0, -22.0, 7.0, 6.0, 3.2, "CHHATRI", Color(0.98, 0.78, 0.56))
	add_car.call(-46.0, -14.0, true, Color(0.86, 0.86, 0.88))

	# ---- NE BAZAAR (Houses + Clinic + Bus) ----
	add_house.call(34.0, -34.0, 14.0, 10.0, m_brick, m_roof, "BAZAAR", ["south", "west", "east"])
	add_house.call(54.0, -22.0, 11.5, 9.5, m_plaster, m_tin, "CLINIC", ["west", "south"])
	add_shed.call(34.0, -15.5, 8.5, 5.8, 3.3, "CHHATRI", Color(0.76, 0.90, 0.98))
	add_bus.call(56.0, -44.0, false, Color(0.82, 0.24, 0.22))

	# ---- SW CAMP (Depot + House + Chhatri) ----
	add_house.call(-36.0, 34.0, 13.0, 10.0, m_plaster, m_roof, "DEPOT", ["north", "east"])
	add_house.call(-54.0, 18.0, 11.0, 9.0, m_brick, m_tin, "HUT", ["east", "south"])
	add_shed.call(-18.0, 32.0, 7.5, 6.2, 3.2, "CHHATRI", Color(0.96, 0.74, 0.82))
	add_car.call(-34.0, 15.0, true, Color(0.24, 0.42, 0.76))

	# ---- SE DHABA & PETROL PUMP ----
	add_shed.call(26.0, 22.0, 13.0, 7.5, 4.4, "PETROL PUMP", Color(1.0, 0.74, 0.72))
	_add_box(root, Vector3(23.0, 1.0, 22.0), Vector3(1.1, 2.0, 0.8), _color_mat(Color(0.88, 0.22, 0.20)), true, 1)
	_add_box(root, Vector3(29.0, 1.0, 22.0), Vector3(1.1, 2.0, 0.8), _color_mat(Color(0.88, 0.22, 0.20)), true, 1)
	add_house.call(44.0, 36.0, 13.5, 10.0, m_brick, m_roof, "DHABA", ["north", "west", "south"])
	add_car.call(44.0, 16.0, false, Color(0.86, 0.56, 0.16))
	add_bus.call(24.0, 48.0, true, Color(0.92, 0.72, 0.16))

	# Extra crates (tactical cover!) & trees
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261225
	for i in range(44):
		var px := rng.randf_range(-72.0, 72.0)
		var pz := rng.randf_range(-72.0, 72.0)
		if absf(px) < 10.0 or absf(pz) < 10.0:
			continue
		var near_sh := false
		for sh in shelters:
			if sh["rect"].grow(4.5).has_point(Vector2(px, pz)):
				near_sh = true
				break
		if near_sh:
			continue
		if i % 3 == 0:
			var sc := rng.randf_range(0.9, 1.35)
			_add_box(root, Vector3(px, 0.9 * sc, pz), Vector3(1.8 * sc, 1.8 * sc, 1.8 * sc), m_crate, true, 1, rng.randf_range(0, PI))
			if i % 6 == 0:
				loot_spawns.append(Vector3(px + 2.0, 0.5, pz))
		else:
			add_tree.call(Vector3(px, 0, pz), rng.randf_range(0.85, 1.35))

	# 6 evenly spaced team spawn points (near safe shelters!)
	var spawn_anchors: Array[Vector3] = [
		Vector3(-28, 0.2, -24),  # Team 0: Blue (NW near Chhatri & House)
		Vector3(28, 0.2, -22),   # Team 1: Red (NE near Bazaar)
		Vector3(-28, 0.2, 24),   # Team 2: Gold (SW near Depot)
		Vector3(34, 0.2, 28),    # Team 3: Violet (SE near Petrol/Dhaba)
		Vector3(0, 0.2, -52),    # Team 4: Coral (North)
		Vector3(0, 0.2, 52),     # Team 5: Mint (South)
	]

	return {
		"shelters": shelters,
		"roads": roads,
		"spawn_anchors": spawn_anchors,
		"loot_spawns": loot_spawns,
		"night_lamps": night_lamps,
	}
