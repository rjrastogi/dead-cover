extends RefCounted
## Realistic PUBG/BGMI-style sculpted 3D Soldiers & creepy Zombies with PBR normal maps,
## anatomical tapered proportions, authentic military camo + subtle team armband, and contact shadows!

class_name ModelFactory3D

static func _load_pbr(tex_name: String, rough: float = 0.88, metal: float = 0.04, tint: Color = Color.WHITE, uv_scale: Vector3 = Vector3(1, 1, 1), n_scale: float = 1.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = metal
	var p := "res://assets/textures/%s.png" % tex_name
	if ResourceLoader.exists(p):
		m.albedo_texture = load(p)
		m.uv1_scale = uv_scale
	var np := "res://assets/textures/%s_normal.png" % tex_name
	if ResourceLoader.exists(np):
		m.normal_enabled = true
		m.normal_texture = load(np)
		m.normal_scale = n_scale
	return m


static func _mat(c: Color, rough: float = 0.72, metal: float = 0.08, emissive: bool = false, em_mult: float = 1.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emissive:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = em_mult
	return m


static func _taper(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, segs: int = 14, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 2
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _cap(parent: Node3D, pos: Vector3, rad: float, h: float, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = rad
	cm.height = h
	cm.radial_segments = 14
	cm.rings = 6
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _sph(parent: Node3D, pos: Vector3, rad: float, mat: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func _add_contact_shadow(root: Node3D, rad: float = 0.56) -> void:
	var sh := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = rad
	dm.bottom_radius = rad
	dm.height = 0.015
	dm.radial_segments = 14
	sh.mesh = dm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.02, 0.02, 0.02, 0.42)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh.material_override = m
	sh.position.y = 0.02
	root.add_child(sh)


static func build_soldier(team_col: Color, is_player: bool) -> Dictionary:
	var root := Node3D.new()
	_add_contact_shadow(root, 0.58)

	# Authentic tactical PBR materials (NO garish neon plastic toy colors!)
	var m_uniform := _load_pbr("camo_uniform", 0.92, 0.0, Color.WHITE, Vector3(1.5, 1.5, 1), 1.3)
	var m_vest := _load_pbr("tactical_vest", 0.86, 0.04, Color.WHITE, Vector3(1.2, 1.2, 1), 1.5)
	var m_skin := _load_pbr("skin_realistic", 0.78, 0.0, Color.WHITE, Vector3(1, 1, 1), 0.3)
	var m_gun := _load_pbr("gun_metal", 0.38, 0.72, Color.WHITE, Vector3(1, 1, 1), 1.0)
	var m_helm := _mat(Color(0.20, 0.23, 0.18), 0.56, 0.16)
	var m_boot := _mat(Color(0.11, 0.09, 0.08), 0.84, 0.05)
	var m_leather := _mat(Color(0.18, 0.14, 0.10), 0.78, 0.05)
	var m_pack := _mat(Color(0.26, 0.22, 0.16), 0.92, 0.02)
	var m_glove := _mat(Color(0.14, 0.14, 0.13), 0.85, 0.05)
	var m_visor := _mat(Color(0.06, 0.09, 0.11), 0.14, 0.65)
	var m_team := _mat(team_col, 0.62, 0.05) # Used ONLY for armband, helmet stripe & small marker!

	var body := Node3D.new()
	root.add_child(body)

	# Sculpted two-segment articulated legs (thigh -> knee pad -> shin -> boot)
	var leg_l := _build_leg(body, -0.155, m_uniform, m_boot, m_leather)
	var leg_r := _build_leg(body, 0.155, m_uniform, m_boot, m_leather)

	# Pelvis & tactical utility belt
	_taper(body, Vector3(0, 0.92, 0), 0.20, 0.19, 0.20, m_uniform, 14)
	_taper(body, Vector3(0, 0.96, 0), 0.215, 0.215, 0.08, m_leather, 14)
	_sph(body, Vector3(0.22, 0.95, 0), 0.075, m_leather, Vector3(0.7, 1.0, 1.1)) # Hip holster/pouch

	# Tapered chest/ribcage torso + Kevlar Plate Carrier Vest (NO cubes!)
	var torso := _taper(body, Vector3(0, 1.24, 0), 0.245, 0.185, 0.56, m_uniform, 16)
	torso.scale = Vector3(1.12, 1.0, 0.78)
	var vest := _taper(torso, Vector3(0, 0.02, 0), 0.25, 0.225, 0.44, m_vest, 14)
	vest.scale = Vector3(1.02, 1.0, 1.06)
	# Curved chest ammo pouches & shoulder pads
	for px in [-0.11, 0.0, 0.11]:
		_cap(torso, Vector3(px, -0.08, -0.22), 0.048, 0.16, m_pack)
	# Subtle team-colored patch across chest strap
	_taper(torso, Vector3(0, 0.12, -0.235), 0.055, 0.055, 0.04, m_team, 10, Vector3(PI * 0.5, 0, 0))

	# Contoured Level-2 Backpack + Bedroll cylinder
	var pack := _cap(torso, Vector3(0, 0.04, 0.26), 0.18, 0.48, m_pack)
	pack.scale = Vector3(1.08, 1.0, 0.65)
	_taper(torso, Vector3(0, -0.20, 0.30), 0.068, 0.068, 0.38, m_leather, 10, Vector3(0, 0, PI * 0.5))

	# Shoulders (rounded!)
	_sph(body, Vector3(-0.27, 1.44, 0), 0.11, m_uniform)
	_sph(body, Vector3(0.27, 1.44, 0), 0.11, m_uniform)
	# Team armband on left shoulder!
	_taper(body, Vector3(-0.28, 1.38, 0), 0.095, 0.095, 0.07, m_team, 12)

	# Neck + Sculpted Natural Head + Level-2 Rounded Combat Helmet + Goggles
	_taper(body, Vector3(0, 1.56, 0), 0.085, 0.10, 0.16, m_skin, 12)
	var head := _sph(body, Vector3(0, 1.72, 0.01), 0.16, m_skin, Vector3(0.94, 1.08, 1.02))
	# Subtle nose/brow & chin structure
	_sph(head, Vector3(0, -0.02, -0.145), 0.028, m_skin, Vector3(0.8, 1.0, 1.2))
	# Curved dark Level-2 Kevlar Helmet
	var helm := _sph(head, Vector3(0, 0.065, 0.015), 0.188, m_helm, Vector3(1.03, 0.80, 1.12))
	# Subtle team color stripe band around helmet rim
	_taper(helm, Vector3(0, -0.05, 0), 0.190, 0.192, 0.036, m_team, 16)
	# Tinted curved tactical goggles
	var goggles := _taper(head, Vector3(0, 0.03, -0.12), 0.14, 0.14, 0.065, m_visor, 14)
	goggles.scale = Vector3(1.0, 1.0, 0.56)

	# Articulated Weapon Pivot (Realistic Cylindrical M416 / AKM!)
	var gun_pivot := Node3D.new()
	gun_pivot.position = Vector3(0.28, 1.34, -0.14)
	body.add_child(gun_pivot)

	# Right arm gripping trigger
	_cap(gun_pivot, Vector3(0.01, -0.04, -0.14), 0.068, 0.42, m_uniform, Vector3(PI * 0.48, 0, 0))
	_sph(gun_pivot, Vector3(0.0, -0.05, -0.28), 0.055, m_glove)
	# Left support arm reaching across to foregrip
	_cap(gun_pivot, Vector3(-0.24, -0.06, -0.28), 0.065, 0.52, m_uniform, Vector3(PI * 0.48, -0.82, 0))
	_sph(gun_pivot, Vector3(-0.02, -0.06, -0.50), 0.055, m_glove)

	# Sculpted M416/AKM Rifle
	_taper(gun_pivot, Vector3(0, -0.02, 0.16), 0.032, 0.058, 0.34, m_leather, 10, Vector3(PI * 0.5, 0, 0)) # Buttstock
	_taper(gun_pivot, Vector3(0, 0.02, -0.22), 0.045, 0.048, 0.46, m_gun, 10, Vector3(PI * 0.5, 0, 0))    # Receiver
	_taper(gun_pivot, Vector3(0, -0.13, -0.32), 0.032, 0.028, 0.25, m_gun, 8, Vector3(0.24, 0, 0))        # Curved Mag
	_taper(gun_pivot, Vector3(0, 0.01, -0.56), 0.034, 0.038, 0.28, m_leather, 10, Vector3(PI * 0.5, 0, 0))# Foregrip shroud
	_taper(gun_pivot, Vector3(0, 0.025, -0.82), 0.017, 0.020, 0.42, m_gun, 10, Vector3(PI * 0.5, 0, 0))   # Barrel
	_taper(gun_pivot, Vector3(0, 0.025, -1.03), 0.024, 0.024, 0.06, m_gun, 10, Vector3(PI * 0.5, 0, 0))   # Muzzle brake
	_taper(gun_pivot, Vector3(0, 0.095, -0.18), 0.028, 0.028, 0.14, m_gun, 10, Vector3(PI * 0.5, 0, 0))   # Scope tube
	var muzzle := _sph(gun_pivot, Vector3(0, 0.025, -1.10), 0.13, _mat(Color(1.0, 0.82, 0.24), 0.1, 0.0, true, 3.6))
	muzzle.visible = false

	# Small crisp floating team diamond (for easy friend/foe readability without neon toy body)
	var marker := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.11
	dm.bottom_radius = 0.01
	dm.height = 0.18
	dm.radial_segments = 6
	marker.mesh = dm
	marker.material_override = _mat(team_col, 0.2, 0.0, true, 1.8)
	marker.position = Vector3(0, 2.26, 0)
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


static func _build_leg(parent: Node3D, x_off: float, m_uniform: Material, m_boot: Material, m_pad: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(x_off, 0.86, 0)
	parent.add_child(pivot)
	_taper(pivot, Vector3(0, -0.20, 0), 0.115, 0.092, 0.42, m_uniform, 12) # Thigh
	_sph(pivot, Vector3(0, -0.42, -0.04), 0.088, m_pad, Vector3(0.95, 1.0, 0.65)) # Knee pad
	_taper(pivot, Vector3(0, -0.62, 0), 0.085, 0.072, 0.40, m_uniform, 12) # Shin
	var boot := _cap(pivot, Vector3(0, -0.80, -0.045), 0.078, 0.24, m_boot, Vector3(PI * 0.5, 0, 0))
	boot.scale = Vector3(1.0, 1.0, 0.82)
	return pivot


static func build_zombie() -> Dictionary:
	var root := Node3D.new()
	_add_contact_shadow(root, 0.52)

	var m_tatter := _load_pbr("zombie_clothes", 0.96, 0.0, Color.WHITE, Vector3(1.5, 1.5, 1))
	var m_skin := _load_pbr("zombie_skin", 0.86, 0.0, Color.WHITE, Vector3(1.4, 1.4, 1), 1.6)
	var m_socket := _mat(Color(0.05, 0.03, 0.03), 0.95)
	var m_eye := _mat(Color(0.95, 0.85, 0.24), 0.1, 0.0, true, 2.2)

	var body := Node3D.new()
	root.add_child(body)

	var leg_l := Node3D.new()
	leg_l.position = Vector3(-0.15, 0.84, 0)
	body.add_child(leg_l)
	_taper(leg_l, Vector3(0, -0.40, 0), 0.095, 0.068, 0.80, m_tatter, 10)

	var leg_r := Node3D.new()
	leg_r.position = Vector3(0.15, 0.84, 0)
	body.add_child(leg_r)
	_taper(leg_r, Vector3(0, -0.40, 0), 0.095, 0.068, 0.80, m_tatter, 10)

	# Gaunt hunched torso
	var torso := _taper(body, Vector3(0, 1.22, -0.05), 0.23, 0.16, 0.62, m_tatter, 12, Vector3(-0.22, 0, 0))
	torso.scale = Vector3(1.06, 1.0, 0.72)

	# Bony clawing arms (punja!)
	var arm_l := Node3D.new()
	arm_l.position = Vector3(-0.30, 1.38, -0.08)
	body.add_child(arm_l)
	_cap(arm_l, Vector3(0, 0, -0.34), 0.060, 0.68, m_skin, Vector3(PI * 0.5, 0, 0))
	_sph(arm_l, Vector3(0, -0.02, -0.70), 0.065, m_skin, Vector3(0.8, 0.7, 1.4))

	var arm_r := Node3D.new()
	arm_r.position = Vector3(0.30, 1.38, -0.08)
	body.add_child(arm_r)
	_cap(arm_r, Vector3(0, 0, -0.34), 0.060, 0.68, m_skin, Vector3(PI * 0.5, 0, 0))
	_sph(arm_r, Vector3(0, -0.02, -0.70), 0.065, m_skin, Vector3(0.8, 0.7, 1.4))

	# Realistic gaunt decaying head (sunken dark eye sockets + faint eerie pupils, NO cartoon red cube!)
	var head := _sph(body, Vector3(0, 1.72, -0.14), 0.185, m_skin, Vector3(0.92, 1.12, 1.02))
	_sph(head, Vector3(0, -0.13, -0.04), 0.11, m_skin, Vector3(0.82, 0.9, 1.0)) # Crooked jaw
	_sph(head, Vector3(-0.075, 0.03, -0.16), 0.045, m_socket)
	_sph(head, Vector3(0.075, 0.03, -0.16), 0.045, m_socket)
	_sph(head, Vector3(-0.075, 0.03, -0.195), 0.018, m_eye)
	_sph(head, Vector3(0.075, 0.03, -0.195), 0.018, m_eye)
	_sph(head, Vector3(0, -0.10, -0.15), 0.055, m_socket, Vector3(1.1, 0.7, 0.5)) # Open snarling mouth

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
	cm.top_radius = 0.62
	cm.bottom_radius = 0.62
	cm.height = 0.04
	ring.mesh = cm
	ring.material_override = _mat(Color(col.r, col.g, col.b, 0.38), 0.3, 0.0, true, 1.2)
	ring.position.y = 0.04
	n.add_child(ring)

	match kind:
		"medkit":
			_cap(n, Vector3(0, 0.38, 0), 0.20, 0.52, _mat(Color(0.94, 0.96, 0.96), 0.45), Vector3(0, 0, PI * 0.5))
		"antidote":
			_taper(n, Vector3(0, 0.44, 0), 0.13, 0.13, 0.56, _mat(col, 0.2, 0.1, true, 1.6), 12)
			_taper(n, Vector3(0, 0.75, 0), 0.10, 0.10, 0.10, _mat(Color.WHITE, 0.3), 10)
		"food":
			_sph(n, Vector3(0, 0.36, 0), 0.24, _mat(Color(0.86, 0.20, 0.16), 0.42))
		"ammo":
			_taper(n, Vector3(0, 0.32, 0), 0.24, 0.24, 0.34, _mat(Color(0.28, 0.34, 0.20), 0.8), 8)
		"vest":
			_taper(n, Vector3(0, 0.48, 0), 0.25, 0.23, 0.54, _mat(col, 0.72), 12)
		_:
			_taper(n, Vector3(0, 0.44, 0), 0.05, 0.05, 0.98, _mat(Color(0.14, 0.15, 0.17), 0.35, 0.7), 10, Vector3(PI * 0.5, 0, 0))
	return n
