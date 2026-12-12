extends StaticBody2D

@export var width: float = 125.0
@export var flip_delay: float = 3.0
@export var flipped_hold: float = 2.2

var _pivot: Node2D
var _col_shape: CollisionShape2D
var _spike_area: Area2D
var _stand_timer: float = 0.0
var _flipped: bool = false
var _flipping: bool = false
var _t: float = 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0

	_col_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width, 12.0)
	_col_shape.shape = rect
	_col_shape.position = Vector2(width * 0.5, 6.0)
	_col_shape.one_way_collision = true
	add_child(_col_shape)

	_pivot = Node2D.new()
	_pivot.position = Vector2(width * 0.5, 6.0)
	add_child(_pivot)

	_build_visuals()
	_build_spike_hitbox()


func _build_visuals() -> void:
	var hw := width * 0.5
	# Dark slate-blue rock core matching Stage 2 mountain palette
	var rock := Polygon2D.new()
	rock.polygon = PackedVector2Array([
		Vector2(-hw + 2, -2), Vector2(hw - 2, -2),
		Vector2(hw - 8, 8), Vector2(0, 11), Vector2(-hw + 8, 8),
	])
	rock.color = Color("#1e2942")
	_pivot.add_child(rock)

	# Sharp icicles hanging beneath the platform
	var step := 10.0
	var count := int((width - 14.0) / step)
	var start_x := -hw + 7.0
	for i in count:
		var x0 := start_x + float(i) * step
		var tip_x := x0 + step * 0.5
		var h := 16.0 + float((i * 5 + 3) % 10)
		var ice := Polygon2D.new()
		ice.polygon = PackedVector2Array([
			Vector2(x0 + 1.0, 8.0),
			Vector2(tip_x, 8.0 + h),
			Vector2(x0 + step - 1.0, 8.0),
		])
		ice.color = Color("#395d8f")
		_pivot.add_child(ice)

		var hi := Polygon2D.new()
		hi.polygon = PackedVector2Array([
			Vector2(x0 + 2.0, 8.0),
			Vector2(tip_x, 8.0 + h - 2.0),
			Vector2(tip_x + 1.0, 8.0),
		])
		hi.color = Color("#a8d4ff")
		_pivot.add_child(hi)

	# Snow cap matching Stage 2 mountain snow
	var snow := Polygon2D.new()
	snow.polygon = PackedVector2Array([
		Vector2(-hw, -6), Vector2(hw, -6),
		Vector2(hw - 2, 0), Vector2(hw * 0.45, 2),
		Vector2(0, -1), Vector2(-hw * 0.45, 2), Vector2(-hw + 2, 0),
	])
	snow.color = Color("#c8dcf2")
	_pivot.add_child(snow)

	var rim := Line2D.new()
	rim.points = PackedVector2Array([Vector2(-hw, -6), Vector2(hw, -6)])
	rim.width = 1.5
	rim.default_color = Color("#eef6ff")
	_pivot.add_child(rim)


func _build_spike_hitbox() -> void:
	_spike_area = Area2D.new()
	_spike_area.collision_layer = 16
	_spike_area.collision_mask = 2
	_spike_area.monitoring = false
	_pivot.add_child(_spike_area)

	var s_shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width - 10.0, 18.0)
	s_shape.shape = rect
	s_shape.position = Vector2(0, 16.0)
	_spike_area.add_child(s_shape)

	_spike_area.body_entered.connect(func(body: Node2D) -> void:
		if _flipped and body.is_in_group("player") and body.has_method("take_damage"):
			body.take_damage(1, Vector2(0.0, -250.0))
	)


func _physics_process(delta: float) -> void:
	_t += delta
	if _flipped or _flipping:
		return

	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	var standing := false
	if player and player.is_on_floor():
		var px := player.global_position.x
		var py := player.global_position.y
		if px >= global_position.x - 6.0 and px <= global_position.x + width + 6.0 and absf(py - global_position.y) < 16.0:
			standing = true

	if standing:
		_stand_timer += delta
		if _stand_timer > 1.3:
			var warn := clampf((_stand_timer - 1.3) / (flip_delay - 1.3), 0.0, 1.0)
			_pivot.position.x = width * 0.5 + sin(_t * 52.0) * (1.2 + warn * 2.4)
			_pivot.modulate = Color(1.0, 1.0 - warn * 0.35, 1.0 - warn * 0.15, 1.0)
		if _stand_timer >= flip_delay:
			_trigger_flip()
	else:
		_stand_timer = maxf(0.0, _stand_timer - delta * 1.5)
		_pivot.position.x = width * 0.5
		_pivot.modulate = Color.WHITE


func _trigger_flip() -> void:
	_flipping = true
	_stand_timer = 0.0
	_pivot.position.x = width * 0.5
	_pivot.modulate = Color.WHITE
	SoundFX.play_hit()

	var tw := create_tween()
	tw.tween_property(_pivot, "rotation", PI, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	_flipping = false
	_flipped = true
	_col_shape.set_deferred("disabled", true)
	_spike_area.monitoring = true

	# Hurt player immediately if still overlapping the flipped icicles
	for body in _spike_area.get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.take_damage(1, Vector2(0.0, -250.0))

	await get_tree().create_timer(flipped_hold).timeout
	if not is_instance_valid(self):
		return

	_spike_area.monitoring = false
	_flipping = true
	var back := create_tween()
	back.tween_property(_pivot, "rotation", 0.0, 0.3).set_trans(Tween.TRANS_SINE)
	await back.finished
	_flipping = false
	_flipped = false
	_col_shape.set_deferred("disabled", false)
