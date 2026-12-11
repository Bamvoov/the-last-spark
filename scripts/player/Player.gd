extends CharacterBody2D

const SPEED := 185.0
const ACCEL := 1400.0
const FRICTION := 1600.0
const JUMP_VELOCITY := -335.0
const GRAVITY := 980.0
const MAX_FALL_SPEED := 520.0

const DASH_SPEED := 430.0
const DASH_DURATION := 0.16
const DASH_COOLDOWN := 0.55

const SHORT_ATTACK_CD := 0.26
const LONG_ATTACK_CD := 0.28
const LONG_ATTACK_COST := 18.0
const ENERGY_REGEN := 16.0

const LightSlashScene := preload("res://scenes/player/LightSlash.tscn")
const LightBoltScene := preload("res://scenes/player/LightBolt.tscn")

const TEX_IDLE_0 := preload("res://assets/sprites/player/idle_0.png")
const TEX_IDLE_1 := preload("res://assets/sprites/player/idle_1.png")
const TEX_IDLE_2 := preload("res://assets/sprites/player/idle_2.png")
const TEX_MOVE_0 := preload("res://assets/sprites/player/move_0.png")
const TEX_DASH_0 := preload("res://assets/sprites/player/dash_0.png")

@onready var visuals: Node2D = $Visuals
@onready var anim_sprite: AnimatedSprite2D = $Visuals/AnimatedSprite2D
@onready var trail_particles: CPUParticles2D = $TrailParticles
@onready var point_light: PointLight2D = $PointLight2D
@onready var camera: Camera2D = $Camera2D

var blob_only_mode: bool = false
var intro_falling: bool = false
var _blob_sprite: Sprite2D

var facing: int = 1
var air_jumps_left: int = 1
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0

var is_dashing: bool = false
var dash_timer: float = 0.0
var dash_cd_timer: float = 0.0
var can_air_dash: bool = true

var short_cd_timer: float = 0.0
var long_cd_timer: float = 0.0
var invuln_timer: float = 0.0
var dead: bool = false

var _shake_amount: float = 0.0
var _pulse_t: float = 0.0


func _ready() -> void:
	add_to_group("player")
	_setup_animations()
	_blob_sprite = Sprite2D.new()
	_blob_sprite.texture = VFXUtil.make_radial_texture(48, Color(1.0, 0.98, 0.85, 1.0), Color(1.0, 0.72, 0.2, 0.0))
	_blob_sprite.scale = Vector2(0.7, 0.7)
	_blob_sprite.visible = blob_only_mode
	visuals.add_child(_blob_sprite)
	anim_sprite.visible = not blob_only_mode
	point_light.texture = VFXUtil.make_radial_texture(256, Color(1.0, 0.9, 0.65, 1.0), Color(1.0, 0.55, 0.1, 0.0))


func _setup_animations() -> void:
	var sf := SpriteFrames.new()
	sf.add_animation("idle")
	sf.set_animation_speed("idle", 7.0)
	sf.set_animation_loop("idle", true)
	sf.add_frame("idle", TEX_IDLE_0)
	sf.add_frame("idle", TEX_IDLE_1)
	sf.add_frame("idle", TEX_IDLE_2)
	sf.add_frame("idle", TEX_IDLE_1)

	sf.add_animation("move")
	sf.set_animation_speed("move", 10.0)
	sf.set_animation_loop("move", true)
	sf.add_frame("move", TEX_MOVE_0)

	sf.add_animation("dash")
	sf.set_animation_speed("dash", 12.0)
	sf.set_animation_loop("dash", true)
	sf.add_frame("dash", TEX_DASH_0)

	anim_sprite.sprite_frames = sf
	anim_sprite.play("idle")


func set_camera_limits(left: int, top: int, right: int, bottom: int) -> void:
	if camera:
		camera.limit_left = left
		camera.limit_top = top
		camera.limit_right = right
		camera.limit_bottom = bottom


func shake_camera(amount: float = 5.0) -> void:
	_shake_amount = maxf(_shake_amount, amount)


