extends RefCounted
## Lightweight data struct for pooled projectiles (zero node overhead on 1 GB RAM phones!).

class_name Projectile

var active: bool = false
var pos: Vector2 = Vector2.ZERO
var prev_pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var dmg: float = 18.0
var range_left: float = 500.0
var owner_id: int = -1
var team_id: int = -1
var color: Color = Color(1.0, 0.9, 0.4)


func spawn(p_pos: Vector2, dir: Vector2, speed: float, p_dmg: float, p_range: float, p_owner: int, p_team: int, p_col: Color) -> void:
	active = true
	pos = p_pos
	prev_pos = p_pos
	vel = dir * speed
	dmg = p_dmg
	range_left = p_range
	owner_id = p_owner
	team_id = p_team
	color = p_col
