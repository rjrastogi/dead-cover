extends RefCounted
## Lightweight map generator for Dead Cover (3200x3200).
## Contains Houses, Parked Buses, Cars, Bus Stop Sheds / Chhatri, Petrol Canopy,
## Roads, Trees, Crates, Team Spawns, and Loot Spawns.

class_name WorldData

static func build_map() -> Dictionary:
	var shelters: Array[Dictionary] = []
	var walls: Array[Rect2] = []      # Solid movement & bullet blockers
	var props: Array[Dictionary] = [] # Decorative/low-cover trees, rocks, crates
	var roads: Array[Rect2] = []
	var spawn_anchors: Array[Vector2] = []
	var loot_spawns: Array[Vector2] = []

	# Main cross highway + ring segments
	roads.append(Rect2(0, 1480, 3200, 220))    # East-West Highway
	roads.append(Rect2(1490, 0, 220, 3200))    # North-South Highway
	roads.append(Rect2(600, 620, 2000, 90))    # North lane
	roads.append(Rect2(600, 2490, 2000, 90))   # South lane

	# Helper to add house with 2 or 4 door openings
	var add_house := func(r: Rect2, roof_col: Color, label: String, open_sides: Array):
		shelters.append({
			"type": "house",
			"rect": r,
			"roof_color": roof_col,
			"label": label,
			"fade": 1.0,
		})
		var t := 16.0
		var door := 74.0
		# Top wall
		if "top" in open_sides:
			var half := (r.size.x - door) * 0.5
			walls.append(Rect2(r.position.x, r.position.y, half, t))
			walls.append(Rect2(r.position.x + half + door, r.position.y, half, t))
		else:
			walls.append(Rect2(r.position.x, r.position.y, r.size.x, t))
		# Bottom wall
		if "bottom" in open_sides:
			var half := (r.size.x - door) * 0.5
			walls.append(Rect2(r.position.x, r.end.y - t, half, t))
			walls.append(Rect2(r.position.x + half + door, r.end.y - t, half, t))
		else:
			walls.append(Rect2(r.position.x, r.end.y - t, r.size.x, t))
		# Left wall
		if "left" in open_sides:
			var half := (r.size.y - door) * 0.5
			walls.append(Rect2(r.position.x, r.position.y, t, half))
			walls.append(Rect2(r.position.x, r.position.y + half + door, t, half))
		else:
			walls.append(Rect2(r.position.x, r.position.y, t, r.size.y))
		# Right wall
		if "right" in open_sides:
			var half := (r.size.y - door) * 0.5
			walls.append(Rect2(r.end.x - t, r.position.y, t, half))
			walls.append(Rect2(r.end.x - t, r.position.y + half + door, t, half))
		else:
			walls.append(Rect2(r.end.x - t, r.position.y, t, r.size.y))

		loot_spawns.append(r.get_center() + Vector2(-42, -22))
		loot_spawns.append(r.get_center() + Vector2(44, 24))
		if r.size.x * r.size.y > 55000:
			loot_spawns.append(r.get_center())

	# Helper to add parked bus (long shelter with side doors)
	var add_bus := func(pos: Vector2, horiz: bool, body_col: Color):
		var sz := Vector2(210, 90) if horiz else Vector2(90, 210)
		var r := Rect2(pos, sz)
		shelters.append({
			"type": "bus",
			"rect": r,
			"roof_color": body_col,
			"label": "BUS",
			"fade": 1.0,
		})
		var t := 10.0
		if horiz:
			walls.append(Rect2(r.position.x, r.position.y, 12, r.size.y))
			walls.append(Rect2(r.end.x - 12, r.position.y, 12, r.size.y))
			walls.append(Rect2(r.position.x, r.position.y, 68, t))
			walls.append(Rect2(r.end.x - 68, r.position.y, 68, t))
			walls.append(Rect2(r.position.x, r.end.y - t, 68, t))
			walls.append(Rect2(r.end.x - 68, r.end.y - t, 68, t))
		else:
			walls.append(Rect2(r.position.x, r.position.y, r.size.x, 12))
			walls.append(Rect2(r.position.x, r.end.y - 12, r.size.x, 12))
			walls.append(Rect2(r.position.x, r.position.y, t, 68))
			walls.append(Rect2(r.position.x, r.end.y - 68, t, 68))
			walls.append(Rect2(r.end.x - t, r.position.y, t, 68))
			walls.append(Rect2(r.end.x - t, r.end.y - 68, t, 68))
		loot_spawns.append(r.get_center())

	# Helper to add parked car (compact shelter, open side doors)
	var add_car := func(pos: Vector2, horiz: bool, body_col: Color):
		var sz := Vector2(124, 72) if horiz else Vector2(72, 124)
		var r := Rect2(pos, sz)
		shelters.append({
			"type": "car",
			"rect": r,
			"roof_color": body_col,
			"label": "CAR",
			"fade": 1.0,
		})
		var t := 8.0
		if horiz:
			walls.append(Rect2(r.position.x, r.position.y, 14, r.size.y))
			walls.append(Rect2(r.end.x - 14, r.position.y, 14, r.size.y))
		else:
			walls.append(Rect2(r.position.x, r.position.y, r.size.x, 14))
			walls.append(Rect2(r.position.x, r.end.y - 14, r.size.x, 14))
		loot_spawns.append(r.get_center())

	# Helper to add open-sided Bus Stop Shed / Chhatri / Petrol Canopy
	var add_shed := func(r: Rect2, roof_col: Color, label: String):
		shelters.append({
			"type": "shed",
			"rect": r,
			"roof_color": roof_col,
			"label": label,
			"fade": 1.0,
		})
		# Only tiny 8x8 corner posts so players run right through!
		loot_spawns.append(r.get_center())

	# ---- CENTRAL BUS STAND ----
	add_bus.call(Vector2(1220, 1510), true, Color(0.92, 0.72, 0.16))
	add_bus.call(Vector2(1780, 1580), true, Color(0.24, 0.56, 0.86))
	add_shed.call(Rect2(1230, 1340, 180, 110), Color(0.16, 0.62, 0.58), "BUS STOP")
	add_shed.call(Rect2(1790, 1730, 180, 110), Color(0.84, 0.34, 0.24), "BUS STOP")
	add_car.call(Vector2(1530, 1280), false, Color(0.76, 0.24, 0.24))
	add_car.call(Vector2(1560, 1860), true, Color(0.28, 0.68, 0.42))

	# ---- NORTH-WEST COLONY ----
	add_house.call(Rect2(360, 320, 290, 220), Color(0.62, 0.30, 0.24), "HOUSE", ["bottom", "right"])
	add_house.call(Rect2(800, 300, 260, 210), Color(0.32, 0.46, 0.60), "HOUSE", ["bottom", "left"])
	add_house.call(Rect2(380, 820, 270, 220), Color(0.54, 0.44, 0.28), "HUT", ["top", "right"])
	add_car.call(Vector2(740, 890), true, Color(0.82, 0.82, 0.86))
	add_shed.call(Rect2(960, 920, 130, 110), Color(0.90, 0.52, 0.18), "CHHATRI")

	# ---- NORTH-EAST BAZAAR ----
	add_house.call(Rect2(2040, 310, 310, 220), Color(0.66, 0.34, 0.22), "BAZAAR", ["bottom", "left", "right"])
	add_house.call(Rect2(2540, 330, 280, 220), Color(0.38, 0.52, 0.44), "CLINIC", ["bottom", "left"])
	add_shed.call(Rect2(2150, 820, 220, 140), Color(0.22, 0.54, 0.72), "CHHATRI")
	add_bus.call(Vector2(2580, 840), false, Color(0.86, 0.32, 0.28))

	# ---- SOUTH-WEST CAMP ----
	add_house.call(Rect2(340, 2020, 280, 230), Color(0.48, 0.36, 0.28), "HOUSE", ["top", "right"])
	add_house.call(Rect2(780, 2680, 310, 220), Color(0.36, 0.42, 0.58), "DEPOT", ["top", "right"])
	add_shed.call(Rect2(380, 2660, 160, 140), Color(0.82, 0.28, 0.44), "CHHATRI")
	add_car.call(Vector2(1010, 2120), true, Color(0.32, 0.50, 0.80))

	# ---- SOUTH-EAST DHABA & PETROL PUMP ----
	add_shed.call(Rect2(2040, 2000, 280, 160), Color(0.90, 0.30, 0.22), "PETROL")
	add_house.call(Rect2(2480, 2020, 300, 220), Color(0.60, 0.38, 0.22), "DHABA", ["top", "left", "bottom"])
	add_house.call(Rect2(2040, 2660, 300, 230), Color(0.30, 0.52, 0.48), "HOUSE", ["top", "right"])
	add_bus.call(Vector2(2560, 2660), true, Color(0.92, 0.72, 0.16))

	# Roadside cars & small bus stops on outer highways
	add_shed.call(Rect2(220, 1340, 150, 100), Color(0.20, 0.68, 0.56), "BUS STOP")
	add_shed.call(Rect2(2830, 1730, 150, 100), Color(0.92, 0.52, 0.16), "BUS STOP")
	add_car.call(Vector2(660, 1545), true, Color(0.88, 0.60, 0.18))
	add_car.call(Vector2(2360, 1520), true, Color(0.64, 0.28, 0.72))
	add_car.call(Vector2(1525, 420), false, Color(0.26, 0.68, 0.74))
	add_car.call(Vector2(1600, 2680), false, Color(0.76, 0.76, 0.24))

	# Extra outdoor crates/rocks & trees (lightweight decorative props)
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	for i in range(68):
		var p := Vector2(rng.randf_range(120, 3080), rng.randf_range(120, 3080))
		var blocked := false
		for rd in roads:
			if rd.grow(24.0).has_point(p):
				blocked = true
				break
		if not blocked:
			for sh in shelters:
				if sh["rect"].grow(48.0).has_point(p):
					blocked = true
					break
		if blocked:
			continue
		var kind := "tree" if i % 3 != 0 else "crate"
		var radius := rng.randf_range(24.0, 36.0) if kind == "tree" else 20.0
		props.append({"kind": kind, "pos": p, "r": radius})
		if kind == "crate":
			walls.append(Rect2(p - Vector2(18, 18), Vector2(36, 36)))
			if i % 6 == 0:
				loot_spawns.append(p + Vector2(34, 0))

	# 6 evenly spread team spawn anchors (safe clearings near shelters)
	spawn_anchors = [
		Vector2(520, 620),    # Team 1: NW
		Vector2(2680, 620),   # Team 2: NE
		Vector2(520, 2460),   # Team 3: SW
		Vector2(2680, 2460),  # Team 4: SE
		Vector2(1600, 260),   # Team 5: North
		Vector2(1600, 2940),  # Team 6: South
	]

	return {
		"shelters": shelters,
		"walls": walls,
		"props": props,
		"roads": roads,
		"spawn_anchors": spawn_anchors,
		"loot_spawns": loot_spawns,
	}
