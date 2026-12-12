extends Area2D

@export var speed: float = 155.0
@export var damage: int = 1
@export var lifetime: float = 3.2

var velocity_dir: Vector2 = Vector2.LEFT
var _t: float = 0.0


func _ready() -> void:
	add_to_group("enemy_projectile")
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	position += velocity_dir * speed * delta
	_t += delta
	queue_redraw()
	if _t >= lifetime:
		queue_free()


func _draw() -> void:
	var r := 7.0
	draw_circle(Vector2.ZERO, r, Color(0.92, 0.95, 1.0, 0.85))
	for i in 6:
		var a := _t * 4.0 + float(i) * (TAU / 6.0)
		draw_line(Vector2.ZERO, Vector2(cos(a), sin(a)) * (r + 3.0), Color(1.0, 1.0, 1.0, 0.75), 1.4, true)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage, velocity_dir.normalized() * 130.0 + Vector2(0, -90.0))
		_burst()
	elif not body.is_in_group("enemies"):
		_burst()


func _burst() -> void:
	if get_parent():
		VFXUtil.spawn_burst(get_parent(), global_position, Color(0.95, 0.97, 1.0), 8, 70.0)
	queue_free()
