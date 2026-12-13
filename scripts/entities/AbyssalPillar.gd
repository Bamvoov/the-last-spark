extends Node2D

signal erupted

const RADIUS := 32.0
const HEIGHT := 308.0
const ERUPTION_TIME := 0.35
const FADE_TIME := 0.30
const PURPLE := Color("ae45ff")
const LIGHT := Color("f4caff")
const Sound := preload("res://scripts/levels/MountainSound.gd")

var player: CharacterBody2D
var warning_time := 1.0
var damage := 2
var _elapsed := 0.0
var _has_hit := false
var _glow := VFXUtil.make_radial_texture(64)


func _ready() -> void:
	z_index = 4
	material = CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_play_sound(Sound.INHALE, -16.0, 0.85 / warning_time)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or player.dead:
		queue_free()
		return
	var previous := _elapsed
	_elapsed += delta
	var beam_time := _elapsed - warning_time
	if previous < warning_time and beam_time >= 0.0:
		erupted.emit()
		player.shake_camera(5.0)
		_play_sound(Sound.STRIKE, -9.0, 0.75)
		var embers := VFXUtil.spawn_burst(self, Vector2.ZERO, PURPLE, 20, 165.0)
		embers.material = material
		embers.direction = Vector2.UP
		embers.spread = 22.0
		embers.gravity = Vector2(0, 50)

	if beam_time >= 0.0 and beam_time < ERUPTION_TIME and not _has_hit:
		var offset := to_local(player.global_position)
		if absf(offset.x) <= RADIUS and offset.y >= -HEIGHT and offset.y <= 0.0:
			if player.invuln_timer <= 0.0 and not player.is_dashing:
				_has_hit = true
				player.take_damage(damage, Vector2(signf(offset.x) * 110.0, -160.0))

	if beam_time >= ERUPTION_TIME + FADE_TIME:
		queue_free()
	queue_redraw()


func _play_sound(clip: AudioStream, volume: float, pitch: float) -> void:
	var voice := Sound.play(self, clip, volume, 0.0, pitch)
	voice.position = Vector2.ZERO


func _draw() -> void:
	var beam_time := _elapsed - warning_time
	var charge := smoothstep(0.60, 1.0, _elapsed / warning_time)
	var fade := 1.0 - smoothstep(ERUPTION_TIME, ERUPTION_TIME + FADE_TIME, beam_time)
	var brightness := lerpf(0.48, 1.0, charge) * fade
	draw_texture_rect(_glow, Rect2(-RADIUS, -12, RADIUS * 2.0, 24), false, Color(PURPLE, brightness * 0.68))
	_draw_ring(RADIUS, Color(PURPLE, brightness), 2.0)
	_draw_ring(RADIUS - 6.0, Color(LIGHT, brightness * 0.8), 1.0)

	for index in 8:
		var angle := TAU * index / 8.0 + _elapsed * 1.7
		var glyph := _ring_point(angle, RADIUS - 9.0)
		draw_line(glyph, _ring_point(angle - 0.07, RADIUS - 15.0), Color(LIGHT, brightness), 1.0, true)
		draw_line(glyph, _ring_point(angle + 0.10, RADIUS - 12.0), Color(LIGHT, brightness), 1.0, true)

	if beam_time < 0.0:
		for index in 7:
			var progress := fposmod(_elapsed * 1.8 + index * 0.37, 1.0)
			var x := sin(index * 4.1 + _elapsed) * (RADIUS - 4.0)
			draw_circle(Vector2(x, -5.0 - progress * 43.0), 1.2, Color(LIGHT, charge * (1.0 - progress)))
	else:
		var width := RADIUS * lerpf(0.2, 1.0, fade)
		var beam_rect := Rect2(-width, -HEIGHT, width * 2.0, HEIGHT)
		draw_rect(beam_rect, Color(PURPLE, 0.29 * fade))
		draw_rect(beam_rect, Color(PURPLE, 0.85 * fade), false, 1.0)
		draw_line(Vector2(0.0, -HEIGHT), Vector2.ZERO, Color(LIGHT, 0.80 * fade), width * 0.58)
		for index in 4:
			var x := sin(_elapsed * 43.0 + index * 2.3) * (width - 2.0)
			draw_line(Vector2(-x * 0.45, -HEIGHT), Vector2(x, 0.0), Color(LIGHT, fade * 0.5), 1.0, true)


func _draw_ring(radius: float, color: Color, line_width: float) -> void:
	var points := PackedVector2Array()
	for index in 49:
		points.append(_ring_point(TAU * index / 48.0, radius))
	draw_polyline(points, color, line_width, true)


func _ring_point(angle: float, radius: float) -> Vector2:
	return Vector2(cos(angle) * radius, sin(angle) * radius * 0.28 - 3.0)