func _physics_process(delta: float) -> void:
	if dead:
		return

	_pulse_t += delta
	_update_timers(delta)
	_update_camera_shake(delta)
	GameState.restore_energy(ENERGY_REGEN * delta)

	if Input.is_action_just_pressed("restart"):
		GameState.restart_current_level()
		return

	# Check fall out of world
	if global_position.y > camera.limit_bottom + 80:
		_die()
		return

	if intro_falling:
		velocity.x = 0.0
		velocity.y = minf(MAX_FALL_SPEED * 0.72, velocity.y + GRAVITY * 0.65 * delta)
		move_and_slide()
		if is_on_floor():
			intro_falling = false
			visuals.scale = Vector2(1.35, 0.7)
			shake_camera(4.5)
			SoundFX.play_hit()
			VFXUtil.spawn_burst(get_parent(), global_position + Vector2(0, 8), Color(1.0, 0.9, 0.5), 18, 110.0)
			GameState.show_message("A shattered spark awakens in the dark...")
		_update_visuals(delta)
		return

	var input_dir := Input.get_axis("move_left", "move_right")
	if input_dir != 0.0 and not is_dashing:
		facing = 1 if input_dir > 0.0 else -1

	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = 0.12

	if not blob_only_mode and Input.is_action_just_pressed("dash") and dash_cd_timer <= 0.0 and not is_dashing:
		if is_on_floor() or can_air_dash:
			_start_dash(input_dir)

	if not blob_only_mode and Input.is_action_just_pressed("attack_short") and short_cd_timer <= 0.0:
		_do_short_attack()

	if not blob_only_mode and Input.is_action_just_pressed("attack_long") and long_cd_timer <= 0.0:
		_do_long_attack()

	if is_dashing:
		velocity.x = facing * DASH_SPEED
		velocity.y = 0.0
		dash_timer -= delta
		if dash_timer <= 0.0:
			is_dashing = false
			velocity.x *= 0.55
	else:
		# Gravity
		if is_on_floor():
			coyote_timer = 0.12
			air_jumps_left = 0 if blob_only_mode else 1
			can_air_dash = not blob_only_mode
		else:
			coyote_timer -= delta
			velocity.y = minf(MAX_FALL_SPEED, velocity.y + GRAVITY * delta)

		# Horizontal movement
		if input_dir != 0.0:
			velocity.x = move_toward(velocity.x, input_dir * SPEED, ACCEL * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)

		# Jump & Double Jump
		if jump_buffer_timer > 0.0:
			if coyote_timer > 0.0:
				velocity.y = JUMP_VELOCITY
				coyote_timer = 0.0
				jump_buffer_timer = 0.0
				visuals.scale = Vector2(0.78, 1.28)
				SoundFX.play_jump()
				VFXUtil.spawn_burst(get_parent(), global_position + Vector2(0, 10), Color(1.0, 0.9, 0.5), 7, 65.0)
			elif air_jumps_left > 0:
				velocity.y = JUMP_VELOCITY * 0.92
				air_jumps_left -= 1
				jump_buffer_timer = 0.0
				visuals.scale = Vector2(0.75, 1.32)
				SoundFX.play_double_jump()
				VFXUtil.spawn_burst(get_parent(), global_position + Vector2(0, 8), Color(1.0, 0.95, 0.75), 12, 95.0)

		if Input.is_action_just_released("jump") and velocity.y < -120.0:
			velocity.y *= 0.5

	move_and_slide()
	_update_visuals(delta)


func _update_timers(delta: float) -> void:
	if jump_buffer_timer > 0.0:
		jump_buffer_timer -= delta
	if dash_cd_timer > 0.0:
		dash_cd_timer -= delta
	if short_cd_timer > 0.0:
		short_cd_timer -= delta
	if long_cd_timer > 0.0:
		long_cd_timer -= delta
	if invuln_timer > 0.0:
		invuln_timer -= delta


func _update_camera_shake(delta: float) -> void:
	if _shake_amount > 0.0:
		camera.offset = Vector2(randf_range(-_shake_amount, _shake_amount), randf_range(-_shake_amount, _shake_amount))
		_shake_amount = move_toward(_shake_amount, 0.0, 22.0 * delta)
	else:
		camera.offset = Vector2.ZERO


