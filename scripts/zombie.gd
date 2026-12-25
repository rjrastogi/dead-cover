extends RefCounted
## Bomb-proof, headshot-only Zombie with claw-scratch infection attack & loot drop.

class_name Zombie

var id: int = 0
var pos: Vector2 = Vector2.ZERO
var move_dir: Vector2 = Vector2.ZERO
var face_dir: Vector2 = Vector2.RIGHT
var hp: float = GameConfig.ZOMBIE_HP
var max_hp: float = GameConfig.ZOMBIE_HP
var body_radius: float = 16.0
var head_radius: float = 11.0   # Clear forehead hitbox cleanly separated from torso!
var speed: float = 96.0
var alive: bool = true

var attack_cd: float = 0.0
var claw_anim: float = 0.0
var hit_flash: float = 0.0
var body_ping_flash: float = 0.0
var groan_cd: float = 3.0
var walk_phase: float = 0.0
var ai_timer: float = 0.0
var target_id: int = -1


func spawn(p_id: int, p_pos: Vector2) -> void:
	id = p_id
	pos = p_pos
	max_hp = GameConfig.ZOMBIE_HP
	hp = max_hp
	alive = true
	attack_cd = 0.4
	claw_anim = 0.0
	hit_flash = 0.0
	body_ping_flash = 0.0
	groan_cd = randf_range(1.5, 4.5)
	walk_phase = randf() * TAU
	speed = randf_range(88.0, 114.0)


func get_head_pos() -> Vector2:
	# 3/4 top-down offset so the zombie's forehead target sits clearly above torso
	return pos + Vector2(0, -20.0)
