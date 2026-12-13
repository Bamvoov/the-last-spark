extends CharacterBody2D

signal cave_meteor_impacted
signal cave_landed

const SPEED := 277.5
const ACCEL := 2100.0
const FRICTION := 2400.0
const JUMP_VELOCITY := -335.0
const AIR_JUMP_VELOCITY := JUMP_VELOCITY * 0.92
const GRAVITY := 980.0
const MAX_FALL_SPEED := 520.0

const DASH_SPEED := 752.5
const DASH_DURATION := 0.16
const DASH_COOLDOWN := 0.55

const SHORT_ATTACK_CD := 0.26
const LONG_ATTACK_CD := 0.28
const LONG_ATTACK_COST := 18.0
const ENERGY_REGEN := 16.0
const ENABLE_RANGED_SHOOT := false

const LightSlashScene := preload("res://scenes/player/LightSlash.tscn")
const LightBoltScene := preload("res://scenes/player/LightBolt.tscn")

const TEX_IDLE_0 := preload("res://assets/sprites/player/idle_0.png")
const TEX_IDLE_1 := preload("res://assets/sprites/player/idle_1.png")
const TEX_IDLE_2 := preload("res://assets/sprites/player/idle_2.png")
const TEX_DASH_0 := preload("res://assets/sprites/player/dash_0.png")
const TEX_WINTER_IDLE := preload("res://assets/sprites/player_winter/idle.png")
const TEX_WINTER_MOVE_1 := preload("res://assets/sprites/player_winter/move_1.png")
const TEX_WINTER_MOVE_2 := preload("res://assets/sprites/player_winter/move_2.png")
const TEX_WINTER_JUMP := preload("res://assets/sprites/player_winter/jump.png")
const TEX_WINTER_DASH := preload("res://assets/sprites/player_winter/dash.png")
const TEX_BEAM_0 := preload("res://assets/sprites/player_winter/beam_0.png")
const TEX_BEAM_1 := preload("res://assets/sprites/player_winter/beam_1.png")
const TEX_BEAM_2 := preload("res://assets/sprites/player_winter/beam_2.png")
const TEX_BEAM_3 := preload("res://assets/sprites/player_winter/beam_3.png")
const TEX_BEAM_4 := preload("res://assets/sprites/player_winter/beam_4.png")
const TEX_HALO_IDLE := preload("res://assets/sprites/player_halo/idle.png")
const TEX_HALO_MOVE_1 := preload("res://assets/sprites/player_halo/move_1.png")
const TEX_HALO_MOVE_2 := preload("res://assets/sprites/player_halo/move_2.png")
const TEX_HALO_JUMP := preload("res://assets/sprites/player_halo/jump.png")
const TEX_WINGED_IDLE := preload("res://assets/sprites/player_winged_halo/idle.png")
const TEX_WINGED_MOVE_1 := preload("res://assets/sprites/player_winged_halo/move_1.png")
const TEX_WINGED_MOVE_2 := preload("res://assets/sprites/player_winged_halo/move_2.png")
const TEX_WINGED_JUMP := preload("res://assets/sprites/player_winged_halo/jump.png")
const TEX_LIGHT_SWORD := preload("res://assets/sprites/props/light_sword.png")
const CAVE_BLOB_ATLAS := preload("res://assets/sprites/player/cave_blob.png")
const CAVE_CRAWL_SPEED := 69.375
const CAVE_RECOVERY_DISTANCE := 90.0
const DEEP_CAVE_SPRITE_SCALE := 2.0
const CAVE_BLOB_FRAME_SIZE := 24
const CAVE_BLOB_FOOT_OFFSET := 9.0
const CAVE_FALL_GRAVITY := 625.0
const CAVE_IMPACT_SPEED := 50.0
const CAVE_RECOVERY_TIME := 0.16

const TEX_BLOB_FALL_0 := preload("res://assets/sprites/player_blob/fall_0.png")
const TEX_BLOB_FALL_1 := preload("res://assets/sprites/player_blob/fall_1.png")
const TEX_BLOB_FALL_2 := preload("res://assets/sprites/player_blob/fall_2.png")
const TEX_BLOB_FALL_3 := preload("res://assets/sprites/player_blob/fall_3.png")
const TEX_BLOB_BOUNCE_0 := preload("res://assets/sprites/player_blob/bounce_0.png")
const TEX_BLOB_BOUNCE_1 := preload("res://assets/sprites/player_blob/bounce_1.png")
const TEX_BLOB_BOUNCE_2 := preload("res://assets/sprites/player_blob/bounce_2.png")
const TEX_BLOB_BOUNCE_3 := preload("res://assets/sprites/player_blob/bounce_3.png")
const TEX_BLOB_IDLE_0 := preload("res://assets/sprites/player_blob/blob_0.png")
const TEX_BLOB_IDLE_1 := preload("res://assets/sprites/player_blob/blob_1.png")
const TEX_BLOB_IDLE_2 := preload("res://assets/sprites/player_blob/blob_2.png")
const TEX_BLOB_IDLE_3 := preload("res://assets/sprites/player_blob/blob_3.png")

