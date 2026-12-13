extends CharacterBody2D

signal entrance_finished
signal entrance_revealed
signal entrance_footstep(foot: Vector2, strength: float)
signal awakening_started(center: Vector2)
signal phase2_triggered(transform_pos: Vector2)

const Pillar := preload("res://scripts/entities/AbyssalPillar.gd")
const Orb := preload("res://scenes/entities/ShadowOrb.tscn")
const Sound := preload("res://scripts/levels/MountainSound.gd")
const Eclipse := preload("res://scripts/entities/EclipseSprite.gd")
const HORNED_POSES := preload("res://assets/sprites/enemies/eclipse/horned_poses.tres")
const DASH_SHEET := preload("res://assets/sprites/enemies/eclipse/eclipse_dash.png")

const STUN_TIME := 2.4
const WALK_START := -136.0
const STRIDE_COUNT := 2
const STEP_TIMES := [0.21, 0.23, 0.23, 0.22, 0.23, 0.24]
const STEP_PROGRESS := [0.0, 0.15, 0.33, 0.50, 0.65, 0.82, 1.0]
const STEP_FEET := [45.0, 28.0, 22.0, -50.0, 39.0, 34.0]
const SIZE_MULTIPLIER := 0.5
const POSE_SCALE := 1.04 * SIZE_MULTIPLIER
const ENTRANCE_TINT := Color(0.82, 0.82, 0.87)
const CAST_RECOVERY := 0.30
const CAST_RELEASE_POSE := 3
const MAX_HP := 100
const PHASE2_HP_THRESHOLD := 0
const FLOOR_Y := 308.0

enum Phase { WAITING, ENTRY, CLOAK, REVEAL }
enum Move { STALK, CHARGE, RUSH, CAST, PILLAR, FALL, STUN, GET_UP }

var player: CharacterBody2D
var left: float = 940.0
var entrance_stop_x: float = 1100.0
var hp: int = MAX_HP
var phase: Phase = Phase.WAITING
var sprite := Eclipse.new()
var _move: Move = Move.STALK
var _timer: float = 0.0
var _elapsed: float = 0.0
var _cast_windup: float = 0.0
var _cast_released: bool = false
var _hit_cooldown: float = 0.0
var _entrance_flare: float = 0.0
var _opening_grace := 0.0
var _attack: int = 0
var _target_x: float = 0.0
var _pillar: Node2D
var _flash: float = 0.0
var _halo := VFXUtil.make_radial_texture(128)
var _shape := RectangleShape2D.new()


func _ready() -> void:
	add_to_group("enemies")
	$CollisionShape2D.shape = _shape
	_shape.size = Vector2(128, 237) * SIZE_MULTIPLIER
	$CollisionShape2D.position.y = -_shape.size.y * 0.5
	$CollisionShape2D.disabled = true
	add_child(sprite)

	var unlit := CanvasItemMaterial.new()
	unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unlit

	position = Vector2(left + WALK_START, FLOOR_Y)
	sprite.flip_h = false
	_use_form(HORNED_POSES)
	sprite.animation = &"walk"
	sprite.material.set_shader_parameter("trim_sheet_mark", false)
	sprite.pause()
	sprite.offset.y = -142.0
	sprite.scale = Vector2.ONE * POSE_SCALE
	sprite.modulate = ENTRANCE_TINT
	visible = false


func begin_entrance() -> void:
	if phase != Phase.WAITING:
		return
	phase = Phase.ENTRY
	visible = true
	sprite.modulate = Color(0.14, 0.10, 0.22)
	var reveal := create_tween()
	reveal.tween_property(sprite, "modulate", ENTRANCE_TINT, 3.55).set_trans(Tween.TRANS_SINE)
	await _walk_into_clearing()

	var standoff := create_tween()
	standoff.tween_method(_settle_stance, 0.0, 1.0, 0.46)
	standoff.tween_interval(0.38)
	await standoff.finished

	Sound.play(get_parent(), Sound.ALIEN_ROAR, -9, position.x, 0.76)
	player.shake_camera(4.5)
	GameState.boss_active = true
	GameState.boss_started.emit("KIRMADA", MAX_HP)
	entrance_revealed.emit()
	var flare := create_tween()
	flare.tween_property(self, "_entrance_flare", 1.5, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flare.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.48)
	flare.tween_property(self, "_entrance_flare", 0.58, 0.84)
	await flare.finished

	$CollisionShape2D.set_deferred("disabled", false)
	phase = Phase.CLOAK
	_opening_grace = 1.0
	entrance_finished.emit()


