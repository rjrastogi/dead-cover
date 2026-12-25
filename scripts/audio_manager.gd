extends Node
## Lightweight pooled AudioManager for low-RAM Android phones.

const SFX_NAMES: Array[String] = [
	"sfx_pistol", "sfx_smg", "sfx_shotgun", "sfx_rifle", "sfx_reload",
	"sfx_hit", "sfx_body_ping", "sfx_headshot", "sfx_siren",
	"sfx_bomb_whistle", "sfx_boom", "sfx_boom_muffled",
	"sfx_zombie_groan", "sfx_zombie_claw", "sfx_antidote", "sfx_heal",
	"sfx_eat", "sfx_pickup", "sfx_knock", "sfx_revive",
	"sfx_teaming_warn", "sfx_click", "sfx_win", "sfx_lose",
]

const SFX_POOL_SIZE: int = 10

var _streams: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _bgm_player: AudioStreamPlayer
var _bgm_current: String = ""
var muted: bool = false


func _ready() -> void:
	# Pool SFX players once so gameplay creates zero audio node allocations
	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_pool.append(p)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Master"
	_bgm_player.volume_db = -10.0
	add_child(_bgm_player)
	_bgm_player.finished.connect(_on_bgm_finished)

	# Preload compact mono OGG clips
	for nm in SFX_NAMES:
		var path := "res://assets/audio/%s.ogg" % nm
		if ResourceLoader.exists(path):
			var st := load(path)
			if st:
				_streams[nm] = st

	for bgm in ["bgm_day", "bgm_night"]:
		var path := "res://assets/audio/%s.ogg" % bgm
		if ResourceLoader.exists(path):
			var st := load(path)
			if st:
				if st is AudioStreamOggVorbis:
					st.loop = true
				_streams[bgm] = st


func _on_bgm_finished() -> void:
	if not muted and _bgm_current != "" and _streams.has(_bgm_current):
		_bgm_player.play()


func set_muted(val: bool) -> void:
	muted = val
	AudioServer.set_bus_mute(0, muted)


func toggle_mute() -> bool:
	set_muted(not muted)
	return muted


func play_sfx(nm: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if muted or not _streams.has(nm) or _sfx_pool.is_empty():
		return
	var p := _sfx_pool[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
	p.stream = _streams[nm]
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()


func play_sfx_2d(nm: String, pos: Vector2, listener_pos: Vector2, max_dist: float = 950.0, base_vol_db: float = 0.0, pitch: float = 1.0) -> void:
	if muted:
		return
	var d := pos.distance_to(listener_pos)
	if d > max_dist:
		return
	var atten := lerpf(0.0, -24.0, clampf(d / max_dist, 0.0, 1.0))
	play_sfx(nm, base_vol_db + atten, pitch)


func play_bgm(nm: String) -> void:
	if _bgm_current == nm and _bgm_player.playing:
		return
	_bgm_current = nm
	if not _streams.has(nm):
		return
	_bgm_player.stream = _streams[nm]
	_bgm_player.volume_db = -12.0 if nm == "bgm_day" else -9.0
	if not muted:
		_bgm_player.play()


func stop_bgm() -> void:
	_bgm_current = ""
	_bgm_player.stop()
