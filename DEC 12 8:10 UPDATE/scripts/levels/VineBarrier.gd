extends StaticBody2D

const HEIGHT := 680.0
const WIDTH := 30.0
const BARK := Color("51412f")
const MOSS := Color("647443")
const GOLD := Color("ffdc76")
var _opening := false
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


func open() -> void:
	if _opening:
		return
	_opening = true
	var release := create_tween()
	release.tween_method(_retract, 0.0, 1.0, 1.45).set_trans(Tween.TRANS_SINE)
	await release.finished
	_shape.set_deferred("disabled", true)
	queue_free()


func _retract(progress: float) -> void:
	_progress = progress
	var height := HEIGHT * (1.0 - smoothstep(0.28, 1.0, progress))
	_shape.shape.size.y = maxf(1.0, height)
	_shape.position.y = -height * 0.5
	queue_redraw()


func _draw() -> void:
	var height := HEIGHT * (1.0 - smoothstep(0.28, 1.0, _progress))
	var offset := HEIGHT - height
	for i in range(0, int(height), 3):
		var y := i + offset
		var center := roundf(3.0 * sin(y * 0.047))
		var heat := 0.0
		if _opening:
			heat = smoothstep(0.0, 0.13, _progress - 0.26 * (1.0 - y / HEIGHT))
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
	if _opening:
		for i in 32:
			var t := clampf((_progress - 0.12 - (i % 6) * 0.075) * 2.0, 0.0, 1.0)
			if t <= 0.0 or t >= 1.0:
				continue
			var side := 1 if i % 2 == 0 else -1
			var pos := Vector2(side * (13 + t * (17 + i % 24)), -(i * 83 % 650) + t * t * 72)
			_leaf(pos.round(), side, Color(MOSS, 1.0 - t))
			draw_rect(Rect2(pos + Vector2(4, -9), Vector2(2, 2)), Color(GOLD, 1.0 - t))


func _leaf(pos: Vector2, side: int, color: Color) -> void:
	for step in 5:
		var half_width := 1 + mini(step, 4 - step)
		var corner := pos + Vector2(side * step * 2, -step * 2 - half_width)
		draw_rect(Rect2(corner, Vector2(3, half_width * 2)), color)
