extends RefCounted
## Lightweight articulated 3D Soldiers, Zombies (distinct head target!), and Loot pickups.

class_name ModelFactory3D

static func _mat(c: Color, rough: float = 0.65, metal: float = 0.1, emissive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emissive:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.4
	return m


static func build_soldier(team_col: Color, is_player: bool) -> Dictionary:
	var root := Node3D.new()
	var m_uniform := _mat(Color(0.24, 0.27, 0.22), 0.85)
	var m_vest := _mat(team_col, 0.68, 0.15)
	var m_skin := _mat(Color(0.82, 0.62, 0.48), 0.82)
	var m_gun := _mat(Color(0.14, 0.15, 0.17), 0.42, 0.6)
	var m_boot := _mat(Color(0.12, 0.11, 0.10), 0.9)

	var body := Node3D.new()
	root.add_child(body)

	# Legs
	var leg_l := _part(body, Vector3(-0.20, 0.44, 0), Vector3(0.26, 0.88, 0.28), m_uniform)
	var leg_r := _part(body, Vector3(0.20, 0.44, 0), Vector3(0.26, 0.88, 0.28), m_uniform)
	_part(leg_l, Vector3(0, -0.38, -0.05), Vector3(0.27, 0.18, 0.36), m_boot)
	_part(leg_r, Vector3(0, -0.38, -0.05), Vector3(0.27, 0.18, 0.36), m_boot)

	# Torso + tactical vest + backpack
	var torso := _part(body, Vector3(0, 1.18, 0), Vector3(0.68, 0.72, 0.38), m_vest)
	_part(torso, Vector3(0, 0.02, 0.26), Vector3(0.48, 0.54, 0.20), m_uniform)

	# Head + tactical helmet
	var head := _part(body, Vector3(0, 1.78, 0), Vector3(0.42, 0.44, 0.42), m_skin)
	_part(head, Vector3(0, 0.16, 0), Vector3(0.48, 0.26, 0.48), m_vest)
	_part(head, Vector3(0, -0.04, -0.22), Vector3(0.24, 0.08, 0.08), _mat(Color(0.12, 0.12, 0.14), 0.4)) # Visor/glasses

	# Arms + 3D Rifle
	var gun_pivot := Node3D.new()
	gun_pivot.position = Vector3(0.32, 1.32, -0.18)
	body.add_child(gun_pivot)
	_part(gun_pivot, Vector3(0, 0, -0.38), Vector3(0.10, 0.14, 0.92), m_gun)
	_part(gun_pivot, Vector3(0, -0.12, -0.22), Vector3(0.08, 0.22, 0.12), m_gun)
	var muzzle := _part(gun_pivot, Vector3(0, 0.01, -0.92), Vector3(0.16, 0.16, 0.24), _mat(Color(1.0, 0.85, 0.28), 0.2, 0.0, true))
	muzzle.visible = false

	# Tiny team marker ring above allies/enemies (clear readability!)
	var ring := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.22
	tm.bottom_radius = 0.02
	tm.height = 0.34
	ring.mesh = tm
	ring.material_override = _mat(team_col, 0.3, 0.0, true)
	ring.position = Vector3(0, 2.55, 0)
	ring.visible = not is_player
	root.add_child(ring)

	return {
		"root": root,
		"body": body,
		"leg_l": leg_l,
		"leg_r": leg_r,
		"gun_pivot": gun_pivot,
		"muzzle": muzzle,
		"torso": torso,
		"head": head,
	}


static func build_zombie() -> Dictionary:
	var root := Node3D.new()
	var m_body := _mat(Color(0.22, 0.34, 0.22), 0.92)
	var m_skin := _mat(Color(0.42, 0.62, 0.38), 0.88)
	var m_eye := _mat(Color(1.0, 0.92, 0.18), 0.1, 0.0, true)
	var m_target := _mat(Color(1.0, 0.22, 0.18), 0.2, 0.0, true)

	var body := Node3D.new()
	root.add_child(body)

	var leg_l := _part(body, Vector3(-0.20, 0.42, 0), Vector3(0.26, 0.84, 0.26), m_body)
	var leg_r := _part(body, Vector3(0.20, 0.42, 0), Vector3(0.26, 0.84, 0.26), m_body)
	_part(body, Vector3(0, 1.15, -0.05), Vector3(0.64, 0.72, 0.36), m_body)

	# Outstretched clawing arms (punja!)
	var arm_l := _part(body, Vector3(-0.42, 1.28, -0.45), Vector3(0.18, 0.18, 0.88), m_skin)
	var arm_r := _part(body, Vector3(0.42, 1.28, -0.45), Vector3(0.18, 0.18, 0.88), m_skin)

	# DISTINCT 3D HEAD at eye level — HEADSHOT ONLY target!
	var head := _part(body, Vector3(0, 1.82, -0.10), Vector3(0.50, 0.50, 0.48), m_skin)
	_part(head, Vector3(-0.11, 0.06, -0.25), Vector3(0.10, 0.08, 0.04), m_eye)
	_part(head, Vector3(0.11, 0.06, -0.25), Vector3(0.10, 0.08, 0.04), m_eye)
	# Subtle forehead target band so players can spot headshot target even at night!
	_part(head, Vector3(0, 0.28, -0.02), Vector3(0.54, 0.06, 0.52), m_target)

	return {
		"root": root,
		"body": body,
		"leg_l": leg_l,
		"leg_r": leg_r,
		"arm_l": arm_l,
		"arm_r": arm_r,
		"head": head,
	}


static func build_loot_mesh(kind: String) -> Node3D:
	var n := Node3D.new()
	var col := Color(0.95, 0.90, 0.45)
	match kind:
		"medkit": col = Color(0.22, 0.95, 0.48)
		"antidote": col = Color(0.28, 0.98, 0.92)
		"food": col = Color(0.98, 0.36, 0.24)
		"ammo": col = Color(0.98, 0.80, 0.24)
		"vest": col = Color(0.34, 0.60, 0.98)
		"rifle", "smg", "shotgun": col = Color(1.0, 0.72, 0.24)

	var glow := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.58
	cm.bottom_radius = 0.58
	cm.height = 0.05
	glow.mesh = cm
	glow.material_override = _mat(Color(col.r, col.g, col.b, 0.55), 0.3, 0.0, true)
	glow.position.y = 0.08
	n.add_child(glow)

	_part(n, Vector3(0, 0.42, 0), Vector3(0.62, 0.38, 0.46), _mat(col, 0.35, 0.2, kind == "antidote"))
	return n


static func _part(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi
