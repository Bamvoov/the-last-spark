extends AnimatableBody2D

const MountainSound := preload("res://scripts/levels/MountainSound.gd")

@export var width: float = 122.0
@export var flip_delay: float = 2.0
@export var shake_amplitude: float = 4.2
@export var shake_frequency: float = 68.0
@export var flipped_hold: float = 2.0
@export var scroll_speed: float = -72.0
@export var wrap_left_x: float = -150.0
@export var wrap_right_x: float = 660.0

var _pivot: Node2D
var _col_shape: CollisionShape2D
var _stand_area: Area2D
var _spike_area: Area2D
var _stand_timer: float = 0.0
var _players_on_top: int = 0
var _flipped: bool = false
var _flipping: bool = false
var _moving_active: bool = false
var _cycle_id: int = 0
var _t: float = 0.0


func _ready() -> void:
	sync_to_physics = true
	collision_layer = 1
	collision_mask = 0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_col_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width, 12.0)
	_col_shape.shape = rect
	_col_shape.position = Vector2(width * 0.5, 6.0)
	_col_shape.one_way_collision = true
	add_child(_col_shape)

	_pivot = Node2D.new()
	_pivot.position = Vector2(width * 0.5, 6.0)
	_pivot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_pivot)

	_build_visuals()
	_build_stand_detector()
	_build_spike_hitbox()


func enable_runner_motion(speed_x: float = -72.0, left_bound: float = -150.0, right_bound: float = 660.0) -> void:
	scroll_speed = speed_x
	wrap_left_x = left_bound
	wrap_right_x = right_bound
	_moving_active = true


func _build_visuals() -> void:
	var hw := width * 0.5
	# Dark slate-blue rock core matching Stage 2 mountain palette
	var rock := Polygon2D.new()
	rock.polygon = PackedVector2Array([
		Vector2(-hw + 2, -2), Vector2(hw - 2, -2),
		Vector2(hw - 8, 8), Vector2(0, 11), Vector2(-hw + 8, 8),
	])
	rock.color = Color("#1e2942")
	rock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pivot.add_child(rock)

	# Asymmetrical jagged icicles (mixed big 1.25x-1.5x and small 0.55x-0.8x) beneath platform
	var cur_x := -hw + 6.0
	var end_x := hw - 6.0
	var idx := 0
	while cur_x < end_x - 4.0:
		var is_big := (idx % 3 == 0) or (idx % 5 == 2)
		var size_scale := (1.25 + float((idx * 7) % 4) * 0.08) if is_big else (0.55 + float((idx * 3) % 4) * 0.08)
		var w := clampf(9.0 * size_scale, 5.0, end_x - cur_x)
		if w < 4.5:
			break
		var h := clampf(16.0 * size_scale, 9.0, 26.0)
		var lean := 0.34 if (idx % 2 == 0) else 0.66
		var tip_x := cur_x + w * lean

		var outline := Polygon2D.new()
		outline.polygon = PackedVector2Array([
			Vector2(cur_x - 0.5, 8.0),
			Vector2(tip_x, 8.0 + h + 1.2),
			Vector2(cur_x + w + 0.5, 8.0),
		])
		outline.color = Color("#0b1122")
		outline.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_pivot.add_child(outline)

		var ice := Polygon2D.new()
		ice.polygon = PackedVector2Array([
			Vector2(cur_x + 0.6, 8.0),
			Vector2(tip_x, 8.0 + h),
			Vector2(cur_x + w - 0.6, 8.0),
		])
		ice.color = Color("#395d8f")
		ice.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_pivot.add_child(ice)

		var hi := Polygon2D.new()
		hi.polygon = PackedVector2Array([
			Vector2(cur_x + 1.4, 8.0),
			Vector2(tip_x, 8.0 + h - 2.0),
			Vector2(tip_x + (1.0 if lean < 0.5 else -1.0), 8.0),
		])
		hi.color = Color("#a8d4ff")
		hi.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_pivot.add_child(hi)

		cur_x += w
		idx += 1

	# Snow cap matching Stage 2 mountain snow
	var snow := Polygon2D.new()
	snow.polygon = PackedVector2Array([
		Vector2(-hw, -6), Vector2(hw, -6),
		Vector2(hw - 2, 0), Vector2(hw * 0.45, 2),
		Vector2(0, -1), Vector2(-hw * 0.45, 2), Vector2(-hw + 2, 0),
	])
	snow.color = Color("#c8dcf2")
	snow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pivot.add_child(snow)

	var rim := Line2D.new()
	rim.points = PackedVector2Array([Vector2(-hw, -6), Vector2(hw, -6)])
	rim.width = 1.5
	rim.default_color = Color("#eef6ff")
	_pivot.add_child(rim)


