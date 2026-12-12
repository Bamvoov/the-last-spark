extends CharacterBody2D

@export_enum("crawler", "wisp") var enemy_type: String = "crawler"
@export var patrol_speed: float = 65.0
@export var patrol_range: float = 96.0
@export var max_hp: int = 3

const ShadowOrbScene := preload("res://scenes/entities/ShadowOrb.tscn")

var hp: int
var _dir: int = 1
var _start_pos: Vector2
var _t: float = 0.0
var _shoot_timer: float = 1.2
var _flash_timer: float = 0.0
var _hit_stun: float = 0.0
var _wisp_kb: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp if enemy_type == "crawler" else maxi(2, max_hp - 1)
	_start_pos = global_position


func _physics_process(delta: float) -> void:
	_t += delta
	if _flash_timer > 0.0:
		_flash_timer -= delta
	if _hit_stun > 0.0:
		_hit_stun -= delta

	if enemy_type == "crawler":
		_process_crawler(delta)
	else:
		_process_wisp(delta)

	_check_player_touch()
	queue_redraw()


func _process_crawler(delta: float) -> void:
	if not is_on_floor():
		velocity.y += 900.0 * delta
	if _hit_stun > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
	else:
		velocity.x = _dir * patrol_speed
	move_and_slide()

	if _hit_stun <= 0.0 and (is_on_wall() or absf(global_position.x - _start_pos.x) > patrol_range):
		_dir *= -1


func _process_wisp(delta: float) -> void:
	if _wisp_kb.length() > 4.0:
		_start_pos += _wisp_kb * delta
		_wisp_kb = _wisp_kb.move_toward(Vector2.ZERO, 520.0 * delta)
	global_position.y = _start_pos.y + sin(_t * 2.4) * 14.0
	global_position.x = _start_pos.x + cos(_t * 1.1) * 24.0

	_shoot_timer -= delta
	if _shoot_timer <= 0.0:
		_shoot_timer = 1.9
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player and global_position.distance_to(player.global_position) < 260.0:
			var orb := ShadowOrbScene.instantiate()
			orb.velocity_dir = (player.global_position - global_position).normalized()
			orb.speed = 165.0
			orb.global_position = global_position
			get_parent().add_child(orb)


func _check_player_touch() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and global_position.distance_to(player.global_position) < 18.0:
		if player.has_method("take_damage"):
			var kb := (player.global_position - global_position).normalized() * 180.0
			kb.y = -140.0
			player.take_damage(1, kb)


func take_damage(amount: int, knockback: Vector2 = Vector2.ZERO) -> void:
	hp -= amount
	_flash_timer = 0.14
	_hit_stun = 0.2
	if enemy_type == "crawler":
		velocity = knockback
	else:
		_wisp_kb = knockback * 0.65
	if hp <= 0:
		GameState.restore_energy(15.0)
		VFXUtil.spawn_burst(get_parent(), global_position, Color(0.7, 0.25, 0.9), 14, 120.0)
		queue_free()


func _draw() -> void:
	var body_col := Color.WHITE if _flash_timer > 0.0 else Color(0.14, 0.06, 0.22, 0.98)
	var rim_col := Color(0.65, 0.2, 0.9, 0.95)
	if enemy_type == "crawler":
		draw_circle(Vector2(0, -2), 11.0, body_col)
		draw_arc(Vector2(0, -2), 11.0, 0.0, TAU, 18, rim_col, 2.0)
		draw_circle(Vector2(_dir * 4.0, -4), 2.5, Color(1.0, 0.25, 0.45))
	else:
		draw_circle(Vector2.ZERO, 10.0, body_col)
		draw_arc(Vector2.ZERO, 12.0 + sin(_t * 6.0) * 1.5, 0.0, TAU, 18, rim_col, 2.0)
		draw_circle(Vector2(-3, -2), 2.0, Color(1.0, 0.3, 0.55))
		draw_circle(Vector2(3, -2), 2.0, Color(1.0, 0.3, 0.55))
