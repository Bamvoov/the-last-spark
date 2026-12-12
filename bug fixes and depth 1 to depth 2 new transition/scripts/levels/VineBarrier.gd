extends StaticBody2D

const HEIGHT := 680.0
const WIDTH := 30.0
const BARK := Color("51412f")
const MOSS := Color("647443")
const GOLD := Color("ffdc76")
const LightSlash := preload("res://scripts/player/LightSlash.gd")

var _breaking := false
var _cut_height := 0.0
var _progress := 0.0
var _shape := CollisionShape2D.new()


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var rect := RectangleShape2D.new()
	rect.size = Vector2(WIDTH, HEIGHT)
	_shape.shape = rect
	_shape.position.y = -HEIGHT * 0.5
	add_child(_shape)
	z_index = 1

	var sensor := Area2D.new()
	sensor.collision_layer = 0
	sensor.collision_mask = 8
	sensor.add_child(_shape.duplicate())
	sensor.area_entered.connect(_on_attack)
	add_child(sensor)


func _on_attack(attack: Area2D) -> void:
	if _breaking or not GameState.has_light_strike or not attack is LightSlash:
		return
	_breaking = true
	_cut_height = clampf(-to_local(attack.global_position).y, 0.0, HEIGHT)
	_shape.set_deferred("disabled", true)
	SoundFX.play_hit()
	VFXUtil.spawn_burst(get_parent(), to_global(Vector2(0, -_cut_height)), GOLD, 22, 125.0)
	var burst := create_tween()
	burst.tween_method(_break_apart, 0.0, 1.0, 0.62)
	burst.tween_callback(queue_free)


func _break_apart(progress: float) -> void:
	_progress = progress
	queue_redraw()


func _draw() -> void:
	for i in range(0, int(HEIGHT), 3):
		var y := float(i)
		var center := roundf(3.0 * sin(y * 0.047))
		var heat := 0.0
		if _breaking:
			var age := _progress - absf(y - _cut_height) / HEIGHT * 0.52
			if age > 0.18 + (i % 13) * 0.005:
				continue
			heat = smoothstep(0.0, 0.09, age)
			center += roundf(sin(floorf(y / 12.0) * 7.3) * heat * heat * 16.0)
		draw_rect(Rect2(center - 14, -i - 3, 28, 4), Color("211c1a"))
		for strand in 3:
			var phase := y * 0.076 + strand * TAU / 3.0
			var x := center + roundf(sin(phase) * 11.0)
			var bark := BARK.lerp(MOSS, 0.4 + 0.32 * cos(phase))
			draw_rect(Rect2(x - 5, -i - 3, 11, 4), bark.darkened(0.38))
			draw_rect(Rect2(x - 3, -i - 3, 6, 4), bark)
			draw_rect(Rect2(x - 2, -i - 3, 2, 4), bark.lightened(0.19).lerp(GOLD * 3.0, heat))
		if int(y / 3) % 7 == 0:
			var side := 1 if int(y / 3) % 2 == 0 else -1
			_leaf(Vector2(center + side * 12, -i), side, MOSS.lerp(GOLD, heat))
	if _breaking:
		for i in 32:
			var t := clampf((_progress - 0.12 - (i % 6) * 0.075) * 2.0, 0.0, 1.0)
			if t <= 0.0 or t >= 1.0:
				continue
			var side := 1 if i % 2 == 0 else -1
			var pos := Vector2(side * (13 + t * (17 + i % 24)), -_cut_height + (i * 83 % 154) - 88 + t * t * 72)
			_leaf(pos.round(), side, Color(MOSS, 1.0 - t))
			draw_rect(Rect2(pos + Vector2(4, -9), Vector2(2, 2)), Color(GOLD, 1.0 - t))


func _leaf(pos: Vector2, side: int, color: Color) -> void:
	for step in 5:
		var half_width := 1 + mini(step, 4 - step)
		var corner := pos + Vector2(side * step * 2, -step * 2 - half_width)
		draw_rect(Rect2(corner, Vector2(3, half_width * 2)), color)
