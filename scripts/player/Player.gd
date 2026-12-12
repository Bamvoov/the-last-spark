extends CharacterBody2D

signal cave_meteor_impacted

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
const CAVE_BLOB_ATLAS := preload("res://assets/sprites/player/cave_blob.png")
const CAVE_CRAWL_SPEED := 69.375
const CAVE_RECOVERY_DISTANCE := 90.0
const DEEP_CAVE_SPRITE_SCALE := 2.0
const CAVE_BLOB_FRAME_SIZE := 24
const CAVE_BLOB_FOOT_OFFSET := 9.0
const CAVE_FALL_GRAVITY := 625.0
const CAVE_IMPACT_SPEED := 50.0
const CAVE_RECOVERY_TIME := 0.16

@onready var visuals: Node2D = $Visuals
@onready var anim_sprite: AnimatedSprite2D = $Visuals/AnimatedSprite2D
@onready var trail_particles: CPUParticles2D = $TrailParticles
@onready var point_light: PointLight2D = $PointLight2D
@onready var camera: Camera2D = $Camera2D

var blob_only_mode: bool = false
var _cave_descent_active: bool = false
var _cave_sprite: AnimatedSprite2D
var _cave_floor: StaticBody2D
var _cave_hit_rock := false
var _cave_spin := 0.0
var _cave_squash := 0.0
var _cave_settle_left := 0.0
var _cave_collecting := false
var _cave_recovery_distance := 0.0
var _cave_step_time := 0.0
var _cave_step_direction := 0.0
var _cave_flash := 0.0
var _cave_glow: Sprite2D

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


var _base_sprite_y := 0.0


func _ready() -> void:
	add_to_group("player")
	_setup_animations()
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


func begin_cave_descent(dungeon_floor: StaticBody2D, initial_velocity: Vector2) -> void:
	blob_only_mode = true
	_cave_descent_active = true
	_cave_floor = dungeon_floor
	velocity = initial_velocity
	air_jumps_left = 0
	anim_sprite.hide()
	trail_particles.emitting = true
	trail_particles.amount = 5
	trail_particles.lifetime = 0.48
	trail_particles.scale_amount_min = 0.6
	trail_particles.scale_amount_max = 1.15
	trail_particles.color.a = 0.33
	point_light.hide()

	var glow := Sprite2D.new()
	glow.texture = VFXUtil.make_radial_texture(50, Color(1.0, 0.79, 0.29, 0.55), Color(1.0, 0.65, 0.16, 0.0))
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	glow.material = unshaded
	visuals.add_child(glow)
	_cave_glow = glow
	trail_particles.material = unshaded

	var frames := SpriteFrames.new()
	_add_cave_animation(frames, &"fall", 0, [0, 1, 2, 3], 10.0)
	_add_cave_animation(frames, &"squash", 1, [0, 1], 15.0, false)
	_add_cave_animation(frames, &"idle", 1, [1, 2, 1, 3], 4.0)
	_add_cave_animation(frames, &"slide", 2, [0, 1, 2, 3], 9.0)
	_add_cave_animation(frames, &"crawl", 2, [3, 2, 1, 2], 7.0)
	_cave_sprite = AnimatedSprite2D.new()
	_cave_sprite.name = "CaveBlob"
	_cave_sprite.sprite_frames = frames
	_cave_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cave_sprite.material = unshaded
	_cave_sprite.rotation = Vector2.DOWN.angle_to(velocity)
	visuals.add_child(_cave_sprite)
	play_cave_pose(&"fall")


func _add_cave_animation(frames: SpriteFrames, pose: StringName, row: int, columns: Array[int], fps: float, loop := true) -> void:
	frames.add_animation(pose)
	frames.set_animation_speed(pose, fps)
	frames.set_animation_loop(pose, loop)
	for column in columns:
		var frame := AtlasTexture.new()
		frame.atlas = CAVE_BLOB_ATLAS
		frame.region = Rect2(column * CAVE_BLOB_FRAME_SIZE, row * CAVE_BLOB_FRAME_SIZE, CAVE_BLOB_FRAME_SIZE, CAVE_BLOB_FRAME_SIZE)
		frames.add_frame(pose, frame)


func play_cave_pose(pose: StringName) -> void:
	if _cave_sprite.animation != pose:
		_cave_sprite.play(pose)


func _set_cave_compression(amount: float) -> void:
	_cave_sprite.scale = Vector2(1.0 + amount * 0.5, 1.0 - amount)
	_cave_sprite.position.y = CAVE_BLOB_FOOT_OFFSET * amount


