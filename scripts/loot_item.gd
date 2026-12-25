extends RefCounted
## Lightweight loot item data struct (RefCounted for zero Node2D overhead on 1 GB RAM phones).

class_name LootItem

var kind: String = "food"      # "pistol", "smg", "shotgun", "rifle", "ammo", "food", "medkit", "antidote", "vest"
var position: Vector2 = Vector2.ZERO
var amount: int = 1
var picked: bool = false

const COLORS: Dictionary = {
	"pistol": Color(0.92, 0.85, 0.42),
	"smg": Color(0.38, 0.86, 1.0),
	"shotgun": Color(1.0, 0.56, 0.24),
	"rifle": Color(1.0, 0.78, 0.22),
	"ammo": Color(0.95, 0.80, 0.30),
	"food": Color(0.98, 0.42, 0.32),
	"medkit": Color(0.28, 0.94, 0.52),
	"antidote": Color(0.45, 0.98, 0.92),
	"vest": Color(0.42, 0.62, 0.98),
}

const LABELS: Dictionary = {
	"pistol": "P9",
	"smg": "SMG",
	"shotgun": "SG",
	"rifle": "AK",
	"ammo": "AMMO",
	"food": "FOOD",
	"medkit": "MED",
	"antidote": "CURE",
	"vest": "VEST",
}


func setup(p_kind: String, pos: Vector2) -> void:
	kind = p_kind
	position = pos
	picked = false
	match kind:
		"ammo":
			amount = 24
		"vest":
			amount = 50
		_:
			amount = 1
