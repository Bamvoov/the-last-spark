extends CharacterBody2D

signal last_stand
signal entrance_finished

const Pillar := preload("res://scripts/entities/AbyssalPillar.gd")
const Orb := preload("res://scenes/entities/ShadowOrb.tscn")
const Sound := preload("res://scripts/levels/MountainSound.gd")
const Eclipse := preload("res://scripts/entities/EclipseSprite.gd")
const HORNED_POSES := preload("res://assets/sprites/enemies/eclipse/horned_poses.tres")
const DASH_SHEET := preload("res://assets/sprites/enemies/eclipse/eclipse_dash.png")
const STUN_TIME := 2.5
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
const MAX_HP := 60
const FLOOR_Y := 308.0
enum Phase { ENTRY, CLOAK, REVEAL, UNBOUND, EXECUTION }
enum Move { STALK, CHARGE, RUSH, CAST, RISE, SLAM, DOOM, PILLAR, FALL, STUN, GET_UP }

@export var second_form_frames: SpriteFrames

var player: CharacterBody2D
var left: float
var entrance_stop_x: float
var hp := MAX_HP
var phase := Phase.ENTRY
var sprite := Eclipse.new()
var _move := Move.STALK
var _timer := 0.0
var _elapsed := 0.0
var _cast_windup := 0.0
var _cast_released := false
var _hit_cooldown := 0.0
var _entrance_flare := 0.0
var _power_time := 0.0
var _attack := 0
var _target_x := 0.0
var _pillar: Node2D
var _flash := 0.0
var _halo := VFXUtil.make_radial_texture(128)
var _shape := RectangleShape2D.new()


func _ready() -> void:
	add_to_group("enemies")
	$CollisionShape2D.shape = _shape
	_shape.size = Vector2(128, 237) * SIZE_MULTIPLIER
	$CollisionShape2D.position.y = -_shape.size.y * 0.5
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
	await _walk_into_clearing()

	Sound.play(get_parent(), Sound.INHALE, -16, position.x, 1.32)
	var standoff := create_tween()
	standoff.tween_method(_settle_stance, 0.0, 1.0, 0.35)
	standoff.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.6)
	standoff.parallel().tween_property(self, "_entrance_flare", 1.0, 0.6)
	await standoff.finished
	player.shake_camera(3.5)
	GameState.boss_active = true
	GameState.boss_started.emit("KIRMADA", MAX_HP)
	phase = Phase.CLOAK
	_begin(Move.CAST, 0.8)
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
			var duration := float(STEP_TIMES[pose])
			if stride == STRIDE_COUNT - 1:
				duration *= lerpf(1.12, 1.58, float(pose) / float(STEP_TIMES.size() - 1))

			walk.tween_callback(_start_stride_pose.bind(pose, start, end))
			walk.tween_method(_advance_stride.bind(start, end), 0.0, 1.0, duration)
	await walk.finished

	position.x = entrance_stop_x
	sprite.play(&"idle")
	sprite.position.x = 0.0
	sprite.skew = 0.0
	_entrance_step(48.0 * POSE_SCALE, true)


func _start_stride_pose(pose: int, start: float, end: float) -> void:
	sprite.frame = pose
	_advance_stride(0.0, start, end)
	if pose == 0 or pose == 3:
		_entrance_step(float(STEP_FEET[pose]) * POSE_SCALE, pose == 0)


func _advance_stride(progress: float, start: float, end: float) -> void:
	position = Vector2(lerpf(start, end, progress), FLOOR_Y)
	# Keep the sole at its contact point while the upper body leans into the step.
	var travel := position.x - start
	sprite.position.x = -travel
	sprite.skew = minf(travel * 0.003, 0.12)


func _settle_stance(progress: float) -> void:
	var compression := sin(PI * pow(progress, 0.65)) * 0.022
	sprite.scale.y = POSE_SCALE * (1.0 - compression)


