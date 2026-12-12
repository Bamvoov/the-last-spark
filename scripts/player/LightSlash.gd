extends Area2D

@export var damage: int = 2
@export var lifetime: float = 0.15

var direction: int = 1
var swing_flip: int = 1
var slash_scale: float = 1.0
var _hit_targets: Array[Node] = []
var _elapsed: float = 0.0


func _ready() -> void:
	scale = Vector2(direction * slash_scale, swing_flip * slash_scale)
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	var light := PointLight2D.new()
	light.texture = VFXUtil.make_radial_texture(96, Color(1.0, 0.88, 0.25, 0.9), Color(1.0, 0.7, 0.05, 0.0))
	light.energy = 1.15
	light.position = Vector2(20, 0)
	add_child(light)


func _process(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / lifetime, 0.0, 1.0)
	modulate.a = 1.0 - pow(t, 1.8)
	queue_redraw()
	if _elapsed >= lifetime:
		queue_free()


func _draw() -> void:
	var t := clampf(_elapsed / lifetime, 0.0, 1.0)
	# Sweeping 180-degree Silksong-style crescent slash in bright golden-yellow
	var outer_poly := _build_crescent(Vector2(-4.0, 0.0), 23.0, 7.5 * (1.0 - t * 0.4), -1.55, 1.95, 26)
	var inner_poly := _build_crescent(Vector2(-2.0, 0.0), 22.5, 4.0 * (1.0 - t * 0.45), -1.45, 1.85, 24)
	draw_colored_polygon(outer_poly, Color(1.0, 0.82, 0.12, 0.94))
	draw_colored_polygon(inner_poly, Color(1.0, 0.97, 0.74, 0.98))

	# Trailing speed streak behind the crescent
	var streak_col := Color(1.0, 0.86, 0.2, 0.6 * (1.0 - t))
	draw_arc(Vector2(-5.0, 0.0), 17.0, -1.25, 1.45, 16, streak_col, 1.5, true)


func _build_crescent(center: Vector2, radius: float, max_thickness: float, a0: float, a1: float, steps: int) -> PackedVector2Array:
	var outer_pts: Array[Vector2] = []
	var inner_pts: Array[Vector2] = []
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		var ang := lerpf(a0, a1, u)
		# Taper smoothly to sharp points at both ends, thickest near the front
		var taper := pow(sin(u * PI), 0.7)
		var dir := Vector2(cos(ang) * 1.28, sin(ang) * 0.86)
		outer_pts.append(center + dir * (radius + max_thickness * 0.35 * taper))
		inner_pts.append(center + dir * (radius - max_thickness * 0.9 * taper))
	inner_pts.reverse()
	var poly := PackedVector2Array()
	for p in outer_pts:
		poly.append(p)
	for p in inner_pts:
		poly.append(p)
	return poly


func _on_body_entered(body: Node2D) -> void:
	if body in _hit_targets:
		return
	if body.has_method("take_damage"):
		_hit_targets.append(body)
		body.take_damage(damage, Vector2(direction * 220.0, -105.0))
		GameState.restore_energy(12.0)
		SoundFX.play_hit()
		_notify_player_hit()
		VFXUtil.spawn_burst(get_parent(), body.global_position, Color(1.0, 0.88, 0.2), 12, 105.0)


func _on_area_entered(area: Area2D) -> void:
	if area in _hit_targets:
		return
	if area.is_in_group("enemy_projectile"):
		_hit_targets.append(area)
		_notify_player_hit(0.6)
		VFXUtil.spawn_burst(get_parent(), area.global_position, Color(1.0, 0.85, 0.2), 8, 80.0)
		area.queue_free()
	elif area.has_method("take_damage"):
		_hit_targets.append(area)
		area.take_damage(damage, Vector2(direction * 220.0, -105.0))
		GameState.restore_energy(12.0)
		SoundFX.play_hit()
		_notify_player_hit()


func _notify_player_hit(strength: float = 1.0) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("on_attack_hit"):
		player.on_attack_hit(direction, strength)
