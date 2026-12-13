extends Area2D

var attract := false
var _t: float = 0.0
var _base_y: float = 0.0
var _collected: bool = false
var _dropping: bool = false


func _ready() -> void:
	_base_y = position.y
	body_entered.connect(_on_body_entered)
	var light := get_node_or_null("PointLight2D") as PointLight2D
	if light and light.texture == null:
		light.texture = VFXUtil.make_radial_texture(128, Color(1.0, 0.92, 0.45, 1.0), Color(1.0, 0.65, 0.1, 0.0))


func _process(delta: float) -> void:
	_t += delta
	if attract and not _collected:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player and absf(position.x - player.position.x) <= 98:
			position = position.move_toward(player.position, 510.0 * delta)
			if position.distance_to(player.position) < 15:
				_on_body_entered(player)
			queue_redraw()
			return
	if not _dropping:
		position.y = _base_y + sin(_t * 3.2) * 5.0
	queue_redraw()


func drop_from(start_pos: Vector2, target_pos: Vector2) -> void:
	_dropping = true
	position = start_pos
	_base_y = target_pos.y
	var tw := create_tween()
	tw.tween_method(func(u: float) -> void:
		var p := start_pos.lerp(target_pos, u)
		p.y -= sin(u * PI) * 48.0
		position = p
	, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished
	_dropping = false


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