func _entrance_step(contact_x: float, heavy: bool) -> void:
	var foot := position + Vector2(contact_x, -2.0)
	if foot.x < left - 16.0:
		return
	Sound.play(get_parent(), Sound.STONE, -15, foot.x, 0.79 if heavy else 0.91)
	player.shake_camera(4.2 if heavy else 3.4)
	var dust := VFXUtil.spawn_burst(get_parent(), foot, Color(0.48, 0.39, 0.56, 0.68), 14, 54.0)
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
	if move == Move.DOOM:
		_clear_pillar()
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
		Move.RISE, Move.DOOM:
			_set_manual_pose(&"attack", 1)
		Move.SLAM:
			_set_manual_pose(&"attack", CAST_RELEASE_POSE)
		Move.RUSH:
			_set_manual_pose(&"dash", 1)
		Move.FALL:
			_set_manual_pose(&"dash", 2)
		Move.STUN:
			_set_manual_pose(&"dash", 5)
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
	if phase == Phase.ENTRY or phase == Phase.REVEAL or phase == Phase.EXECUTION or player.dead:
		return
	var powerful := phase == Phase.UNBOUND
	if powerful:
		_power_time += delta
		if GameState.hp <= 1:
			_finish_duel()
			return
		if not _dash_active() and _move != Move.DOOM and (_power_time >= 15.0 or hp <= 4):
			_begin(Move.DOOM, 1.2)
			Sound.play(get_parent(), Sound.INHALE, -5, position.x)
	_timer -= delta
	var dx := player.position.x - position.x
	if not _dash_active():
		sprite.flip_h = dx < 0.0
	match _move:
		Move.STALK:
			position.y = move_toward(position.y, FLOOR_Y, 310 * delta)
			if absf(dx) > 84:
				position.x += signf(dx) * (134 if powerful else 68) * delta
			if sprite.animation != &"hit" or not sprite.is_playing():
				play_pursuit(absf(dx) > 84.0, 1.10 if powerful else 0.72)
			if _timer <= 0:
				_attack += 1
				match _attack % 3:
					1:
						_start_pillar(powerful)
					2:
						if powerful and _attack % 2 == 1:
							_begin(Move.RISE, 0.54)
						else:
							var direction := -1.0 if dx < 0.0 else 1.0
							_target_x = clampf(player.position.x + direction * 64.0, left + 60, left + 580)
							_begin(Move.CHARGE, 0.32 if powerful else 0.61)
					0:
						_begin(Move.CAST, 0.36 if powerful else 0.74)
		Move.PILLAR:
			if _timer <= 0.0:
				_begin(Move.STALK, 0.58 if powerful else 1.22)
			elif is_instance_valid(_pillar) and _timer > Pillar.ERUPTION_TIME + Pillar.FADE_TIME:
				if _timer < _pillar.warning_time * 0.4 + Pillar.ERUPTION_TIME + Pillar.FADE_TIME:
					_set_manual_pose(&"attack", 2)
			elif _timer < Pillar.FADE_TIME:
				_set_manual_pose(&"attack", 5)
		Move.CAST:
			if _cast_released:
				if _timer <= 0.0:
					_begin(Move.STALK, 0.58 if powerful else 1.22)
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
			if _timer <= 0:
				_begin(Move.RUSH, absf(_target_x - position.x) / (740.0 if powerful else 480.0))
				Sound.play(get_parent(), Sound.RUSH, -10, position.x)
		Move.RUSH:
			position.x = move_toward(position.x, _target_x, (740 if powerful else 480) * delta)
			# The lowered rush can still be cleared with a jump.
			var rush_height := (134.0 if powerful else 94.0) * SIZE_MULTIPLIER
			_damage_on_contact(rush_height, 2 if powerful else 1, true)
			if _timer <= 0 or position.x == _target_x:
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
		Move.RISE:
			position.y = move_toward(position.y, 168, 410 * delta)
			_target_x = clampf(player.position.x, left + 60, left + 580)
			position.x = move_toward(position.x, _target_x, 680 * delta)
			if _timer <= 0:
				_begin(Move.SLAM, 0.25)
		Move.SLAM:
			if _timer <= 0:
				position.y = move_toward(position.y, FLOOR_Y, 890 * delta)
				if position.y == FLOOR_Y:
					if absf(dx) < 78 and player.position.y > 214:
						player.take_damage(3, Vector2(signf(dx) * 207, -228))
					player.shake_camera(8)
					Sound.play(get_parent(), Sound.STONE, -5, position.x)
					for side in [-1, 1]:
						_orb(position + Vector2(0, -11), Vector2(side, 0))
					_begin(Move.STALK, 0.7)
		Move.DOOM:
			if _timer <= 0:
				# The last attack engulfs the clearing, even if the player dodged every volley.
				GameState.damage_player(GameState.hp - 1)
				_finish_duel()

	if phase in [Phase.CLOAK, Phase.UNBOUND] and _move != Move.RUSH:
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


