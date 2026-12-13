extends Area2D

var is_soul_beam := false
var _spent := false

@export var speed: float = 460.0
@export var damage: int = 2
@export var lifetime: float = 1.2

var velocity_dir: Vector2 = Vector2.RIGHT
var _elapsed: float = 0.0


func _ready() -> void:
	rotation = velocity_dir.angle()
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	var light := get_node_or_null("PointLight2D") as PointLight2D
	if light and light.texture == null:
		light.texture = VFXUtil.make_radial_texture(72, Color(1.0, 0.9, 0.45, 1.0), Color(1.0, 0.6, 0.1, 0.0))


func _physics_process(delta: float) -> void:
	position += velocity_dir * speed * delta
	_elapsed += delta
	queue_redraw()
	if _elapsed >= lifetime:
		_impact()


func _draw() -> void:
	# Thick rounded-nose bullet shape: orange flame jacket, golden body, white-hot core
	var outer := PackedVector2Array([
		Vector2(16, 0),
		Vector2(13, -5),
		Vector2(7, -8),
		Vector2(-14, -7.5),
		Vector2(-32, -4),
		Vector2(-42, 0),
		Vector2(-32, 4),
		Vector2(-14, 7.5),
		Vector2(7, 8),
		Vector2(13, 5),
	])
	var mid := PackedVector2Array([
		Vector2(14, 0),
		Vector2(11, -3.5),
		Vector2(6, -5.5),
		Vector2(-12, -5),
		Vector2(-26, 0),
		Vector2(-12, 5),
		Vector2(6, 5.5),
		Vector2(11, 3.5),
	])
	var core := PackedVector2Array([
		Vector2(12, 0),
		Vector2(8, -2.5),
		Vector2(2, -3.2),
		Vector2(-10, -2.5),
		Vector2(-18, 0),
		Vector2(-10, 2.5),
		Vector2(2, 3.2),
		Vector2(8, 2.5),
	])
	draw_colored_polygon(outer, Color("e86a17"))
	draw_colored_polygon(mid, Color("ffd055"))
	draw_colored_polygon(core, Color("fffbe0"))

	for i in 6:
		var offset := fposmod(_elapsed * 110.0 + i * 7.2, 34.0) + 8.0
		var py := sin(i * 14.7 + offset * 0.4) * 5.5
		draw_rect(Rect2(Vector2(-offset, py), Vector2(3.0, 2.0)), Color(1.0, 0.78, 0.28, 1.0 - (offset - 8.0) / 34.0))


func _on_body_entered(body: Node2D) -> void:
	if _spent:
		return
	if is_soul_beam and body.has_method("receive_soul_beam"):
		body.receive_soul_beam()
	elif body.has_method("take_damage"):
		body.take_damage(damage, velocity_dir.normalized() * 140.0 + Vector2(0, -55.0))
		SoundFX.play_hit()
	_impact()


func _on_area_entered(area: Area2D) -> void:
	if _spent:
		return
	if area.is_in_group("enemy_projectile"):
		area.queue_free()
		_impact()


func _impact() -> void:
	if _spent:
		return
	_spent = true
	if get_parent():
		VFXUtil.spawn_burst(get_parent(), global_position, Color(1.0, 0.85, 0.35), 14, 130.0)
	queue_free()
