extends Area2D

@export var damage: int = 2
@export var lifetime: float = 0.16

var direction: int = 1
var _hit_targets: Array[Node] = []
var _elapsed: float = 0.0


func _ready() -> void:
	scale.x = direction
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func _process(delta: float) -> void:
	_elapsed += delta
	var t := _elapsed / lifetime
	modulate.a = 1.0 - t * t
	scale.y = lerpf(0.85, 1.25, t)
	if _elapsed >= lifetime:
		queue_free()


func _draw() -> void:
	# Glowing crescent arc
	var outer_col := Color(1.0, 0.85, 0.35, 0.85)
	var inner_col := Color(1.0, 0.98, 0.85, 0.95)
	draw_arc(Vector2(6, 0), 24.0, -1.15, 1.15, 18, outer_col, 7.0, true)
	draw_arc(Vector2(8, 0), 22.0, -1.0, 1.0, 16, inner_col, 3.0, true)


func _on_body_entered(body: Node2D) -> void:
	if body in _hit_targets:
		return
	if body.has_method("take_damage"):
		_hit_targets.append(body)
		body.take_damage(damage, Vector2(direction * 140.0, -80.0))
		GameState.restore_energy(12.0)
		SoundFX.play_hit()
		VFXUtil.spawn_burst(get_parent(), body.global_position, Color(1.0, 0.9, 0.4), 10, 95.0)


func _on_area_entered(area: Area2D) -> void:
	if area in _hit_targets:
		return
	if area.is_in_group("enemy_projectile"):
		_hit_targets.append(area)
		VFXUtil.spawn_burst(get_parent(), area.global_position, Color(1.0, 0.85, 0.35), 8, 80.0)
		area.queue_free()
	elif area.has_method("take_damage"):
		_hit_targets.append(area)
		area.take_damage(damage, Vector2(direction * 140.0, -80.0))
		GameState.restore_energy(12.0)
		SoundFX.play_hit()
