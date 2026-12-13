extends Area2D

@export var speed: float = 215.0
@export var damage: int = 1
@export var floor_y: float = 308.0
@export var lifetime: float = 3.2

var velocity_dir: Vector2 = Vector2.LEFT
var _elapsed: float = 0.0
var _spent: bool = false
var _trail: CPUParticles2D


func _ready() -> void:
	z_index = 4
	add_to_group("enemy_projectile")
	velocity_dir = velocity_dir.normalized()
	rotation = velocity_dir.angle()
	body_entered.connect(_on_body_entered)

	var light := get_node_or_null("PointLight2D") as PointLight2D
	if light:
		light.texture = VFXUtil.make_radial_texture(72, Color(0.85, 0.35, 1.0, 0.95), Color(0.35, 0.05, 0.65, 0.0))

	_trail = CPUParticles2D.new()
	_trail.amount = 14
	_trail.lifetime = 0.28
	_trail.local_coords = false
	_trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_trail.emission_sphere_radius = 4.0
	_trail.direction = -velocity_dir
	_trail.spread = 24.0
	_trail.initial_velocity_min = 16.0
	_trail.initial_velocity_max = 42.0
	_trail.gravity = Vector2.ZERO
	_trail.scale_amount_min = 1.6
	_trail.scale_amount_max = 3.2
	_trail.color = Color(0.72, 0.24, 1.0, 0.85)
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_trail.material = unshaded
	add_child(_trail)


func _physics_process(delta: float) -> void:
	if _spent:
		return
	_elapsed += delta
	position += velocity_dir * speed * delta
	queue_redraw()
	if global_position.y >= floor_y or _elapsed >= lifetime:
		_shatter()


func _draw() -> void:
	# Dark shadow aura + vivid purple magic bolt + bright lavender core
	draw_circle(Vector2(-2, 0), 9.0, Color(0.08, 0.03, 0.14, 0.65))
	var outer := PackedVector2Array([
		Vector2(13, 0),
		Vector2(5, -6),
		Vector2(-12, -4.5),
		Vector2(-22, 0),
		Vector2(-12, 4.5),
		Vector2(5, 6),
	])
	var inner := PackedVector2Array([
		Vector2(10, 0),
		Vector2(3, -3.5),
		Vector2(-9, -2.2),
		Vector2(-14, 0),
		Vector2(-9, 2.2),
		Vector2(3, 3.5),
	])
	draw_colored_polygon(outer, Color(0.68, 0.18, 0.98, 0.95))
	draw_colored_polygon(inner, Color(0.95, 0.78, 1.0, 0.98))


func _on_body_entered(body: Node2D) -> void:
	if _spent:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		var kb_x := (1.0 if velocity_dir.x >= 0.0 else -1.0) * 165.0
		body.take_damage(damage, Vector2(kb_x, -135.0))
		_shatter()
	elif body is StaticBody2D:
		_shatter()


func _shatter() -> void:
	if _spent:
		return
	_spent = true
	if get_parent():
		VFXUtil.spawn_burst(get_parent(), global_position, Color(0.75, 0.25, 1.0, 0.95), 12, 115.0)
		VFXUtil.spawn_burst(get_parent(), global_position, Color(0.06, 0.03, 0.1, 0.9), 8, 70.0)
	queue_free()
