extends RefCounted
## Lightweight data struct for Night Bombing strikes (warning ring -> whistle -> explosion).

class_name BombStrike

var active: bool = false
var pos: Vector2 = Vector2.ZERO
var radius: float = 128.0
var fuse: float = 1.45
var max_fuse: float = 1.45
var exploded: bool = false
var blast_timer: float = 0.0
var whistled: bool = false


func spawn(p_pos: Vector2, p_radius: float = 128.0, p_fuse: float = 1.45) -> void:
	active = true
	pos = p_pos
	radius = p_radius
	fuse = p_fuse
	max_fuse = p_fuse
	exploded = false
	blast_timer = 0.0
	whistled = false