@onready var visuals: Node2D = $Visuals
@onready var anim_sprite: AnimatedSprite2D = $Visuals/AnimatedSprite2D
@onready var trail_particles: CPUParticles2D = $TrailParticles
@onready var point_light: PointLight2D = $PointLight2D
@onready var camera: Camera2D = $Camera2D

var blob_only_mode: bool = false
var sword_locked: bool = false
var last_stand: bool = false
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
var _first_jump_origin_y := INF
var _dash_ghosts_emitted := 0
var _dash_streak: Polygon2D
var _dash_streak_core: Polygon2D
var _dash_start_position: Vector2
var _dash_recovery := 0.0

var air_jumps_left: int = 1
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0

var is_dashing: bool = false
var dash_timer: float = 0.0
var dash_cd_timer: float = 0.0
var can_air_dash: bool = true

var short_cd_timer: float = 0.0
var long_cd_timer: float = 0.0
@export var max_charges: int = 3
@export var recharge_time: float = 5.0
var current_charges: int = 3
var _magic_recharge_timer: float = 0.0
var invuln_timer: float = 0.0
var knockback_timer: float = 0.0
var _pull_locked: bool = false
var buried_movement := false
var _cutscene_locked: bool = false
var dead: bool = false

var headwind_scale := 1.0
var cinematic_camera_offset := Vector2.ZERO
var _shake_amount: float = 0.0
var _pulse_t: float = 0.0
var _base_sprite_scale: float = 1.75
var _base_sprite_y: float = 0.0
var _slash_flip: int = 1
var _sword_sprite: Sprite2D
var _sword_swing_timer: float = 0.0
var _sword_swing_dir: int = 1
var _beam_anim_timer: float = 0.0
var _glow_halo: Sprite2D


