extends Area2D

const TEX_DOWN := preload("res://assets/sprites/enemies/meteor/meteor_1.png")
const TEX_HIT_0 := preload("res://assets/sprites/enemies/meteor/meteor_3.png")
const TEX_HIT_1 := preload("res://assets/sprites/enemies/meteor/meteor_4.png")

@export var floor_y: float = 308.0
@export var damage: int = 1

@onready var sprite: Sprite2D = $Sprite2D
@onready var light: PointLight2D = $PointLight2D

var velocity: Vector2 = Vector2(110.0, 250.0)
var _impacted: bool = false
var _trail: CPUParticles2D
var _t: float = 0.0


func _ready() -> void:
	add_to_group("enemy_projectile")
	body_entered.connect(_on_body_entered)
	light.texture = VFXUtil.make_radial_texture(96, Color(0.88, 0.38, 1.0, 0.95), Color(0.55, 0.1, 0.9, 0.0))

	# Align the meteor sprite & tail cleanly to its diagonal velocity vector
	sprite.texture = TEX_DOWN
	sprite.position = Vector2.ZERO
	sprite.rotation = velocity.angle() - PI * 0.5

	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	sprite.material = unshaded

	_trail = CPUParticles2D.new()
	_trail.amount = 16
	_trail.lifetime = 0.42
	_trail.local_coords = false
	_trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_trail.emission_sphere_radius = 5.0
	_trail.direction = -velocity.normalized()
	_trail.spread = 22.0
	_trail.initial_velocity_min = 25.0
	_trail.initial_velocity_max = 65.0
	_trail.gravity = Vector2.ZERO
	_trail.scale_amount_min = 1.6
	_trail.scale_amount_max = 3.4
	_trail.color = Color(0.92, 0.35, 1.0, 0.9)
	_trail.material = unshaded
	add_child(_trail)


func _physics_process(delta: float) -> void:
	_t += delta
	if _impacted:
		return
	position += velocity * delta
	var pulse := 0.45 + sin(_t * 28.0) * 0.03
	sprite.scale = Vector2(pulse, pulse)
	queue_redraw()
	if position.y >= floor_y - 10.0:
		position.y = floor_y - 10.0
		_impact()


func _draw() -> void:
	if _impacted:
		return
	# Diagonal trajectory trace line ahead of the meteor
	var dir := velocity.normalized()
	var trace_len := 135.0
	draw_line(Vector2.ZERO, dir * trace_len, Color(0.85, 0.35, 1.0, 0.28), 1.4, true)
	draw_line(Vector2.ZERO, dir * 55.0, Color(1.0, 0.65, 1.0, 0.5), 2.0, true)


func _on_body_entered(body: Node2D) -> void:
	if _impacted:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		var kb := Vector2((-1 if velocity.x < 0.0 else 1) * 160.0, -140.0)
		body.take_damage(damage, kb)
		_impact()


func _impact() -> void:
	if _impacted:
		return
	_impacted = true
	set_deferred("monitoring", false)
	if _trail:
		_trail.emitting = false
	queue_redraw()
	SoundFX.play_hit()
	if get_parent():
		VFXUtil.spawn_burst(get_parent(), global_position, Color(0.9, 0.32, 1.0), 14, 125.0)
	sprite.rotation = 0.0
	sprite.position = Vector2(0, -12)
	sprite.scale = Vector2(0.55, 0.55)
	sprite.texture = TEX_HIT_0
	var tw := create_tween()
	tw.tween_interval(0.09)
	tw.tween_callback(func(): sprite.texture = TEX_HIT_1)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.18)
	tw.parallel().tween_property(light, "energy", 0.0, 0.18)
	tw.finished.connect(queue_free)
