extends Node

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}

const SAMPLE_RATE := 22050


func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)

	_streams["jump"] = _make_sweep(340.0, 680.0, 0.11, "sine")
	_streams["double_jump"] = _make_sweep(520.0, 960.0, 0.13, "sine")
	_streams["dash"] = _make_noise_sweep(0.14, 700.0, 200.0)
	_streams["slash"] = _make_noise_sweep(0.10, 1200.0, 400.0)
	_streams["bolt"] = _make_sweep(900.0, 420.0, 0.12, "triangle")
	_streams["hit"] = _make_sweep(220.0, 90.0, 0.10, "square")
	_streams["player_hurt"] = _make_sweep(180.0, 65.0, 0.22, "saw")
	_streams["shard"] = _make_chime([523.25, 659.25, 783.99, 1046.5], 0.36)
	_streams["portal"] = _make_chime([440.0, 554.37, 659.25, 880.0], 0.45)
	_streams["boss_roar"] = _make_sweep(140.0, 52.0, 0.42, "saw")
	_streams["afterglow"] = _make_chime([1046.5, 1567.98, 2093.0], 2.8)
	_streams["victory"] = _make_chime([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.65)


func _play(key: String, vol_db: float = -8.0) -> void:
	if not _streams.has(key):
		return
	for p in _players:
		if not p.playing:
			p.stream = _streams[key]
			p.volume_db = vol_db
			p.play()
			return
	_players[0].stream = _streams[key]
	_players[0].volume_db = vol_db
	_players[0].play()


func play_jump() -> void: _play("jump", -10.0)
func play_double_jump() -> void: _play("double_jump", -10.0)
func play_dash() -> void: _play("dash", -9.0)
func play_slash() -> void: _play("slash", -9.0)
func play_bolt() -> void: _play("bolt", -10.0)
func play_hit() -> void: _play("hit", -9.0)
func play_player_hurt() -> void: _play("player_hurt", -6.0)
func play_shard() -> void: _play("shard", -6.0)
func play_portal() -> void: _play("portal", -6.0)
func play_boss_roar() -> void: _play("boss_roar", -5.0)
func play_afterglow() -> void: _play("afterglow", -18.0)
func play_victory() -> void: _play("victory", -5.0)


func _make_sweep(f0: float, f1: float, duration: float, wave: String) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(count)
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := (1.0 - t) * minf(1.0, t * 18.0)
		var sample := 0.0
		match wave:
			"sine":
				sample = sin(phase)
			"triangle":
				sample = 2.0 * absf(2.0 * (phase / TAU - floor(phase / TAU + 0.5))) - 1.0
			"square":
				sample = 1.0 if sin(phase) >= 0.0 else -1.0
			"saw":
				sample = 2.0 * (phase / TAU - floor(phase / TAU + 0.5))
		var s16 := int(clampf(sample * env * 0.45, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s16)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	return stream


func _make_noise_sweep(duration: float, _f0: float, _f1: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var prev := 0.0
	for i in count:
		var t := float(i) / float(count)
		var env := (1.0 - t) * minf(1.0, t * 20.0)
		var raw := randf_range(-1.0, 1.0)
		prev = lerpf(prev, raw, 0.35)
		var s16 := int(clampf(prev * env * 0.5, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s16)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	return stream


func _make_chime(freqs: Array, duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / float(count)
		var env := pow(1.0 - t, 1.4) * minf(1.0, t * 25.0)
		var sum := 0.0
		for idx in freqs.size():
			var start_t := float(idx) * 0.08
			if t >= start_t:
				var local_t := t - start_t
				sum += sin(TAU * float(freqs[idx]) * local_t * duration) * 0.32
		var s16 := int(clampf(sum * env, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s16)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	return stream