func _ready() -> void:
	add_to_group("player")
	current_charges = max_charges
	_magic_recharge_timer = 0.0
	GameState.update_magic_state(current_charges, max_charges, 0.0)
	GameState.evolution_changed.connect(_on_evolution_changed)
	_setup_animations()
	var halo_mat := CanvasItemMaterial.new()
	halo_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_glow_halo = Sprite2D.new()
	_glow_halo.texture = VFXUtil.make_radial_texture(96, Color(1.0, 0.88, 0.35, 0.62), Color(1.0, 0.62, 0.08, 0.0))
	_glow_halo.material = halo_mat
	_glow_halo.z_index = -1
	visuals.add_child(_glow_halo)

	_sword_sprite = Sprite2D.new()
	_sword_sprite.texture = TEX_LIGHT_SWORD
	_sword_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sword_sprite.scale = Vector2(1.4, 1.4)
	_sword_sprite.visible = false
	visuals.add_child(_sword_sprite)
	point_light.range_layer_min = -100
	point_light.range_layer_max = 10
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
	sf.set_animation_speed("move", 11.0)
	sf.set_animation_loop("move", true)
	sf.add_frame("move", TEX_IDLE_0)
	sf.add_frame("move", TEX_IDLE_1)
	sf.add_frame("move", TEX_IDLE_2)
	sf.add_frame("move", TEX_IDLE_1)

	sf.add_animation("dash")
	sf.set_animation_speed("dash", 12.0)
	sf.set_animation_loop("dash", true)
	sf.add_frame("dash", TEX_DASH_0)

	sf.add_animation("winter_idle")
	sf.set_animation_speed("winter_idle", 1.0)
	sf.set_animation_loop("winter_idle", false)
	sf.add_frame("winter_idle", TEX_WINTER_IDLE)

	sf.add_animation("winter_move")
	sf.set_animation_speed("winter_move", 10.0)
	sf.set_animation_loop("winter_move", true)
	sf.add_frame("winter_move", TEX_WINTER_MOVE_1)
	sf.add_frame("winter_move", TEX_WINTER_MOVE_2)

	sf.add_animation("winter_jump")
	sf.set_animation_speed("winter_jump", 8.0)
	sf.set_animation_loop("winter_jump", true)
	sf.add_frame("winter_jump", TEX_WINTER_JUMP)

	sf.add_animation("winter_dash")
	sf.set_animation_speed("winter_dash", 12.0)
	sf.set_animation_loop("winter_dash", true)
	sf.add_frame("winter_dash", TEX_WINTER_DASH)

	sf.add_animation("winter_beam")
	sf.set_animation_speed("winter_beam", 16.0)
	sf.set_animation_loop("winter_beam", false)
	sf.add_frame("winter_beam", TEX_BEAM_0)
	sf.add_frame("winter_beam", TEX_BEAM_1)
	sf.add_frame("winter_beam", TEX_BEAM_2)
	sf.add_frame("winter_beam", TEX_BEAM_3)
	sf.add_frame("winter_beam", TEX_BEAM_4)

	_add_evolution_anims(sf, "halo_", TEX_HALO_IDLE, TEX_HALO_MOVE_1, TEX_HALO_MOVE_2, TEX_HALO_JUMP)
	_add_evolution_anims(sf, "winged_halo_", TEX_WINGED_IDLE, TEX_WINGED_MOVE_1, TEX_WINGED_MOVE_2, TEX_WINGED_JUMP)

	sf.add_animation("blob_fall")
	sf.set_animation_speed("blob_fall", 8.0)
	sf.set_animation_loop("blob_fall", true)
	sf.add_frame("blob_fall", TEX_BLOB_FALL_0)
	sf.add_frame("blob_fall", TEX_BLOB_FALL_1)
	sf.add_frame("blob_fall", TEX_BLOB_FALL_2)
	sf.add_frame("blob_fall", TEX_BLOB_FALL_3)

	sf.add_animation("blob_bounce")
	sf.set_animation_speed("blob_bounce", 10.0)
	sf.set_animation_loop("blob_bounce", false)
	sf.add_frame("blob_bounce", TEX_BLOB_BOUNCE_0)
	sf.add_frame("blob_bounce", TEX_BLOB_BOUNCE_1)
	sf.add_frame("blob_bounce", TEX_BLOB_BOUNCE_2)
	sf.add_frame("blob_bounce", TEX_BLOB_BOUNCE_3)

	sf.add_animation("blob_move")
	sf.set_animation_speed("blob_move", 9.0)
	sf.set_animation_loop("blob_move", true)
	sf.add_frame("blob_move", TEX_BLOB_IDLE_0)
	sf.add_frame("blob_move", TEX_BLOB_IDLE_1)
	sf.add_frame("blob_move", TEX_BLOB_IDLE_2)
	sf.add_frame("blob_move", TEX_BLOB_IDLE_3)

	sf.add_animation("blob_idle")
	sf.set_animation_speed("blob_idle", 3.5)
	sf.set_animation_loop("blob_idle", true)
	sf.add_frame("blob_idle", TEX_BLOB_IDLE_2)
	sf.add_frame("blob_idle", TEX_BLOB_IDLE_3)

	anim_sprite.sprite_frames = sf
	anim_sprite.play("idle")


func begin_cave_descent(dungeon_floor: StaticBody2D, initial_velocity := Vector2(24.0, 0.0)) -> void:
	blob_only_mode = true
	_cave_descent_active = true
	_cave_floor = dungeon_floor
	velocity = initial_velocity
	_cave_spin = 3.2
	air_jumps_left = 0
	anim_sprite.hide()
	trail_particles.emitting = true
	trail_particles.amount = 5
	trail_particles.lifetime = 0.48
	trail_particles.scale_amount_min = 0.6
	trail_particles.scale_amount_max = 1.15
	trail_particles.color.a = 0.33
	point_light.hide()
	_build_cave_visuals()
	_cave_sprite.rotation = Vector2.DOWN.angle_to(velocity)
	play_cave_pose(&"fall")


func collapse_to_spark() -> void:
	set_cutscene_locked(true)
	is_dashing = false
	invuln_timer = 0.0
	blob_only_mode = true
	_cave_collecting = true
	anim_sprite.hide()
	if _sword_sprite:
		_sword_sprite.hide()
	if _glow_halo:
		_glow_halo.hide()
	trail_particles.emitting = false
	visuals.rotation = 0.0
	visuals.scale = Vector2.ONE
	if not is_instance_valid(_cave_sprite):
		_build_cave_visuals()
	_cave_sprite.show()
	_cave_sprite.rotation = 0.0
	play_cave_pose(&"squash")


func _build_cave_visuals() -> void:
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
	visuals.add_child(_cave_sprite)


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
	cave_landed.emit()


func begin_cave_collection(silhouette: ShaderMaterial = null) -> void:
	_cave_collecting = true
	_cave_recovery_distance = 0.0
	velocity = Vector2.ZERO
	play_cave_pose(&"idle")
	_set_cave_compression(0.0)
	_cave_sprite.pause()
	if silhouette:
		_cave_sprite.material = silhouette
		anim_sprite.material = silhouette
	set_sprite_scale(DEEP_CAVE_SPRITE_SCALE)
	anim_sprite.flip_h = _cave_sprite.flip_h
	anim_sprite.play(&"idle")
	anim_sprite.set_frame_and_progress(0, 0.0)
	anim_sprite.pause()


