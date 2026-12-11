extends Area2D

var _t: float = 0.0
var _base_y: float = 0.0
var _collected: bool = false


func _ready() -> void:
	_base_y = position.y
	body_entered.connect(_on_body_entered)
	var light := get_node_or_null("PointLight2D") as PointLight2D
	if light and light.texture == null:
		light.texture = VFXUtil.make_radial_texture(128, Color(1.0, 0.92, 0.45, 1.0), Color(1.0, 0.65, 0.1, 0.0))


func _process(delta: float) -> void:
	_t += delta
	position.y = _base_y + sin(_t * 3.2) * 5.0
	queue_redraw()


func _draw() -> void:
	var pulse := 1.0 + sin(_t * 5.0) * 0.12
	var pts := PackedVector2Array([
		Vector2(0, -11 * pulse),
		Vector2(7 * pulse, 0),
		Vector2(0, 11 * pulse),
		Vector2(-7 * pulse, 0),
	])
	draw_colored_polygon(pts, Color(1.0, 0.85, 0.25, 0.95))
	var inner := PackedVector2Array([
		Vector2(0, -6 * pulse),
		Vector2(3.5 * pulse, 0),
		Vector2(0, 6 * pulse),
		Vector2(-3.5 * pulse, 0),
	])
	draw_colored_polygon(inner, Color(1.0, 0.99, 0.85, 1.0))


func _on_body_entered(body: Node2D) -> void:
	if _collected or not body.is_in_group("player"):
		return
	_collected = true
	VFXUtil.spawn_burst(get_parent(), global_position, Color(1.0, 0.92, 0.4), 22, 140.0)
	GameState.collect_shard()
	queue_free()