func _walk_into_clearing() -> void:
	var walk := create_tween()
	var walk_start_x := left + WALK_START
	var stride_length := (entrance_stop_x - walk_start_x) / STRIDE_COUNT
	for stride in STRIDE_COUNT:
		var stride_start := walk_start_x + stride * stride_length
		for pose in STEP_TIMES.size():
			var start := stride_start + float(STEP_PROGRESS[pose]) * stride_length
			var end := stride_start + float(STEP_PROGRESS[pose + 1]) * stride_length
			var duration := float(STEP_TIMES[pose]) * 1.15
			if stride == STRIDE_COUNT - 1:
				duration *= lerpf(1.12, 1.58, float(pose) / float(STEP_TIMES.size() - 1))

			walk.tween_callback(_start_stride_pose.bind(pose, start, end))
			walk.tween_method(_advance_stride.bind(start, end), 0.0, 1.0, duration)
	await walk.finished
	if not is_instance_valid(self):
		return

	position.x = entrance_stop_x
	sprite.play(&"idle")
	sprite.position.x = 0.0
	sprite.skew = 0.0
	_entrance_step(48.0 * POSE_SCALE, true, true)


func _start_stride_pose(pose: int, start: float, end: float) -> void:
	sprite.frame = pose
	_advance_stride(0.0, start, end)
	if pose == 0 or pose == 3:
		_entrance_step(float(STEP_FEET[pose]) * POSE_SCALE, pose == 0)


func _advance_stride(progress: float, start: float, end: float) -> void:
	position = Vector2(lerpf(start, end, progress), FLOOR_Y)
	var travel := position.x - start
	sprite.position.x = -travel
	sprite.skew = minf(travel * 0.003, 0.12)


func _settle_stance(progress: float) -> void:
	var compression := sin(PI * pow(progress, 0.65)) * 0.022
	sprite.scale.y = POSE_SCALE * (1.0 - compression)


func _entrance_step(contact_x: float, heavy: bool, final := false) -> void:
	var foot := position + Vector2(contact_x, -2.0)
	if foot.x < left - 16.0:
		return
	var strength := 1.6 if final else (1.0 if heavy else 0.8)
	Sound.play(get_parent(), Sound.STONE, -7 if final else -13, foot.x, 0.68 if final else (0.79 if heavy else 0.91))
	entrance_footstep.emit(foot, strength)
	if player:
		player.shake_camera(4.0 * strength)
	var dust := VFXUtil.spawn_burst(get_parent(), foot, Color(0.48, 0.39, 0.56, 0.68), roundi(14 * strength), 54.0 * strength)
	dust.direction = Vector2.UP
	dust.spread = 76.0
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 2.4


func _use_form(frames: SpriteFrames) -> void:
	sprite.sprite_frames = frames.duplicate()
	if sprite.sprite_frames.has_animation(&"dash"):
		return
	sprite.sprite_frames.add_animation(&"dash")
	for index in 6:
		var pose := AtlasTexture.new()
		pose.atlas = DASH_SHEET
		pose.region = Rect2(index * 416, 0, 416, 304)
		pose.filter_clip = true
		sprite.sprite_frames.add_frame(&"dash", pose)


func _dash_active() -> bool:
	return _move in [Move.CHARGE, Move.RUSH, Move.FALL, Move.STUN, Move.GET_UP]


