extends RefCounted
## Detailed PUBG/COD-style articulated Capsule 3D Soldiers, creepy Zombies, realistic weapons & loot.

class_name ModelFactory3D

static func _mat(c: Color, rough: float = 0.65, metal: float = 0.08, emissive: bool = false, em_mult: float = 1.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emissive:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = em_mult
	return m


static func _cap(parent: Node3D, pos: Vector3, rad: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = rad
	cm.height = h
	cm.radial_segments = 10
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _sph(parent: Node3D, pos: Vector3, rad: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func build_soldier(team_col: Color, is_player: bool) -> Dictionary:
	var root := Node3D.new()
	var m_camo := _mat(Color(0.24, 0.28, 0.20), 0.90)
	var m_pants := _mat(Color(0.20, 0.22, 0.18), 0.92)
	var m_vest := _mat(team_col.darkened(0.18), 0.72, 0.12)
	var m_helm := _mat(team_col.darkened(0.28), 0.55, 0.22)
	var m_skin := _mat(Color(0.76, 0.56, 0.42), 0.80)
	var m_boot := _mat(Color(0.11, 0.10, 0.09), 0.88)
	var m_pack := _mat(Color(0.28, 0.24, 0.18), 0.92)
	var m_gun := _mat(Color(0.13, 0.14, 0.16), 0.36, 0.70)
	var m_wood := _mat(Color(0.42, 0.24, 0.12), 0.78)
	var m_visor := _mat(Color(0.08, 0.10, 0.12), 0.18, 0.55)

	var body := Node3D.new()
	root.add_child(body)

	# Articulated capsule legs + boots
	var leg_l := Node3D.new()
	leg_l.position = Vector3(-0.18, 0.86, 0)
	body.add_child(leg_l)
	_cap(leg_l, Vector3(0, -0.38, 0), 0.13, 0.78, m_pants)
	_box(leg_l, Vector3(0, -0.78, -0.06), Vector3(0.20, 0.16, 0.34), m_boot)

	var leg_r := Node3D.new()
	leg_r.position = Vector3(0.18, 0.86, 0)
	body.add_child(leg_r)
	_cap(leg_r, Vector3(0, -0.38, 0), 0.13, 0.78, m_pants)
	_box(leg_r, Vector3(0, -0.78, -0.06), Vector3(0.20, 0.16, 0.34), m_boot)

	# Torso + Tactical Armor Vest + Pouches + Level-2 Backpack!
	var torso := _cap(body, Vector3(0, 1.22, 0), 0.28, 0.78, m_camo)
	_box(torso, Vector3(0, 0.04, 0), Vector3(0.56, 0.54, 0.36), m_vest)
	_box(torso, Vector3(-0.14, -0.10, -0.20), Vector3(0.16, 0.18, 0.08), m_pack)
	_box(torso, Vector3(0.14, -0.10, -0.20), Vector3(0.16, 0.18, 0.08), m_pack)
	# Backpack (PUBG iconic look!)
	_box(torso, Vector3(0, 0.04, 0.28), Vector3(0.42, 0.50, 0.22), m_pack)
	_box(torso, Vector3(0, -0.12, 0.38), Vector3(0.32, 0.20, 0.10), m_vest)

	# Neck + Rounded Head + Tactical Helmet + Goggles
	var head := _sph(body, Vector3(0, 1.76, 0), 0.21, m_skin)
	var helm := _sph(head, Vector3(0, 0.07, 0.01), 0.24, m_helm)
	helm.scale = Vector3(1.06, 0.78, 1.12)
	_box(head, Vector3(0, 0.02, -0.20), Vector3(0.28, 0.09, 0.08), m_visor) # Tactical goggles!

	# Shoulders & Gun Pivot (Detailed AKM-style Assault Rifle!)
	var gun_pivot := Node3D.new()
	gun_pivot.position = Vector3(0.32, 1.32, -0.16)
	body.add_child(gun_pivot)

	# Right arm holding grip
	var arm_r := _cap(gun_pivot, Vector3(0.02, -0.02, -0.12), 0.09, 0.44, m_camo)
	arm_r.rotation.x = PI * 0.48
	# Left support arm angled to foregrip
	var arm_l := _cap(gun_pivot, Vector3(-0.34, -0.04, -0.32), 0.085, 0.56, m_camo)
	arm_l.rotation = Vector3(PI * 0.48, -0.78, 0)

	# Rifle assembly: stock + receiver + curved mag + barrel + optic
	_box(gun_pivot, Vector3(0, -0.02, 0.14), Vector3(0.07, 0.12, 0.32), m_wood)          # Stock
	_box(gun_pivot, Vector3(0, 0.02, -0.20), Vector3(0.085, 0.13, 0.46), m_gun)          # Receiver
	_box(gun_pivot, Vector3(0, -0.12, -0.28), Vector3(0.06, 0.24, 0.10), m_gun, Vector3(0.25, 0, 0)) # Magazine
	_box(gun_pivot, Vector3(0, 0.00, -0.54), Vector3(0.07, 0.09, 0.24), m_wood)          # Foregrip
	_box(gun_pivot, Vector3(0, 0.03, -0.74), Vector3(0.04, 0.04, 0.42), m_gun)           # Barrel
	_box(gun_pivot, Vector3(0, 0.10, -0.18), Vector3(0.06, 0.06, 0.14), m_gun)           # Red-dot scope!
	var muzzle := _sph(gun_pivot, Vector3(0, 0.03, -1.00), 0.14, _mat(Color(1.0, 0.85, 0.28), 0.1, 0.0, true, 3.2))
	muzzle.visible = false

	# Subtle floating chevron above teammates/enemies
	var marker := MeshInstance3D.new()
	var mm := CylinderMesh.new()
	mm.top_radius = 0.16
	mm.bottom_radius = 0.01
	mm.height = 0.24
	marker.mesh = mm
	marker.material_override = _mat(team_col, 0.3, 0.0, true, 1.5)
	marker.position = Vector3(0, 2.38, 0)
	marker.visible = not is_player
	root.add_child(marker)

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
	var m_tatter := _mat(Color(0.20, 0.24, 0.22), 0.94)
	var m_skin := _mat(Color(0.36, 0.50, 0.34), 0.90)
	var m_socket := _mat(Color(0.06, 0.04, 0.04), 0.9)
	var m_eye := _mat(Color(1.0, 0.88, 0.16), 0.1, 0.0, true, 2.8)
	var m_weak := _mat(Color(1.0, 0.20, 0.16), 0.2, 0.0, true, 2.2)

	var body := Node3D.new()
	root.add_child(body)

	var leg_l := Node3D.new()
	leg_l.position = Vector3(-0.18, 0.82, 0)
	body.add_child(leg_l)
	_cap(leg_l, Vector3(0, -0.38, 0), 0.12, 0.76, m_tatter)

	var leg_r := Node3D.new()
	leg_r.position = Vector3(0.18, 0.82, 0)
	body.add_child(leg_r)
	_cap(leg_r, Vector3(0, -0.38, 0), 0.12, 0.76, m_tatter)

	# Hunched torso
	var torso := _cap(body, Vector3(0, 1.18, -0.06), 0.27, 0.74, m_tatter)
	torso.rotation.x = -0.18

	# Outstretched claw arms (punja!)
	var arm_l := Node3D.new()
	arm_l.position = Vector3(-0.36, 1.38, -0.08)
	body.add_child(arm_l)
	var al_m := _cap(arm_l, Vector3(0, 0, -0.38), 0.085, 0.72, m_skin)
	al_m.rotation.x = PI * 0.5

	var arm_r := Node3D.new()
	arm_r.position = Vector3(0.36, 1.38, -0.08)
	body.add_child(arm_r)
	var ar_m := _cap(arm_r, Vector3(0, 0, -0.38), 0.085, 0.72, m_skin)
	ar_m.rotation.x = PI * 0.5

	# DISTINCT SCARY 3D HEAD (HEADSHOT ONLY target!)
	var head := _sph(body, Vector3(0, 1.78, -0.14), 0.25, m_skin)
	_box(head, Vector3(-0.09, 0.04, -0.22), Vector3(0.09, 0.08, 0.04), m_socket)
	_box(head, Vector3(0.09, 0.04, -0.22), Vector3(0.09, 0.08, 0.04), m_socket)
	_sph(head, Vector3(-0.09, 0.04, -0.24), 0.032, m_eye)
	_sph(head, Vector3(0.09, 0.04, -0.24), 0.032, m_eye)
	# Subtle forehead weakspot diamond/band for clear headshot aiming!
	_box(head, Vector3(0, 0.16, -0.19), Vector3(0.14, 0.10, 0.04), m_weak)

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
		"antidote": col = Color(0.24, 0.98, 0.92)
		"food": col = Color(0.98, 0.36, 0.24)
		"ammo": col = Color(0.96, 0.78, 0.22)
		"vest": col = Color(0.32, 0.58, 0.98)
		"rifle", "smg", "shotgun": col = Color(1.0, 0.72, 0.24)

	var ring := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.65
	cm.bottom_radius = 0.65
	cm.height = 0.05
	ring.mesh = cm
	ring.material_override = _mat(Color(col.r, col.g, col.b, 0.42), 0.3, 0.0, true, 1.3)
	ring.position.y = 0.05
	n.add_child(ring)

	match kind:
		"medkit":
			_box(n, Vector3(0, 0.38, 0), Vector3(0.62, 0.40, 0.42), _mat(Color(0.96, 0.97, 0.98), 0.4))
			_box(n, Vector3(0, 0.59, 0), Vector3(0.14, 0.04, 0.30), _mat(Color(0.92, 0.18, 0.18), 0.4))
			_box(n, Vector3(0, 0.59, 0), Vector3(0.30, 0.04, 0.14), _mat(Color(0.92, 0.18, 0.18), 0.4))
		"antidote":
			_cap(n, Vector3(0, 0.44, 0), 0.16, 0.58, _mat(col, 0.2, 0.1, true, 1.8))
			_box(n, Vector3(0, 0.76, 0), Vector3(0.24, 0.10, 0.24), _mat(Color.WHITE, 0.3))
		"food":
			_sph(n, Vector3(0, 0.38, 0), 0.26, _mat(Color(0.92, 0.22, 0.18), 0.4))
		"ammo":
			_box(n, Vector3(0, 0.32, 0), Vector3(0.58, 0.36, 0.36), _mat(Color(0.30, 0.38, 0.20), 0.8))
		"vest":
			_box(n, Vector3(0, 0.48, 0), Vector3(0.56, 0.62, 0.26), _mat(col, 0.65))
		_:
			_box(n, Vector3(0, 0.44, 0), Vector3(0.12, 0.18, 1.05), _mat(Color(0.14, 0.15, 0.18), 0.35, 0.7))
			_box(n, Vector3(0, 0.48, 0), Vector3(0.14, 0.06, 0.55), _mat(col, 0.3, 0.2, true, 1.1))
	return n
