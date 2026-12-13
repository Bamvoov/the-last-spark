extends RefCounted

const BELOW = preload("res://assets/audio/mountain/below.wav")
const PULSE = preload("res://assets/audio/mountain/pulse.wav")
const INHALE = preload("res://assets/audio/mountain/inhale.wav")
const ALIEN_ROAR = preload("res://assets/audio/mountain/alien_roar.wav")
const STONE = preload("res://assets/audio/mountain/stone.wav")
const FRACTURE = preload("res://assets/audio/mountain/fracture.wav")
const RETREAT = preload("res://assets/audio/mountain/retreat.wav")
const STRIKE = preload("res://assets/audio/mountain/strike.wav")
const RUSH = preload("res://assets/audio/mountain/rush.wav")


static func play(host: Node, clip: AudioStream, db: float, x := 320.0, pitch := 1.0) -> AudioStreamPlayer2D:
	var voice := AudioStreamPlayer2D.new()
	voice.stream = clip
	voice.volume_db = db
	voice.pitch_scale = pitch
	voice.position = Vector2(x, 180)
	voice.max_distance = 1500
	voice.panning_strength = 0.8
	host.add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()
	return voice
