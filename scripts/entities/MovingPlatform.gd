extends AnimatableBody2D

@export var width: float = 96.0
@export var move_offset: Vector2 = Vector2(64.0, 0.0)
@export var move_speed: float = 1.6
@export var phase_offset: float = 0.0

var _start_pos: Vector2 = Vector2.ZERO
var _t: float = 0.0


func _ready() -> void:
	sync_to_physics = true
	collision_layer = 1
	collision_mask = 0
	_start_pos = global_position

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width, 12.0)
	col.shape = rect
	col.position = Vector2(width * 0.5, 6.0)
	col.one_way_collision = true
	add_child(col)

	_build_visuals()


func _build_visuals() -> void:
	var hw := width * 0.5
	var pivot := Node2D.new()
	pivot.position = Vector2(width * 0.5, 6.0)
	add_child(pivot)

	var rock := Polygon2D.new()
	rock.polygon = PackedVector2Array([
		Vector2(-hw + 2, -2), Vector2(hw - 2, -2),
		Vector2(hw - 7, 8), Vector2(0, 10), Vector2(-hw + 7, 8),
	])
	rock.color = Color("#1e2942")
	pivot.add_child(rock)

	var snow := Polygon2D.new()
	snow.polygon = PackedVector2Array([
		Vector2(-hw, -6), Vector2(hw, -6),
		Vector2(hw - 2, 0), Vector2(hw * 0.45, 2),
		Vector2(0, -1), Vector2(-hw * 0.45, 2), Vector2(-hw + 2, 0),
	])
	snow.color = Color("#c8dcf2")
	pivot.add_child(snow)

	var rim := Line2D.new()
	rim.points = PackedVector2Array([Vector2(-hw, -6), Vector2(hw, -6)])
	rim.width = 1.5
	rim.default_color = Color("#eef6ff")
	pivot.add_child(rim)


func _physics_process(delta: float) -> void:
	_t += delta * move_speed
	var s := 0.5 - 0.5 * cos(_t + phase_offset)
	global_position = _start_pos + move_offset * s