func show_cave_evolution(evolved: bool) -> void:
	_cave_sprite.visible = not evolved
	anim_sprite.visible = evolved


func finish_cave_evolution() -> void:
	_cave_collecting = false
	blob_only_mode = false
	sword_locked = true
	_cutscene_locked = false
	if _cave_sprite:
		_cave_sprite.hide()
	if _cave_glow:
		_cave_glow.hide()
	point_light.show()
	anim_sprite.material = null
	set_sprite_scale(DEEP_CAVE_SPRITE_SCALE)
	anim_sprite.visible = true
	anim_sprite.play(&"idle")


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
	_base_sprite_scale = 1.75 * mult
	_base_sprite_y = -8.0 * (mult - 1.0) * 1.75
	if anim_sprite:
		anim_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
		anim_sprite.position.y = _base_sprite_y


func shake_camera(amount: float = 5.0) -> void:
	_shake_amount = maxf(_shake_amount, amount)


func _physics_process(delta: float) -> void:
	if dead:
		return

	_pulse_t += delta
	_update_timers(delta)
	_update_camera_shake(delta)
	_update_magic_recharge(delta)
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

	if _cutscene_locked:
		velocity = Vector2.ZERO
		_update_visuals(delta)
		return

	if buried_movement:
		var struggle := Input.get_axis("move_left", "move_right")
		if not is_zero_approx(struggle):
			facing = 1 if struggle > 0.0 else -1
		velocity.x = move_toward(velocity.x, struggle * SPEED * 0.2, ACCEL * delta)
		velocity.y = minf(MAX_FALL_SPEED, velocity.y + GRAVITY * delta)
		move_and_slide()
		_update_visuals(delta)
		return

	if _pull_locked:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
		if not is_on_floor():
			velocity.y = minf(MAX_FALL_SPEED, velocity.y + GRAVITY * delta)
		move_and_slide()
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

	if not blob_only_mode and not sword_locked and GameState.has_light_sword and Input.is_action_just_pressed("attack_short") and short_cd_timer <= 0.0:
		_do_short_attack()

	if GameState.has_soul_beam and not blob_only_mode and Input.is_action_just_pressed("soul_beam") and long_cd_timer <= 0.0:
		var aim := Vector2(input_dir, Input.get_axis("soul_aim_up", "soul_aim_down"))
		_fire_light_bolt(aim.normalized() if aim.length_squared() > 0.0 else Vector2(facing, 0), true)
	elif ENABLE_RANGED_SHOOT and not blob_only_mode and Input.is_action_just_pressed("attack_long") and long_cd_timer <= 0.0:
		_do_long_attack()

	if is_dashing:
		velocity.x = facing * DASH_SPEED * (headwind_scale if facing > 0 else 1.0)
		velocity.y = 0.0
		dash_timer -= delta
		if dash_timer <= 0.0:
			is_dashing = false
			_dash_recovery = 0.10
			velocity.x *= 0.55
	else:
		# Gravity
		if is_on_floor():
			coyote_timer = 0.12
			_first_jump_origin_y = INF
			air_jumps_left = 0 if blob_only_mode else 1
			can_air_dash = not blob_only_mode
		else:
			coyote_timer -= delta
			velocity.y = minf(MAX_FALL_SPEED, velocity.y + GRAVITY * delta)

		# Horizontal movement (briefly yield to knockback for crisp hit feel)
		if knockback_timer <= 0.0:
			if _cave_recovery_distance > 0.0 and is_on_floor():
				velocity.x = _cave_recovery_speed(input_dir, delta)
			elif input_dir != 0.0:
				var movement_speed := CAVE_CRAWL_SPEED if blob_only_mode else SPEED
				if input_dir > 0:
					movement_speed *= headwind_scale
				velocity.x = move_toward(velocity.x, input_dir * movement_speed, ACCEL * delta)
			else:
				velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)

		# Jump & Double Jump
		if not blob_only_mode and jump_buffer_timer > 0.0:
			if coyote_timer > 0.0:
				velocity.y = JUMP_VELOCITY
				_first_jump_origin_y = global_position.y
				coyote_timer = 0.0
				jump_buffer_timer = 0.0
				visuals.scale = Vector2(0.78, 1.28)
				SoundFX.play_jump()
				VFXUtil.spawn_burst(get_parent(), global_position + Vector2(0, 10), Color(1.0, 0.9, 0.5), 7, 65.0)
			elif air_jumps_left > 0:
				velocity.y = _double_jump_velocity(delta)
				_first_jump_origin_y = INF
				air_jumps_left -= 1
				jump_buffer_timer = 0.0
				visuals.scale = Vector2(0.75, 1.32)
				SoundFX.play_double_jump()
				VFXUtil.spawn_burst(get_parent(), global_position + Vector2(0, 8), Color(1.0, 0.95, 0.75), 12, 95.0)

	var starting_x := global_position.x
	var recovering_on_floor := _cave_recovery_distance > 0.0 and is_on_floor()
	move_and_slide()
	if recovering_on_floor and is_on_floor() and input_dir != 0.0:
		var distance := maxf(0.0, (global_position.x - starting_x) * signf(input_dir))
		_cave_recovery_distance = maxf(0.0, _cave_recovery_distance - distance)
		if _cave_recovery_distance == 0.0:
			_set_cave_compression(0.0)
	_update_visuals(delta)


