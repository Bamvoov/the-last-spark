extends Area2D

const FIREBALL := preload("res://assets/sprites/enemies/eclipse/purple_fireball.png")
const FIREBALL_SCALE := 1.75

@export var speed: float = 175.0
@export var damage: int = 1
@export var lifetime: float = 3.2

var is_fireball := false
var velocity_dir: Vector2 = Vector2.LEFT
var _t: float = 0.0


func _ready() -> void:
	add_to_group("enemy_projectile")
	body_entered.connect(_on_body_entered)
	if is_fireball:
		rotation = velocity_dir.angle()
		scale *= FIREBALL_SCALE


func _physics_process(delta: float) -> void:
	position += velocity_dir * speed * delta
	_t += delta
	if is_fireball:
		queue_redraw()
	if _t >= lifetime:
		queue_free()


func _draw() -> void:
	if is_fireball:
		var frame_x := (floori(_t * 16.0) % 2) * 64.0
		draw_texture_rect_region(FIREBALL, Rect2(-22, -16, 32, 32), Rect2(frame_x, 0, 64, 64))
		return
	draw_circle(Vector2.ZERO, 6.0, Color(0.45, 0.1, 0.65, 0.9))
	draw_circle(Vector2.ZERO, 3.0, Color(1.0, 0.35, 0.65, 1.0))


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage, velocity_dir.normalized() * 140.0 + Vector2(0, -100.0))
		_burst()
	elif not body.is_in_group("enemies"):
		_burst()


func _burst() -> void:
	if get_parent():
		VFXUtil.spawn_burst(get_parent(), global_position, Color(0.75, 0.25, 0.85), 7, 75.0)
	queue_free()
