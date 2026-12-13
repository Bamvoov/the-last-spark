extends Area2D

var is_soul_beam := false
var _spent := false

@export var speed: float = 420.0
@export var damage: int = 1
@export var lifetime: float = 1.2

var velocity_dir: Vector2 = Vector2.RIGHT
var _elapsed: float = 0.0


func _ready() -> void:
	rotation = velocity_dir.angle()
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	var light := get_node_or_null("PointLight2D") as PointLight2D
	if light and light.texture == null:
		light.texture = VFXUtil.make_radial_texture(64, Color(1.0, 0.9, 0.45, 1.0), Color(1.0, 0.6, 0.1, 0.0))


func _physics_process(delta: float) -> void:
	position += velocity_dir * speed * delta
	_elapsed += delta
	queue_redraw()
	if _elapsed >= lifetime:
		_impact()


func _draw() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(-22, 0), Vector2(-3, -5), Vector2(4, 0), Vector2(-3, 5)]), Color("ef9c31"))
	draw_line(Vector2(-14, 0), Vector2(2, 0), Color("ffd06a"), 3.0)
	draw_circle(Vector2.ZERO, 3.0, Color("fff7d6"))
	for i in 5:
		var offset := fposmod(_elapsed * 92.0 + i * 5.8, 28.0)
		draw_rect(Rect2(Vector2(-offset, sin(i * 16.3 + offset) * offset * 0.24), Vector2.ONE * 2.0), Color(1.0, 0.71, 0.26, 1.0 - offset / 28.0))


func _on_body_entered(body: Node2D) -> void:
	if _spent:
		return
	if is_soul_beam and body.has_method("receive_soul_beam"):
		body.receive_soul_beam()
	elif body.has_method("take_damage"):
		body.take_damage(damage, velocity_dir.normalized() * 90.0 + Vector2(0, -40.0))
		SoundFX.play_hit()
	_impact()


func _on_area_entered(area: Area2D) -> void:
	if _spent:
		return
	if area.is_in_group("enemy_projectile"):
		area.queue_free()
		_impact()
	elif area.has_method("take_damage"):
		area.take_damage(damage, velocity_dir.normalized() * 90.0 + Vector2(0, -40.0))
		SoundFX.play_hit()
		_impact()


func _impact() -> void:
	if _spent:
		return
	_spent = true
	if get_parent():
		VFXUtil.spawn_burst(get_parent(), global_position, Color(1.0, 0.85, 0.35), 8, 90.0)
	queue_free()