# Use the same discrete gravity steps as the physics loop to match the held-jump peak.
func _jump_rise(speed: float, delta: float) -> float:
	var step := GRAVITY * delta
	var ticks := ceilf(speed / step)
	return delta * ticks * (speed - step * (ticks - 1.0) * 0.5)


func _double_jump_velocity(delta: float) -> float:
	if not is_finite(_first_jump_origin_y) or velocity.y >= 0.0:
		return AIR_JUMP_VELOCITY
	var target_rise := _jump_rise(-JUMP_VELOCITY, delta) + _jump_rise(-AIR_JUMP_VELOCITY, delta)
	var remaining := target_rise - (_first_jump_origin_y - global_position.y)
	var step := GRAVITY * delta
	var ticks := maxf(1.0, ceilf((sqrt(1.0 + 8.0 * maxf(0.0, remaining) / (step * delta)) - 1.0) * 0.5))
	return minf(AIR_JUMP_VELOCITY, -(remaining / (ticks * delta) + step * (ticks - 1.0) * 0.5))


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
	if knockback_timer > 0.0:
		knockback_timer -= delta
	if _sword_swing_timer > 0.0:
		_sword_swing_timer -= delta
	if _beam_anim_timer > 0.0:
		_beam_anim_timer -= delta


func _update_camera_shake(delta: float) -> void:
	if _shake_amount > 0.0:
		camera.offset = cinematic_camera_offset + Vector2(randf_range(-_shake_amount, _shake_amount), randf_range(-_shake_amount, _shake_amount))
		_shake_amount = move_toward(_shake_amount, 0.0, 22.0 * delta)
	else:
		camera.offset = cinematic_camera_offset


func _update_visuals(delta: float) -> void:
	_dash_recovery = maxf(0.0, _dash_recovery - delta)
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

	var winter_active := GameState.has_winter_form and not blob_only_mode
	point_light.texture_scale = 1.65 if blob_only_mode else (1.15 if winter_active else 1.45)
	point_light.energy = (1.55 if blob_only_mode else (0.75 if winter_active else 1.25)) + sin(_pulse_t * 4.0) * 0.08
	if _glow_halo:
		_glow_halo.visible = not blob_only_mode
		var hs := (_base_sprite_scale / 1.75) * (0.78 if winter_active else 0.95) * (1.0 + sin(_pulse_t * 3.8) * 0.05)
		_glow_halo.scale = Vector2(hs, hs)
		_glow_halo.position = Vector2(0.0, _base_sprite_y)
		_glow_halo.modulate.a = (0.26 if winter_active else 0.52) + sin(_pulse_t * 4.5) * 0.06
	visuals.modulate.a = 0.45 if not is_dashing and invuln_timer > 0.0 and int(_pulse_t * 24.0) % 2 == 0 else 1.0

	if _sword_sprite:
		var show_sword := (not blob_only_mode) and (not sword_locked) and GameState.has_light_sword and (_sword_swing_timer > 0.0)
		_sword_sprite.visible = show_sword
		if show_sword:
			var u := 1.0 - clampf(_sword_swing_timer / 0.18, 0.0, 1.0)
			var swing_ease := 1.0 - pow(1.0 - u, 2.5)
			# Full 180-degree sweep (-90 deg to +90 deg) pivoting from the hilt
			var a_start := -PI * 0.5 * float(_sword_swing_dir)
			var a_end := PI * 0.5 * float(_sword_swing_dir)
			var ang := lerpf(a_start, a_end, swing_ease) * float(facing)
			_sword_sprite.flip_h = facing < 0
			_sword_sprite.offset = Vector2(facing * 6.0, -6.0)
			_sword_sprite.rotation = ang + (facing * 0.785)
			_sword_sprite.position = Vector2(facing * 4.0, _base_sprite_y)
			_sword_sprite.scale = Vector2(2.25, 2.25)
			_sword_sprite.modulate.a = 1.0 if u < 0.72 else lerpf(1.0, 0.0, (u - 0.72) / 0.28)