func _play_cave_impact(on_dungeon_floor: bool) -> void:
	SoundFX.play_hit()

	var flecks := CPUParticles2D.new()
	flecks.name = "CaveImpactFlecks"
	flecks.emitting = false
	flecks.one_shot = true
	flecks.explosiveness = 1.0
	flecks.amount = 2 if on_dungeon_floor else 3
	flecks.lifetime = 0.24
	flecks.direction = Vector2.UP if on_dungeon_floor else Vector2(0.55, -1.0).normalized()
	flecks.spread = 46.0
	flecks.initial_velocity_min = 27.0
	flecks.initial_velocity_max = 47.0
	flecks.gravity = Vector2(0.0, 175.0)
	flecks.scale_amount_min = 1.0
	flecks.scale_amount_max = 1.75
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	fade.colors = PackedColorArray([Color(1.0, 0.78, 0.37), Color(1.0, 0.65, 0.24), Color(1.0, 0.55, 0.14, 0.0)])
	flecks.color_ramp = fade
	flecks.material = _cave_sprite.material
	get_parent().add_child(flecks)
	flecks.global_position = global_position + Vector2(4.0, 4.0)
	flecks.finished.connect(flecks.queue_free)
	flecks.emitting = true


func _finish_cave_descent() -> void:
	velocity = Vector2.ZERO
	apply_floor_snap()
	_cave_descent_active = false
	_cave_recovery_distance = CAVE_RECOVERY_DISTANCE
	_cave_sprite.rotation = 0.0
	_set_cave_compression(0.0)
	play_cave_pose(&"idle")
	GameState.show_message("A/D Move · Space Jump")


func begin_cave_collection(silhouette: ShaderMaterial) -> void:
	_cave_collecting = true
	velocity = Vector2.ZERO
	play_cave_pose(&"idle")
	_set_cave_compression(0.0)
	_cave_sprite.pause()
	_cave_sprite.material = silhouette
	set_sprite_scale(DEEP_CAVE_SPRITE_SCALE)
	# The scaled idle frames end at y = 3.5. Match the cave blob's y = 9 foot.
	anim_sprite.position.y = CAVE_BLOB_FOOT_OFFSET - 3.5
	anim_sprite.flip_h = _cave_sprite.flip_h
	anim_sprite.material = silhouette
	anim_sprite.play(&"idle")
	anim_sprite.set_frame_and_progress(0, 0.0)
	anim_sprite.pause()


func show_cave_evolution(evolved: bool) -> void:
	_cave_sprite.visible = not evolved
	anim_sprite.visible = evolved


func _cave_recovery_speed(input_dir: float, delta: float) -> float:
	var recovery := 1.0 - _cave_recovery_distance / CAVE_RECOVERY_DISTANCE
	var direction := signf(input_dir)
	if direction != _cave_step_direction:
		_cave_step_time = 0.0
		_cave_step_direction = direction
	if is_zero_approx(input_dir):
		_set_cave_compression(0.0)
		return 0.0

	var cycle := lerpf(0.62, 0.32, recovery)
	var phase := _cave_step_time / cycle
	_cave_step_time = fposmod(_cave_step_time + delta, cycle)
	var push_end := lerpf(0.52, 0.9, recovery)
	var push := 1.0 - smoothstep(push_end - 0.12, push_end, phase)
	var effort := 1.0 - smoothstep(0.0, 1.0, recovery)
	_set_cave_compression((1.0 - push) * effort * 0.24)
	var speed := lerpf(0.25, 1.0, smoothstep(0.0, 1.0, recovery))
	return input_dir * CAVE_CRAWL_SPEED * speed * lerpf(1.0, push, effort)


func is_cave_meteor_falling() -> bool:
	return _cave_descent_active and not _cave_hit_rock and _cave_settle_left <= 0.0


func cave_glow_energy() -> float:
	return 0.40 + _cave_flash + sin(_pulse_t * 11.0) * (0.024 if _cave_descent_active else 0.008)


func _update_cave_descent(delta: float) -> void:
	_cave_squash = move_toward(_cave_squash, 0.0, delta * 2.0)
	_set_cave_compression(_cave_squash)

	if _cave_settle_left > 0.0:
		_cave_settle_left -= delta
		_cave_sprite.rotation = rotate_toward(_cave_sprite.rotation, 0.0, delta * 12.0)
		if _cave_settle_left <= 0.0:
			_finish_cave_descent()
		return

	velocity.y = minf(MAX_FALL_SPEED, velocity.y + CAVE_FALL_GRAVITY * delta)
	if _cave_hit_rock:
		_cave_sprite.rotation += _cave_spin * delta
	else:
		_cave_sprite.rotation = Vector2.DOWN.angle_to(velocity) + sin(_pulse_t * 13.0) * 0.11
	var supported := false
	var time_left := delta
	for sweep in range(3):
		var motion := velocity * time_left
		if motion.is_zero_approx():
			break
		var hit := move_and_collide(motion)
		if hit == null:
			break
		var normal := hit.get_normal()
		if hit.get_collider() == _cave_floor and normal.dot(Vector2.UP) > 0.9:
			velocity = Vector2.ZERO
			_cave_settle_left = CAVE_RECOVERY_TIME
			_cave_squash = 0.28
			_set_cave_compression(_cave_squash)
			play_cave_pose(&"squash")
			_cave_flash = 0.14
			_play_cave_impact(true)
			return
		var impact_speed := -velocity.dot(normal)
		if impact_speed <= 0.0:
			break
		supported = impact_speed < CAVE_IMPACT_SPEED
		_respond_to_cave_rock(normal, impact_speed)
		# Spend the remainder of this tick moving away from the contact.
		time_left *= minf(hit.get_remainder().length() / motion.length(), 1.0)

	if _cave_squash > 0.08:
		play_cave_pose(&"squash")
	elif supported:
		play_cave_pose(&"slide")
	else:
		play_cave_pose(&"fall")


