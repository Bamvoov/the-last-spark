extends CharacterBody2D

@export var max_hp: int = 24
@export var arena_left_x: float = 1750.0
@export var arena_right_x: float = 2280.0
@export var arena_floor_y: float = 288.0

const ShadowOrbScene := preload("res://scenes/entities/ShadowOrb.tscn")

enum State { IDLE, HOVER, DASH_WINDUP, DASH, BARRAGE, SLAM_WINDUP, SLAM }

var hp: int
var active: bool = false
var dead: bool = false
var state: State = State.IDLE
var _state_timer: float = 0.0
var _t: float = 0.0
var _flash_timer: float = 0.0
var _dash_dir: int = -1
var _home_pos: Vector2


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	_home_pos = global_position


func activate() -> void:
	if active or dead:
		return
	active = true
	state = State.HOVER
	_state_timer = 1.6
	SoundFX.play_boss_roar()
	GameState.boss_active = true
	GameState.boss_started.emit("UMBRAL ECLIPSE", max_hp)
	GameState.show_message("UMBRAL ECLIPSE awakens! Shatter the darkness!")


func _physics_process(delta: float) -> void:
	if dead:
		return
	_t += delta
	if _flash_timer > 0.0:
		_flash_timer -= delta

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not active:
		if player and player.global_position.x >= arena_left_x - 30.0:
			activate()
		queue_redraw()
		return

	var phase2 := hp <= max_hp / 2
	_state_timer -= delta

	match state:
		State.HOVER:
			var target := Vector2(
				lerpf(arena_left_x + 70.0, arena_right_x - 70.0, 0.5 + 0.42 * sin(_t * (1.7 if phase2 else 1.2))),
				arena_floor_y - 105.0 + sin(_t * 3.0) * 14.0
			)
			global_position = global_position.lerp(target, 3.5 * delta)
			if _state_timer <= 0.0:
				_pick_next_attack(player, phase2)

		State.BARRAGE:
			if _state_timer <= 0.0:
				_fire_spread(player, 5 if phase2 else 3)
				state = State.HOVER
				_state_timer = 1.1 if phase2 else 1.5

		State.DASH_WINDUP:
			global_position.y = lerpf(global_position.y, arena_floor_y - 26.0, 6.0 * delta)
			if _state_timer <= 0.0:
				state = State.DASH
				_state_timer = 0.65
				SoundFX.play_dash()

		State.DASH:
			var dash_spd := 360.0 if phase2 else 290.0
			global_position.x += _dash_dir * dash_spd * delta
			global_position.x = clampf(global_position.x, arena_left_x + 28.0, arena_right_x - 28.0)
			if _state_timer <= 0.0:
				state = State.HOVER
				_state_timer = 1.0 if phase2 else 1.4

		State.SLAM_WINDUP:
			if player:
				global_position.x = lerpf(global_position.x, clampf(player.global_position.x, arena_left_x + 40.0, arena_right_x - 40.0), 4.0 * delta)
			global_position.y = lerpf(global_position.y, arena_floor_y - 140.0, 4.0 * delta)
			if _state_timer <= 0.0:
				state = State.SLAM
				_state_timer = 0.35

		State.SLAM:
			global_position.y = move_toward(global_position.y, arena_floor_y - 22.0, 560.0 * delta)
			if global_position.y >= arena_floor_y - 24.0 or _state_timer <= 0.0:
				_spawn_shockwave()
				if player and player.has_method("shake_camera"):
					player.shake_camera(7.0)
				state = State.HOVER
				_state_timer = 1.2

	_check_player_touch(player)
	queue_redraw()


func _pick_next_attack(player: Node2D, phase2: bool) -> void:
	var roll := randi() % (3 if phase2 else 2)
	match roll:
		0:
			state = State.BARRAGE
			_state_timer = 0.35
		1:
			state = State.DASH_WINDUP
			_state_timer = 0.45 if phase2 else 0.6
			if player:
				_dash_dir = 1 if player.global_position.x > global_position.x else -1
		2:
			state = State.SLAM_WINDUP
			_state_timer = 0.55


func _fire_spread(player: Node2D, count: int) -> void:
	var base_dir := Vector2.LEFT
	if player:
		base_dir = (player.global_position - global_position).normalized()
	var spread := 0.24
	var half := float(count - 1) * 0.5
	for i in count:
		var angle := (float(i) - half) * spread
		var orb := ShadowOrbScene.instantiate()
		orb.velocity_dir = base_dir.rotated(angle)
		orb.speed = 185.0
		orb.global_position = global_position
		get_parent().add_child(orb)


func _spawn_shockwave() -> void:
	SoundFX.play_boss_roar()
	VFXUtil.spawn_burst(get_parent(), global_position + Vector2(0, 14), Color(0.85, 0.2, 0.95), 18, 150.0)
	for dir_x in [-1.0, 1.0]:
		var orb := ShadowOrbScene.instantiate()
		orb.velocity_dir = Vector2(dir_x, -0.06).normalized()
		orb.speed = 210.0
		orb.global_position = global_position + Vector2(dir_x * 16.0, 6.0)
		get_parent().add_child(orb)


func _check_player_touch(player: Node2D) -> void:
	if player and global_position.distance_to(player.global_position) < 28.0:
		if player.has_method("take_damage"):
			var kb := (player.global_position - global_position).normalized() * 220.0
			kb.y = -160.0
			player.take_damage(1, kb)


func take_damage(amount: int, _knockback: Vector2 = Vector2.ZERO) -> void:
	if dead or not active:
		return
	hp = maxi(0, hp - amount)
	_flash_timer = 0.12
	GameState.boss_hp_changed.emit(hp, max_hp)
	if hp <= 0:
		_die()


func _die() -> void:
	dead = true
	GameState.boss_active = false
	GameState.boss_defeated.emit()
	SoundFX.play_victory()
	VFXUtil.spawn_burst(get_parent(), global_position, Color(1.0, 0.88, 0.35), 40, 220.0)
	GameState.show_message("The Umbral Eclipse is shattered! Enter the Sun Gate!")
	queue_free()


func _draw() -> void:
	var phase2 := hp <= max_hp / 2
	var core_col := Color.WHITE if _flash_timer > 0.0 else Color(0.08, 0.02, 0.14, 1.0)
	var aura_col := Color(1.0, 0.2, 0.55, 0.9) if phase2 else Color(0.65, 0.2, 0.95, 0.9)

	# Outer eclipse corona
	draw_circle(Vector2.ZERO, 24.0 + sin(_t * 5.0) * 2.0, aura_col)
	draw_circle(Vector2.ZERO, 20.0, core_col)
	# Orbiting dark shards
	for i in 6:
		var ang := _t * (2.6 if phase2 else 1.5) + float(i) * (TAU / 6.0)
		var p := Vector2(cos(ang), sin(ang)) * 30.0
		draw_circle(p, 3.5, aura_col)
	# Glowing eyes
	draw_circle(Vector2(-7, -3), 3.0, Color(1.0, 0.3, 0.5))
	draw_circle(Vector2(7, -3), 3.0, Color(1.0, 0.3, 0.5))