func _add_evolution_anims(sf: SpriteFrames, prefix: String, idle_tex: Texture2D, move1_tex: Texture2D, move2_tex: Texture2D, jump_tex: Texture2D) -> void:
	sf.add_animation(prefix + "idle")
	sf.set_animation_speed(prefix + "idle", 1.0)
	sf.set_animation_loop(prefix + "idle", false)
	sf.add_frame(prefix + "idle", idle_tex)

	sf.add_animation(prefix + "move")
	sf.set_animation_speed(prefix + "move", 10.0)
	sf.set_animation_loop(prefix + "move", true)
	sf.add_frame(prefix + "move", move1_tex)
	sf.add_frame(prefix + "move", move2_tex)

	sf.add_animation(prefix + "jump")
	sf.set_animation_speed(prefix + "jump", 8.0)
	sf.set_animation_loop(prefix + "jump", true)
	sf.add_frame(prefix + "jump", jump_tex)

	sf.add_animation(prefix + "dash")
	sf.set_animation_speed(prefix + "dash", 12.0)
	sf.set_animation_loop(prefix + "dash", true)
	sf.add_frame(prefix + "dash", TEX_WINTER_DASH)

	sf.add_animation(prefix + "beam")
	sf.set_animation_speed(prefix + "beam", 16.0)
	sf.set_animation_loop(prefix + "beam", false)
	for b_tex: Texture2D in [TEX_BEAM_0, TEX_BEAM_1, TEX_BEAM_2, TEX_BEAM_3, TEX_BEAM_4]:
		sf.add_frame(prefix + "beam", b_tex)


func _on_evolution_changed(_evo: int) -> void:
	if get_parent():
		VFXUtil.spawn_burst(get_parent(), global_position + Vector2(0, _base_sprite_y), Color(1.0, 0.94, 0.52), 24, 140.0)
	_update_visuals(0.016)


func _update_standard_sprite(delta: float) -> void:
	anim_sprite.visible = true
	anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	anim_sprite.flip_h = facing < 0
	var flash := clampf((dash_timer - (DASH_DURATION - 0.05)) / 0.05, 0.0, 1.0) if is_dashing else 0.0
	anim_sprite.self_modulate = Color(1.0 + flash * 0.7, 1.0 + flash * 0.45, 1.0)
	var winter := GameState.has_winter_form
	var prefix := ""
	if winter:
		match GameState.player_evolution:
			GameState.PlayerEvolution.WINGED_HALO: prefix = "winged_halo_"
			GameState.PlayerEvolution.HALO: prefix = "halo_"
			_: prefix = "winter_"
	var target_scale := _base_sprite_scale * (0.65 if winter else 1.0)
	var angelic_hover := (-2.5 + sin(_pulse_t * 3.4) * 2.5) if (winter and GameState.player_evolution == GameState.PlayerEvolution.WINGED_HALO) else 0.0
	var sprite_y := _base_sprite_y - (2.5 if winter else 0.0) + angelic_hover
	anim_sprite.offset = Vector2(facing * 4.0, 0.0) if (winter and _beam_anim_timer > 0.0) else Vector2.ZERO
	if winter and _beam_anim_timer > 0.0:
		var beam_anim := prefix + "beam"
		if anim_sprite.animation != beam_anim:
			anim_sprite.play(beam_anim)
		anim_sprite.rotation = 0.0
		anim_sprite.position = Vector2(0.0, roundf(sprite_y))
		anim_sprite.scale = Vector2(target_scale, target_scale)
	elif is_dashing:
		var dash_anim := (prefix + "dash") if winter else "dash"
		if anim_sprite.animation != dash_anim:
			anim_sprite.play(dash_anim)
		anim_sprite.rotation = 0.0
		anim_sprite.position = Vector2(0.0, sprite_y)
		anim_sprite.scale = Vector2(1.38, 0.76) * target_scale
	elif winter and not is_on_floor():
		var jump_anim := prefix + "jump"
		if anim_sprite.animation != jump_anim:
			anim_sprite.play(jump_anim)
		anim_sprite.rotation = 0.0
		anim_sprite.position = Vector2(0.0, roundf(sprite_y))
		if not _cutscene_locked:
			anim_sprite.scale = Vector2(target_scale, target_scale)
	elif _cutscene_locked or absf(velocity.x) > 15.0 or not is_on_floor():
		var move_anim := (prefix + "move") if winter else "move"
		if anim_sprite.animation != move_anim:
			anim_sprite.play(move_anim)
		anim_sprite.rotation = 0.0 if winter else lerpf(anim_sprite.rotation, facing * 0.16, 16.0 * delta)
		var bob := (sin(_pulse_t * 16.0) * 1.5 if is_on_floor() else 0.0)
		anim_sprite.position.y = roundf(sprite_y + bob) if winter else (sprite_y + bob)
		if not _cutscene_locked:
			anim_sprite.scale = Vector2(target_scale, target_scale)
	else:
		var idle_anim := (prefix + "idle") if winter else "idle"
		if anim_sprite.animation != idle_anim:
			anim_sprite.play(idle_anim)
		anim_sprite.rotation = 0.0 if winter else lerpf(anim_sprite.rotation, 0.0, 16.0 * delta)
		anim_sprite.position = Vector2(0.0, roundf(sprite_y) if winter else sprite_y)
		anim_sprite.scale = Vector2(target_scale, target_scale)

	if _dash_recovery > 0.0:
		var compression := sin(PI * _dash_recovery / 0.10)
		anim_sprite.scale *= Vector2(1.0 - compression * 0.22, 1.0 + compression * 0.14)
	_update_dash_trail()