func play_pursuit(moving: bool, speed_scale := 0.65) -> void:
	sprite.play(&"walk" if moving else &"idle", speed_scale if moving else 1.0)


func play_collapse() -> void:
	sprite.play(&"death")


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
	_orb(source, aim, true)
	Sound.play(get_parent(), Sound.STRIKE, -12, position.x, 1.32)


func _orb(origin: Vector2, direction: Vector2, fireball := false) -> void:
	var orb := Orb.instantiate()
	orb.position = origin
	orb.velocity_dir = direction
	orb.is_fireball = fireball
	if fireball:
		orb.speed = 620.0 if phase == Phase.UNBOUND else 460.0
	else:
		orb.speed = 288.0 if phase == Phase.UNBOUND else 188.0
	orb.damage = 2 if phase == Phase.UNBOUND else 1
	orb.material = material
	get_parent().add_child(orb)


func take_damage(amount: int, _knockback := Vector2.ZERO) -> void:
	if phase != Phase.CLOAK and phase != Phase.UNBOUND:
		return
	hp = maxi(MAX_HP / 2 if phase == Phase.CLOAK else 1, hp - amount)
	_flash = 0.78
	if _move == Move.STALK and _hit_cooldown <= 0.0:
		sprite.play(&"hit")
		_hit_cooldown = 0.42
	GameState.boss_hp_changed.emit(hp, MAX_HP)
	if phase == Phase.CLOAK and hp == MAX_HP / 2:
		phase = Phase.REVEAL
		_reveal.call_deferred()


func _start_pillar(powerful: bool) -> void:
	_clear_pillar()
	_pillar = Pillar.new()
	_pillar.player = player
	_pillar.warning_time = 0.38 if powerful else 0.55
	_pillar.damage = 3 if powerful else 2
	_pillar.position = Vector2(clampf(player.position.x, left, left + 640.0), FLOOR_Y)
	_pillar.erupted.connect(_on_pillar_erupted)
	get_parent().add_child(_pillar)
	_begin(Move.PILLAR, _pillar.warning_time + Pillar.ERUPTION_TIME + Pillar.FADE_TIME)
	_set_manual_pose(&"attack", 0)


func _on_pillar_erupted() -> void:
	if _move == Move.PILLAR and (phase == Phase.CLOAK or phase == Phase.UNBOUND):
		_set_manual_pose(&"attack", CAST_RELEASE_POSE)


func _clear_pillar() -> void:
	if is_instance_valid(_pillar):
		_pillar.set_physics_process(false)
		_pillar.queue_free()
	_pillar = null


func _clear_orbs() -> void:
	for orb in get_tree().get_nodes_in_group("enemy_projectile"):
		orb.queue_free()