func _update_visuals(delta: float) -> void:
	visuals.scale = visuals.scale.lerp(Vector2.ONE, 14.0 * delta)
	if _blob_sprite:
		_blob_sprite.visible = blob_only_mode
		var bp := 0.7 + sin(_pulse_t * 5.0) * 0.06
		_blob_sprite.scale = Vector2(bp, bp)
	anim_sprite.visible = not blob_only_mode
	anim_sprite.flip_h = facing < 0

	if is_dashing:
		if anim_sprite.animation != "dash":
			anim_sprite.play("dash")
		anim_sprite.rotation += 14.0 * delta
		anim_sprite.position = Vector2.ZERO
	elif absf(velocity.x) > 15.0 or not is_on_floor():
		if anim_sprite.animation != "move":
			anim_sprite.play("move")
		anim_sprite.rotation = lerpf(anim_sprite.rotation, facing * 0.1, 16.0 * delta)
		anim_sprite.position.y = sin(_pulse_t * 16.0) * 1.5 if is_on_floor() else 0.0
	else:
		if anim_sprite.animation != "idle":
			anim_sprite.play("idle")
		anim_sprite.rotation = lerpf(anim_sprite.rotation, 0.0, 16.0 * delta)
		anim_sprite.position = Vector2.ZERO

	point_light.energy = 1.25 + sin(_pulse_t * 4.0) * 0.12

	if invuln_timer > 0.0:
		visuals.modulate.a = 0.45 if int(_pulse_t * 24.0) % 2 == 0 else 1.0
	else:
		visuals.modulate.a = 1.0


func _start_dash(input_dir: float) -> void:
	if input_dir != 0.0:
		facing = 1 if input_dir > 0.0 else -1
	if not is_on_floor():
		can_air_dash = false
	is_dashing = true
	dash_timer = DASH_DURATION
	dash_cd_timer = DASH_COOLDOWN
	invuln_timer = maxf(invuln_timer, DASH_DURATION + 0.04)
	visuals.scale = Vector2(1.35, 0.72)
	SoundFX.play_dash()
	VFXUtil.spawn_burst(get_parent(), global_position, Color(1.0, 0.9, 0.45), 14, 130.0)


func _do_short_attack() -> void:
	short_cd_timer = SHORT_ATTACK_CD
	var slash := LightSlashScene.instantiate()
	slash.direction = facing
	slash.global_position = global_position + Vector2(facing * 12, 0)
	get_parent().add_child(slash)
	SoundFX.play_slash()


func _do_long_attack() -> void:
	if not GameState.use_energy(LONG_ATTACK_COST):
		return
	long_cd_timer = LONG_ATTACK_CD
	var bolt := LightBoltScene.instantiate()
	var dir := Vector2(facing, 0)
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var mouse_dir := (get_global_mouse_position() - global_position).normalized()
		if mouse_dir.length() > 0.1:
			dir = mouse_dir
			facing = 1 if dir.x >= 0.0 else -1
	bolt.velocity_dir = dir
	bolt.global_position = global_position + dir * 14.0
	get_parent().add_child(bolt)
	SoundFX.play_bolt()


func take_damage(amount: int, knockback: Vector2 = Vector2.ZERO) -> void:
	if dead or invuln_timer > 0.0 or is_dashing:
		return
	GameState.damage_player(amount)
	SoundFX.play_player_hurt()
	shake_camera(6.5)
	VFXUtil.spawn_burst(get_parent(), global_position, Color(1.0, 0.35, 0.25), 14, 120.0)
	if GameState.hp <= 0:
		_die()
		return
	invuln_timer = 0.95
	if knockback != Vector2.ZERO:
		velocity = knockback


func _die() -> void:
	if dead:
		return
	dead = true
	visible = false
	VFXUtil.spawn_burst(get_parent(), global_position, Color(1.0, 0.85, 0.3), 26, 160.0)
	await get_tree().create_timer(0.85).timeout
	GameState.restart_current_level()