func _begin(move: Move, duration: float) -> void:
	_move = move
	_timer = duration
	match move:
		Move.CAST:
			_cast_windup = duration
			_cast_released = false
			_set_manual_pose(&"attack", 0)
		Move.CHARGE:
			sprite.flip_h = _target_x < position.x
			_set_manual_pose(&"dash", 0)
		Move.RUSH:
			_set_manual_pose(&"dash", 1)
		Move.FALL:
			_set_manual_pose(&"dash", 2)
		Move.STUN:
			_set_manual_pose(&"dash", 5)
			if player:
				player.shake_camera(4.5)
			Sound.play(get_parent(), Sound.STONE, -10, position.x, 0.85)
			var dust := VFXUtil.spawn_burst(get_parent(), position, Color("b79986"), 14, 64.0)
			dust.direction = Vector2.UP
			dust.spread = 80.0
		Move.GET_UP:
			_set_manual_pose(&"dash", 4)
		Move.STALK:
			sprite.play(&"idle")


func _set_manual_pose(animation: StringName, frame_index: int) -> void:
	sprite.animation = animation
	sprite.pause()
	sprite.frame = frame_index


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_flash = maxf(0.0, _flash - delta * 7.0)
	sprite.material.set_shader_parameter("flash", _flash)
	_hit_cooldown = maxf(0.0, _hit_cooldown - delta)
	queue_redraw()
	if phase != Phase.CLOAK or player == null or player.dead:
		return

	if _opening_grace > 0.0:
		_opening_grace -= delta
		if _opening_grace <= 0.0:
			_begin(Move.CAST, 0.8)
		return

	_timer -= delta
	var dx := player.position.x - position.x
	if not _dash_active():
		sprite.flip_h = dx < 0.0

	match _move:
		Move.STALK:
			position.y = move_toward(position.y, FLOOR_Y, 310.0 * delta)
			if absf(dx) > 84.0:
				position.x += signf(dx) * 68.0 * delta
			if sprite.animation != &"hit" or not sprite.is_playing():
				sprite.play(&"walk" if absf(dx) > 84.0 else &"idle", 0.72 if absf(dx) > 84.0 else 1.0)
			if _timer <= 0.0:
				_attack += 1
				match _attack % 3:
					1:
						_start_pillar()
					2:
						var direction := -1.0 if dx < 0.0 else 1.0
						_target_x = clampf(player.position.x + direction * 64.0, left + 60.0, left + 560.0)
						_begin(Move.CHARGE, 0.65)
					0:
						_begin(Move.CAST, 0.78)
		Move.PILLAR:
			if _timer <= 0.0:
				_begin(Move.STALK, 1.25)
			elif is_instance_valid(_pillar) and _timer > Pillar.ERUPTION_TIME + Pillar.FADE_TIME:
				if _timer < _pillar.warning_time * 0.4 + Pillar.ERUPTION_TIME + Pillar.FADE_TIME:
					_set_manual_pose(&"attack", 2)
			elif _timer < Pillar.FADE_TIME:
				_set_manual_pose(&"attack", 5)
		Move.CAST:
			if _cast_released:
				if _timer <= 0.0:
					_begin(Move.STALK, 1.25)
				elif _timer < 0.12:
					_set_manual_pose(&"attack", 5)
				elif _timer < 0.23:
					_set_manual_pose(&"attack", 4)
			elif _timer <= 0.0:
				_set_manual_pose(&"attack", CAST_RELEASE_POSE)
				_cast_released = true
				_timer = CAST_RECOVERY
				_fire()
			elif _timer <= _cast_windup * 0.34:
				_set_manual_pose(&"attack", 2)
			elif _timer <= _cast_windup * 0.68:
				_set_manual_pose(&"attack", 1)
		Move.CHARGE:
			if _timer <= 0.0:
				_begin(Move.RUSH, absf(_target_x - position.x) / 460.0)
				Sound.play(get_parent(), Sound.RUSH, -10, position.x)
		Move.RUSH:
			position.x = move_toward(position.x, _target_x, 460.0 * delta)
			var rush_height := 94.0 * SIZE_MULTIPLIER
			_damage_on_contact(rush_height, 1, true)
			if _timer <= 0.0 or position.x == _target_x:
				_begin(Move.FALL, 0.32)
		Move.FALL:
			if _timer <= 0.0:
				_begin(Move.STUN, STUN_TIME)
			elif _timer < 0.12:
				sprite.frame = 4
			elif _timer < 0.23:
				sprite.frame = 3
		Move.STUN:
			if _timer <= 0.0:
				_begin(Move.GET_UP, 0.36)
		Move.GET_UP:
			if _timer <= 0.0:
				_begin(Move.STALK, 0.48)
			elif _timer < 0.16:
				sprite.frame = 0
			elif _timer < 0.26:
				sprite.frame = 3

	if _move != Move.RUSH:
		var contact_height := _shape.size.y
		if _move in [Move.FALL, Move.STUN, Move.GET_UP]:
			contact_height *= 0.55
		_damage_on_contact(contact_height, 1)