func _reveal() -> void:
	_clear_pillar()
	_clear_orbs()
	player.set_cutscene_locked(true)
	player.shake_camera(6)
	Sound.play(get_parent(), Sound.FRACTURE, -5, position.x)
	var tear := create_tween()
	tear.tween_property(sprite.material, "shader_parameter/dissolve", 1.0, 0.78)
	tear.parallel().tween_property(self, "position:y", FLOOR_Y - 38, 0.78)
	await tear.finished
	var scraps := VFXUtil.spawn_burst(get_parent(), position + Vector2.UP * 74 * SIZE_MULTIPLIER, Color("502361"), 46, 184)
	scraps.scale_amount_max = 10
	# The powered phase shares the horned art until its own sheet is assigned.
	if second_form_frames:
		_use_form(second_form_frames)
	sprite.play(&"idle")
	Sound.play(get_parent(), Sound.ALIEN_ROAR, -7, position.x, 0.84)
	var emerge := create_tween().set_parallel()
	emerge.tween_property(sprite.material, "shader_parameter/dissolve", 0.0, 0.54)
	emerge.tween_method(_refill, hp, MAX_HP, 1.0)
	emerge.tween_property(self, "position:y", FLOOR_Y, 0.35).set_delay(0.66).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await emerge.finished
	player.shake_camera(10)
	player.last_stand = true
	player.set_cutscene_locked(false)
	phase = Phase.UNBOUND
	_attack = 0
	_begin(Move.CAST, 0.58)


func _refill(value: int) -> void:
	hp = value
	GameState.boss_hp_changed.emit(hp, MAX_HP)


func _finish_duel() -> void:
	phase = Phase.EXECUTION
	_clear_pillar()
	_clear_orbs()
	set_deferred("collision_layer", 0)
	sprite.play(&"idle")
	last_stand.emit()


func _draw() -> void:
	if phase == Phase.EXECUTION:
		return
	if phase == Phase.ENTRY:
		if position.x < left - 120.0:
			return
		var pulse := sin(_elapsed * 9.0)
		_draw_entry_glow(_hand(), (54.0 + pulse * 5 + _entrance_flare * 25) * SIZE_MULTIPLIER, 0.28 + _entrance_flare * 0.35)
		_draw_entry_glow(sprite.position + Vector2(24, -223) * SIZE_MULTIPLIER, (19.0 + pulse * 1.5) * SIZE_MULTIPLIER, 0.20 + pulse * 0.06)
		return
	if _dash_active() and _move != Move.CHARGE:
		if _move == Move.STUN and phase in [Phase.CLOAK, Phase.UNBOUND]:
			for i in 3:
				var angle := _elapsed * 5.0 + i * TAU / 3.0
				var center := Vector2(0, -80) + Vector2(cos(angle) * 17, sin(angle) * 4)
				draw_line(center - Vector2(3, 0), center + Vector2(3, 0), Color("ffcd55"), 1.6)
				draw_line(center - Vector2(0, 4), center + Vector2(0, 4), Color("fff3a3"), 1.6)
		return
	var charge := _move == Move.CHARGE or _move == Move.CAST or _move == Move.DOOM
	var radius := 36.0 + sin(_elapsed * 6) * 3
	if charge:
		radius += 44 * (1.0 - clampf(_timer, 0, 1))
	radius *= SIZE_MULTIPLIER
	draw_texture_rect(_halo, Rect2(_hand() - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, Color(0.65, 0.04, 1, 0.46))
	if phase != Phase.CLOAK and phase != Phase.UNBOUND:
		return
	if _move == Move.CHARGE:
		draw_line(Vector2(0, -6), Vector2(_target_x - position.x, -6), Color(0.85, 0.2, 1, 0.55), 2)
	if _move == Move.SLAM or _move == Move.RISE:
		draw_line(Vector2(-78, 306 - position.y), Vector2(78, 306 - position.y), Color("e278ff"), 3)
	if _move == Move.DOOM:
		var u := 1.0 - clampf(_timer / 1.2, 0, 1)
		draw_circle(_hand(), 720 * u * u, Color(0.22, 0.01, 0.36, 0.72 * u))
		draw_arc(_hand(), 720 * u * u, 0, TAU, 100, Color(0.88, 0.3, 1, 0.85), 4)


func _draw_entry_glow(center: Vector2, radius: float, strength: float) -> void:
	draw_texture_rect(_halo, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, Color(0.65, 0.12, 1.0, strength))