func _respond_to_cave_rock(normal: Vector2, impact_speed: float) -> void:
	var tangent := Vector2(-normal.y, normal.x)
	var along := velocity.dot(tangent)
	var surface_angle := tangent.angle()
	if not _cave_hit_rock:
		_cave_hit_rock = true
		cave_meteor_impacted.emit()
		_cave_squash = 0.31
		_cave_sprite.rotation = surface_angle
		_cave_spin = -5.6
		velocity = tangent * (along * 0.14) + normal * (impact_speed * 0.68)
		shake_camera(1.5)
		_play_cave_impact(false)
	elif impact_speed >= CAVE_IMPACT_SPEED:
		_cave_squash = 0.24
		_cave_flash = -0.15
		_cave_sprite.rotation = surface_angle
		_cave_spin = 4.8
		velocity = tangent * (along * 0.43) + normal * (impact_speed * 0.26)
	else:
		_cave_sprite.rotation = rotate_toward(_cave_sprite.rotation, surface_angle, 0.18)
		_cave_spin = 0.0
		velocity = tangent * clampf(along * 0.985, -140.0, 140.0)


func set_camera_limits(left: int, top: int, right: int, bottom: int) -> void:
	if camera:
		camera.limit_left = left
		camera.limit_top = top
		camera.limit_right = right
		camera.limit_bottom = bottom


func set_sprite_scale(mult: float) -> void:
	anim_sprite.scale = Vector2.ONE * 1.75 * mult
	_base_sprite_y = -8.0 * (mult - 1.0) * 1.75
	anim_sprite.position.y = _base_sprite_y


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

	if _cave_descent_active:
		_update_cave_descent(delta)
		_update_visuals(delta)
		return

	if _cave_collecting:
		_update_visuals(delta)
		return

	var input_dir := Input.get_axis("move_left", "move_right")
	if input_dir != 0.0 and not is_dashing:
		facing = 1 if input_dir > 0.0 else -1

	if not blob_only_mode and Input.is_action_just_pressed("jump"):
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
		if _cave_recovery_distance > 0.0 and is_on_floor():
			velocity.x = _cave_recovery_speed(input_dir, delta)
		elif input_dir != 0.0:
			var movement_speed := CAVE_CRAWL_SPEED if blob_only_mode else SPEED
			velocity.x = move_toward(velocity.x, input_dir * movement_speed, ACCEL * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)

		# Jump & Double Jump
		if not blob_only_mode and jump_buffer_timer > 0.0:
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

	var starting_x := global_position.x
	var recovering_on_floor := _cave_recovery_distance > 0.0 and is_on_floor()
	move_and_slide()
	if recovering_on_floor and is_on_floor() and input_dir != 0.0:
		var distance := maxf(0.0, (global_position.x - starting_x) * signf(input_dir))
		_cave_recovery_distance = maxf(0.0, _cave_recovery_distance - distance)
		if _cave_recovery_distance == 0.0:
			_set_cave_compression(0.0)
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
	if blob_only_mode:
		_cave_flash = move_toward(_cave_flash, 0.0, 0.65 * delta)
		_cave_glow.modulate.a = 0.78 + _cave_flash + sin(_pulse_t * 3.2) * 0.07
		trail_particles.emitting = (_cave_descent_active or absf(velocity.x) > 10.0) and not _cave_collecting
		if not _cave_descent_active and not _cave_collecting:
			_cave_sprite.flip_h = facing < 0
			if not is_on_floor():
				play_cave_pose(&"fall")
			elif absf(velocity.x) > 5.0:
				play_cave_pose(&"crawl")
			else:
				play_cave_pose(&"idle")
	else:
		_update_standard_sprite(delta)

	point_light.energy = 1.25 + sin(_pulse_t * 4.0) * 0.12
	visuals.modulate.a = 0.45 if invuln_timer > 0.0 and int(_pulse_t * 24.0) % 2 == 0 else 1.0


func _update_standard_sprite(delta: float) -> void:
	anim_sprite.flip_h = facing < 0
	if is_dashing:
		if anim_sprite.animation != "dash":
			anim_sprite.play("dash")
		anim_sprite.rotation += 14.0 * delta
		anim_sprite.position = Vector2(0.0, _base_sprite_y)
	elif absf(velocity.x) > 15.0 or not is_on_floor():
		if anim_sprite.animation != "move":
			anim_sprite.play("move")
		anim_sprite.rotation = lerpf(anim_sprite.rotation, facing * 0.1, 16.0 * delta)
		anim_sprite.position.y = _base_sprite_y + (sin(_pulse_t * 16.0) * 1.5 if is_on_floor() else 0.0)
	else:
		if anim_sprite.animation != "idle":
			anim_sprite.play("idle")
		anim_sprite.rotation = lerpf(anim_sprite.rotation, 0.0, 16.0 * delta)
		anim_sprite.position = Vector2(0.0, _base_sprite_y)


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
