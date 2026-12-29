extends Node

## Lightweight SFX player pool + BGM stem player for carried-over audio assets.

const SFX_POOL_SIZE: int = 12

var _sfx_pool: Array[AudioStreamPlayer] = []
var _next_sfx_idx: int = 0
var _bgm_player: AudioStreamPlayer
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i: int in SFX_POOL_SIZE:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "SfxPlayer_%d" % i
		add_child(player)
		_sfx_pool.append(player)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BgmPlayer"
	add_child(_bgm_player)


func play_sfx(path: String, pitch_jitter: float = 0.04, volume_db: float = 0.0) -> void:
	if not ResourceLoader.exists(path):
		push_warning("AudioManager: Missing SFX resource '%s'" % path)
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		return
	var player: AudioStreamPlayer = _sfx_pool[_next_sfx_idx]
	_next_sfx_idx = (_next_sfx_idx + 1) % SFX_POOL_SIZE
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter)
	player.play()


func play_bgm(path: String, volume_db: float = -6.0) -> void:
	if not ResourceLoader.exists(path):
		push_warning("AudioManager: Missing BGM resource '%s'" % path)
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		return
	_bgm_player.stream = stream
	_bgm_player.volume_db = volume_db
	_bgm_player.play()


func stop_bgm() -> void:
	_bgm_player.stop()