func _build_stand_detector() -> void:
	_stand_area = Area2D.new()
	_stand_area.name = "StandDetector"
	_stand_area.collision_layer = 0
	_stand_area.collision_mask = 2
	_stand_area.monitoring = true
	add_child(_stand_area)

	var d_shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width + 4.0, 14.0)
	d_shape.shape = rect
	d_shape.position = Vector2(width * 0.5, -5.0)
	_stand_area.add_child(d_shape)

	_stand_area.body_entered.connect(_on_stand_body_entered)
	_stand_area.body_exited.connect(_on_stand_body_exited)


func _on_stand_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_players_on_top += 1


func _on_stand_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_players_on_top = maxi(0, _players_on_top - 1)


func _build_spike_hitbox() -> void:
	_spike_area = Area2D.new()
	_spike_area.collision_layer = 16
	_spike_area.collision_mask = 2
	_spike_area.monitoring = false
	_pivot.add_child(_spike_area)

	var s_shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width - 10.0, 22.0)
	s_shape.shape = rect
	s_shape.position = Vector2(0, 18.0)
	_spike_area.add_child(s_shape)

	_spike_area.body_entered.connect(func(body: Node2D) -> void:
		if _flipped and body.is_in_group("player") and body.has_method("take_damage"):
			body.take_damage(1, Vector2(0.0, -250.0))
	)


func _physics_process(delta: float) -> void:
	_t += delta

	if _moving_active:
		global_position.x += scroll_speed * delta
		if scroll_speed < 0.0 and global_position.x < wrap_left_x:
			global_position.x = wrap_right_x
			_reset_platform_state()

	if not _moving_active or _flipped or _flipping:
		return

	var standing := _players_on_top > 0
	if not standing:
		for body in _stand_area.get_overlapping_bodies():
			if body.is_in_group("player"):
				standing = true
				break

	if standing:
		_stand_timer += delta
		var warn := clampf(_stand_timer / maxf(0.05, flip_delay), 0.0, 1.0)
		var amp := 1.4 + warn * shake_amplitude
		_pivot.position = Vector2(
			width * 0.5 + sin(_t * shake_frequency) * amp,
			6.0 + cos(_t * shake_frequency * 1.37) * (amp * 0.45)
		)
		_pivot.modulate = Color(1.0, 1.0 - warn * 0.42, 1.0 - warn * 0.15, 1.0)
		if _stand_timer >= flip_delay:
			_trigger_flip()
	else:
		_stand_timer = maxf(0.0, _stand_timer - delta * 1.8)
		_pivot.position = Vector2(width * 0.5, 6.0)
		_pivot.modulate = Color.WHITE


func _reset_platform_state() -> void:
	_cycle_id += 1
	_stand_timer = 0.0
	_flipped = false
	_flipping = false
	_pivot.rotation = 0.0
	_pivot.position = Vector2(width * 0.5, 6.0)
	_pivot.modulate = Color.WHITE
	_spike_area.monitoring = false
	_col_shape.set_deferred("disabled", false)


func _trigger_flip() -> void:
	var my_cycle := _cycle_id
	_flipping = true
	_stand_timer = 0.0
	_pivot.position = Vector2(width * 0.5, 6.0)
	_pivot.modulate = Color.WHITE
	_col_shape.set_deferred("disabled", true)
	MountainSound.play(get_parent(), MountainSound.FRACTURE, -14, global_position.x, 1.25)

	var tw := create_tween()
	tw.tween_property(_pivot, "rotation", PI, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	if not is_instance_valid(self) or my_cycle != _cycle_id:
		return
	_flipping = false
	_flipped = true
	_spike_area.monitoring = true

	# Hurt player immediately if overlapping the flipped icicles
	for body in _spike_area.get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.take_damage(1, Vector2(0.0, -250.0))

	await get_tree().create_timer(flipped_hold).timeout
	if not is_instance_valid(self) or my_cycle != _cycle_id:
		return

	_spike_area.monitoring = false
	_flipping = true
	var back := create_tween()
	back.tween_property(_pivot, "rotation", 0.0, 0.3).set_trans(Tween.TRANS_SINE)
	await back.finished
	if not is_instance_valid(self) or my_cycle != _cycle_id:
		return
	_flipping = false
	_flipped = false
	_col_shape.set_deferred("disabled", false)