func _update_dash_trail() -> void:
	if not is_instance_valid(_dash_streak):
		return
	var opacity := 1.0 if is_dashing else _dash_recovery / 0.10
	_dash_streak.visible = opacity > 0.0
	_dash_streak.modulate.a = opacity
	if not _dash_streak.visible:
		return
	var front := to_local(anim_sprite.global_position)
	var distance := clampf(global_position.x - _dash_start_position.x, -42.0, 42.0)
	var tail := front - Vector2(distance, 0.0)
	for streak in [_dash_streak, _dash_streak_core]:
		var radius := 5.0 if streak == _dash_streak else 2.0
		streak.polygon = PackedVector2Array([tail, front + Vector2(0, -radius), front + Vector2(0, radius)])

	var elapsed := DASH_DURATION - dash_timer
	if is_dashing and _dash_ghosts_emitted < 4 and elapsed >= _dash_ghosts_emitted * DASH_DURATION / 4.0:
		var ghost := Sprite2D.new()
		ghost.texture = anim_sprite.sprite_frames.get_frame_texture(anim_sprite.animation, anim_sprite.frame)
		ghost.flip_h = anim_sprite.flip_h
		ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ghost.top_level = true
		ghost.z_index = anim_sprite.z_index - 1
		ghost.modulate = Color(1.0, 0.69, 0.22, 0.5 - 0.06 * _dash_ghosts_emitted)
		add_child(ghost)
		ghost.global_transform = anim_sprite.global_transform
		var fade := ghost.create_tween()
		fade.tween_property(ghost, "modulate:a", 0.0, 0.16)
		fade.tween_callback(ghost.queue_free)
		_dash_ghosts_emitted += 1


func _start_dash(input_dir: float) -> void:
	if input_dir != 0.0:
		facing = 1 if input_dir > 0.0 else -1
	if not is_on_floor():
		can_air_dash = false
	_first_jump_origin_y = INF
	_dash_ghosts_emitted = 0
	_dash_recovery = 0.0
	_dash_start_position = global_position
	if not is_instance_valid(_dash_streak):
		_dash_streak = Polygon2D.new()
		_dash_streak.color = Color(1.0, 0.58, 0.12, 0.65)
		_dash_streak.z_index = anim_sprite.z_index - 1
		var streak_material := CanvasItemMaterial.new()
		streak_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_dash_streak.material = streak_material
		add_child(_dash_streak)
		_dash_streak_core = Polygon2D.new()
		_dash_streak_core.color = Color(1.0, 0.93, 0.55, 0.9)
		_dash_streak_core.use_parent_material = true
		_dash_streak.add_child(_dash_streak_core)
	is_dashing = true
	dash_timer = DASH_DURATION
	dash_cd_timer = DASH_COOLDOWN
	invuln_timer = maxf(invuln_timer, DASH_DURATION + 0.04)
	SoundFX.play_dash()
	var sparks := VFXUtil.spawn_burst(get_parent(), global_position - Vector2(facing * 8, 0), Color(1.0, 0.74, 0.24), 12, 130.0)
	sparks.direction = Vector2(-facing, 0)
	sparks.spread = 24.0
	sparks.lifetime = 0.25
	sparks.scale_amount_max = 2.4


func set_pull_locked(locked: bool) -> void:
	_pull_locked = locked


func set_cutscene_locked(locked: bool) -> void:
	_cutscene_locked = locked
	if locked:
		velocity = Vector2.ZERO


func pulse_pull_tug(strength: float = 1.0) -> void:
	visuals.scale = Vector2(1.0 + 0.22 * strength, 1.0 - 0.18 * strength)


