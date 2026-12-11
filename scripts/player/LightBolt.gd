extends Area2D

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
	if _elapsed >= lifetime:
		_impact()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 4.5, Color(1.0, 0.95, 0.7))
	draw_line(Vector2(-12, 0), Vector2(4, 0), Color(1.0, 0.8, 0.3, 0.9), 3.0)


func _on_body_entered(body: Node2D) -> void:
	if body.has_method("take_damage"):
		body.take_damage(damage, velocity_dir.normalized() * 90.0 + Vector2(0, -40.0))
		SoundFX.play_hit()
	_impact()


func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("enemy_projectile"):
		area.queue_free()
		_impact()
	elif area.has_method("take_damage"):
		area.take_damage(damage, velocity_dir.normalized() * 90.0 + Vector2(0, -40.0))
		SoundFX.play_hit()
		_impact()


func _impact() -> void:
	if get_parent():
		VFXUtil.spawn_burst(get_parent(), global_position, Color(1.0, 0.85, 0.35), 8, 90.0)
	queue_free()