func _damage_on_contact(height: float, damage: int, rushing := false) -> void:
	if player.is_dashing or player.invuln_timer > 0.0:
		return
	var player_shape := player.get_node("CollisionShape2D") as CollisionShape2D
	var radius := (player_shape.shape as CircleShape2D).radius
	var offset := to_local(player_shape.global_position)
	var half_width := _shape.size.x * 0.5
	var nearest := Vector2(clampf(offset.x, -half_width, half_width), clampf(offset.y, -height, 0.0))
	if offset.distance_squared_to(nearest) > radius * radius:
		return
	var direction := -1 if offset.x < 0.0 else 1
	if rushing:
		direction = -1 if sprite.flip_h else 1
	player.take_damage(damage, Vector2(direction * 225.0, -150.0))


func _hand() -> Vector2:
	var facing := -1.0 if sprite.flip_h else 1.0
	var grip := Vector2(84, -143)
	if sprite.animation == &"attack":
		match sprite.frame:
			1, 2: grip = Vector2(-52, -165)
			3, 4: grip = Vector2(92, -175)
	return sprite.position + Vector2(grip.x * facing, grip.y) * sprite.scale


func _fire() -> void:
	var source := position + _hand()
	var aim := source.direction_to(player.position)
	if aim == Vector2.ZERO:
		aim = Vector2.LEFT if sprite.flip_h else Vector2.RIGHT
	var orb := Orb.instantiate()
	orb.position = source
	orb.velocity_dir = aim
	orb.is_fireball = true
	orb.speed = 340.0
	orb.damage = 1
	orb.material = material
	get_parent().add_child(orb)
	Sound.play(get_parent(), Sound.STRIKE, -12, position.x, 1.32)


func take_damage(amount: int, _knockback := Vector2.ZERO) -> void:
	if phase != Phase.CLOAK:
		return
	hp = maxi(PHASE2_HP_THRESHOLD, hp - amount)
	_flash = 0.78
	if _move == Move.STALK and _hit_cooldown <= 0.0:
		sprite.play(&"hit")
		_hit_cooldown = 0.42
	GameState.boss_hp_changed.emit(hp, MAX_HP)
	if hp <= PHASE2_HP_THRESHOLD:
		phase = Phase.REVEAL
		_trigger_phase2.call_deferred()


func receive_soul_beam() -> void:
	take_damage(3)


func _start_pillar() -> void:
	_clear_pillar()
	_pillar = Pillar.new()
	_pillar.player = player
	_pillar.warning_time = 0.65
	_pillar.damage = 1
	_pillar.position = Vector2(clampf(player.position.x, left + 24.0, left + 590.0), FLOOR_Y)
	_pillar.erupted.connect(_on_pillar_erupted)
	get_parent().add_child(_pillar)
	_begin(Move.PILLAR, _pillar.warning_time + Pillar.ERUPTION_TIME + Pillar.FADE_TIME)
	_set_manual_pose(&"attack", 0)