func transform_from_blob() -> void:
	unlock_sword()
	VFXUtil.spawn_burst(get_parent(), global_position + Vector2(0, _base_sprite_y), Color(1.0, 0.94, 0.45), 26, 155.0)


func activate_winter_form() -> void:
	GameState.has_winter_form = true
	VFXUtil.spawn_burst(get_parent(), global_position + Vector2(0, _base_sprite_y), Color(1.0, 0.72, 0.25), 22, 135.0)


func unlock_sword() -> void:
	sword_locked = false
	GameState.has_light_sword = true
	GameState.has_light_strike = true
	if _sword_sprite:
		_sword_sprite.scale = Vector2(1.9, 1.9)


func _do_short_attack() -> void:
	short_cd_timer = SHORT_ATTACK_CD
	_sword_swing_dir = _slash_flip
	_sword_swing_timer = 0.18
	var slash := LightSlashScene.instantiate()
	slash.direction = facing
	slash.swing_flip = _slash_flip
	_slash_flip *= -1
	slash.slash_scale = minf(1.35, _base_sprite_scale / 1.75)
	slash.global_position = global_position + Vector2(facing * 6.0 * slash.slash_scale, _base_sprite_y * 0.45)
	get_parent().add_child(slash)
	visuals.scale = Vector2(1.18, 0.88)
	SoundFX.play_slash()


func on_attack_hit(hit_dir: int, strength: float = 1.0) -> void:
	shake_camera(4.2 * strength)
	if not is_dashing:
		velocity.x = -hit_dir * 135.0 * strength
		knockback_timer = maxf(knockback_timer, 0.09)


func _do_long_attack() -> void:
	var dir := Vector2(facing, 0)
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var mouse_dir := (get_global_mouse_position() - global_position).normalized()
		if mouse_dir.length() > 0.1:
			dir = mouse_dir
			facing = 1 if dir.x >= 0.0 else -1
	_fire_light_bolt(dir)


func _update_magic_recharge(delta: float) -> void:
	if current_charges >= max_charges:
		if _magic_recharge_timer != 0.0:
			_magic_recharge_timer = 0.0
			GameState.update_magic_state(current_charges, max_charges, 0.0)
		return
	_magic_recharge_timer += delta
	while _magic_recharge_timer >= recharge_time and current_charges < max_charges:
		_magic_recharge_timer -= recharge_time
		current_charges += 1
	if current_charges >= max_charges:
		_magic_recharge_timer = 0.0
	GameState.update_magic_state(current_charges, max_charges, _magic_recharge_timer / recharge_time)


func _fire_light_bolt(direction: Vector2, soul_beam := false) -> void:
	if soul_beam:
		if current_charges < 1:
			return
		current_charges -= 1
		GameState.update_magic_state(current_charges, max_charges, _magic_recharge_timer / recharge_time)
	elif not GameState.use_energy(LONG_ATTACK_COST):
		return
	long_cd_timer = LONG_ATTACK_CD
	if soul_beam:
		_beam_anim_timer = 0.31
		if direction.x != 0.0:
			facing = 1 if direction.x > 0.0 else -1
		shake_camera(3.6)
		if not buried_movement:
			velocity.x -= direction.x * 95.0
	var bolt := LightBoltScene.instantiate()
	bolt.velocity_dir = direction
	bolt.is_soul_beam = soul_beam
	var vertical_lift := Vector2(0.0, -9.0) if direction.y <= 0.25 else Vector2.ZERO
	bolt.global_position = global_position + vertical_lift + direction * 18.0
	get_parent().add_child(bolt)
	SoundFX.play_bolt()


func take_damage(amount: int, knockback: Vector2 = Vector2.ZERO) -> void:
	if dead or invuln_timer > 0.0 or is_dashing:
		return
	if amount <= 0:
		return
	var damage := 0.5
	_first_jump_origin_y = INF
	if last_stand:
		damage = minf(damage, GameState.hp - 1.0)
		if damage <= 0:
			return
	GameState.damage_player(damage)
	SoundFX.play_player_hurt()
	shake_camera(8.5)
	visuals.scale = Vector2(1.3, 0.72)
	VFXUtil.spawn_burst(get_parent(), global_position, Color(1.0, 0.35, 0.25), 16, 130.0)
	if GameState.hp <= 0:
		_die()
		return
	invuln_timer = 0.95
	knockback_timer = 0.18
	if knockback != Vector2.ZERO:
		velocity = knockback
	else:
		velocity = Vector2(-facing * 200.0, -150.0)


func _die() -> void:
	if dead:
		return
	dead = true
	visible = false
	VFXUtil.spawn_burst(get_parent(), global_position, Color(1.0, 0.85, 0.3), 26, 160.0)
	await get_tree().create_timer(0.85).timeout
	GameState.restart_current_level()