func _on_pillar_erupted() -> void:
	if _move == Move.PILLAR and phase == Phase.CLOAK:
		_set_manual_pose(&"attack", CAST_RELEASE_POSE)


func _clear_pillar() -> void:
	if is_instance_valid(_pillar):
		_pillar.set_physics_process(false)
		_pillar.queue_free()
	_pillar = null


func _clear_orbs() -> void:
	for orb in get_tree().get_nodes_in_group("enemy_projectile"):
		orb.queue_free()


func _trigger_phase2() -> void:
	_clear_pillar()
	_clear_orbs()
	$CollisionShape2D.set_deferred("disabled", true)
	player.set_cutscene_locked(true)
	sprite.pause()
	awakening_started.emit(position + Vector2.UP * 78)
	await get_tree().create_timer(0.15, false).timeout
	Sound.play(get_parent(), Sound.INHALE, -11, position.x, 1.38)
	GameState.show_message("Darkness awakens within Kirmada!")
	var tear := create_tween().set_parallel()
	tear.tween_method(_tremble, 0.0, 1.0, 1.12)
	tear.tween_property(sprite.material, "shader_parameter/dissolve", 1.0, 0.44).set_delay(0.68)
	tear.tween_property(self, "position:y", FLOOR_Y - 24.0, 1.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tear.finished
	Sound.play(get_parent(), Sound.STRIKE, -7, position.x, 0.78)
	var scraps := VFXUtil.spawn_burst(get_parent(), position + Vector2.UP * 74.0 * SIZE_MULTIPLIER, Color("502361"), 40, 180.0)
	scraps.scale_amount_max = 9.0

	var spawn_at := Vector2(position.x, FLOOR_Y)
	phase2_triggered.emit(spawn_at)
	queue_free()


func _tremble(progress: float) -> void:
	sprite.position.x = 5.0 * progress * sin(progress * 86.0)
	player.shake_camera(progress * 2.6)


func _draw() -> void:
	if phase == Phase.WAITING or phase == Phase.REVEAL:
		return
	if phase == Phase.ENTRY:
		if position.x < left - 120.0:
			return
		var pulse := sin(_elapsed * 9.0)
		_draw_entry_glow(_hand(), (54.0 + pulse * 5.0 + _entrance_flare * 25.0) * SIZE_MULTIPLIER, 0.28 + _entrance_flare * 0.35)
		_draw_entry_glow(sprite.position + Vector2(24, -223) * SIZE_MULTIPLIER, (19.0 + pulse * 1.5) * SIZE_MULTIPLIER, 0.20 + pulse * 0.06)
		return
	if _dash_active() and _move != Move.CHARGE:
		if _move == Move.STUN and phase == Phase.CLOAK:
			for i in 3:
				var angle := _elapsed * 5.0 + i * TAU / 3.0
				var center := Vector2(0, -80) + Vector2(cos(angle) * 17.0, sin(angle) * 4.0)
				draw_line(center - Vector2(3, 0), center + Vector2(3, 0), Color("ffcd55"), 1.6)
				draw_line(center - Vector2(0, 4), center + Vector2(0, 4), Color("fff3a3"), 1.6)
		return
	var charge := _move == Move.CHARGE or _move == Move.CAST
	var radius := 36.0 + sin(_elapsed * 6.0) * 3.0
	if charge:
		radius += 44.0 * (1.0 - clampf(_timer, 0.0, 1.0))
	radius *= SIZE_MULTIPLIER
	draw_texture_rect(_halo, Rect2(_hand() - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, Color(0.65, 0.04, 1.0, 0.46))
	if _move == Move.CHARGE:
		draw_line(Vector2(0, -6), Vector2(_target_x - position.x, -6), Color(0.85, 0.2, 1.0, 0.55), 2.0)


func _draw_entry_glow(center: Vector2, radius: float, strength: float) -> void:
	draw_texture_rect(_halo, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, Color(0.65, 0.12, 1.0, strength))
