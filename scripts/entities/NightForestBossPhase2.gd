extends CharacterBody2D

signal phase2_started
signal last_stand_triggered
signal defeated

const ECLIPSE_SHADER := preload("res://shaders/eclipse.gdshader")

const TEX_0 := preload("res://assets/sprites/enemies/boss_night_forest/frame_0.png")
const TEX_1 := preload("res://assets/sprites/enemies/boss_night_forest/frame_1.png")
const TEX_2 := preload("res://assets/sprites/enemies/boss_night_forest/frame_2.png")
const TEX_3 := preload("res://assets/sprites/enemies/boss_night_forest/frame_3.png")
const TEX_4 := preload("res://assets/sprites/enemies/boss_night_forest/frame_4.png")

const MeteoroidScene := preload("res://scenes/entities/Meteoroid.tscn")
const BossMagicSpellScene := preload("res://scenes/entities/BossMagicSpell.tscn")
const SunShardScene := preload("res://scenes/entities/SunShard.tscn")
const MountainSound := preload("res://scripts/levels/MountainSound.gd")

@export var max_hp: int = 100
@export var hud_max_hp: int = 100
@export var boss_title: String = "KIRMADA — PHASE II"
@export var trigger_x: float = 980.0
@export var arena_min_x: float = 920.0
@export var arena_max_x: float = 1530.0
@export var floor_y: float = 308.0
@export var sky_y: float = 176.0
@export var wait_for_phase1: bool = false
@export var drop_sun_shard: bool = true
@export var invincible_last_stand: bool = true
@export var survival_seconds := 20.0
@export_range(0.0, 1.0) var doom_hp_ratio: float = 0.2

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var back_light: PointLight2D = $BackLight
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

enum State { WAITING, SPAWNING, IDLE, WINDUP_METEOR, CAST_METEOR, WINDUP_SPELL, CAST_SPELL, REPOSITION, DOOM, CUTSCENE }

var hp: int
var _survival_elapsed := 0.0
var _enraged_cast := false
var state: State = State.WAITING
var dead: bool = false

var _dir: int = -1
var _timer: float = 0.0
var _hover_t: float = 0.0
var _flash_timer: float = 0.0
var _touch_cooldown: float = 0.0
var _attack_cycle: int = 0
var _burst_remaining: int = 0
var _burst_cooldown: float = 0.0
var _spell_charge: float = 0.0
var _meteor_charge: float = 0.0
var _reposition_target_pos: Vector2 = Vector2(1420.0, 308.0)
var _reposition_step: int = 0
var _is_airborne: bool = false
var _sky_attacks_left: int = 0
var _ambient_mist: CPUParticles2D
var _mist_puffs: Array[Dictionary] = []
var _mist_tex: Texture2D
var _unshaded_mat: CanvasItemMaterial


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	_mist_tex = VFXUtil.make_radial_texture(96, Color(0.03, 0.015, 0.06, 0.88), Color(0.05, 0.02, 0.09, 0.0))
	_unshaded_mat = CanvasItemMaterial.new()
	_unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	_setup_animations()
	_setup_mist_aura()

	back_light.texture = VFXUtil.make_radial_texture(140, Color(0.78, 0.28, 1.0, 0.95), Color(0.3, 0.05, 0.55, 0.0))
	anim_sprite.material = _unshaded_mat
	visible = false
	collision_shape.disabled = true


func _setup_animations() -> void:
	var sf := SpriteFrames.new()
	sf.add_animation("idle")
	sf.set_animation_speed("idle", 4.5)
	sf.set_animation_loop("idle", true)
	sf.add_frame("idle", TEX_0)
	sf.add_frame("idle", TEX_1)

	sf.add_animation("cast_meteor")
	sf.set_animation_speed("cast_meteor", 6.0)
	sf.set_animation_loop("cast_meteor", false)
	sf.add_frame("cast_meteor", TEX_2)
	sf.add_frame("cast_meteor", TEX_3)

	sf.add_animation("cast_spell")
	sf.set_animation_speed("cast_spell", 7.0)
	sf.set_animation_loop("cast_spell", false)
	sf.add_frame("cast_spell", TEX_2)
	sf.add_frame("cast_spell", TEX_3)
	sf.add_frame("cast_spell", TEX_4)

	anim_sprite.sprite_frames = sf
	anim_sprite.play("idle")


func _setup_mist_aura() -> void:
	_ambient_mist = CPUParticles2D.new()
	_ambient_mist.amount = 28
	_ambient_mist.lifetime = 1.35
	_ambient_mist.emitting = false
	_ambient_mist.local_coords = false
	_ambient_mist.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_ambient_mist.emission_rect_extents = Vector2(46.0, 26.0)
	_ambient_mist.position = Vector2(0.0, -34.0)
	_ambient_mist.direction = Vector2(0.0, -1.0)
	_ambient_mist.spread = 85.0
	_ambient_mist.initial_velocity_min = 8.0
	_ambient_mist.initial_velocity_max = 28.0
	_ambient_mist.gravity = Vector2(0.0, -6.0)
	_ambient_mist.scale_amount_min = 6.0
	_ambient_mist.scale_amount_max = 14.0
	_ambient_mist.color = Color(0.04, 0.02, 0.07, 0.72)
	_ambient_mist.z_index = -1
	_ambient_mist.material = _unshaded_mat
	add_child(_ambient_mist)

	# Orbiting / billowing ground mist puffs drawn smoothly beneath the cloak
	for i in 10:
		_mist_puffs.append({
			"x": randf_range(-56.0, 56.0),
			"y": randf_range(-18.0, 4.0),
			"r": randf_range(16.0, 28.0),
			"phase": randf_range(0.0, TAU),
			"speed": randf_range(1.1, 2.2),
			"alpha": randf_range(0.45, 0.78),
		})


## Call this from Phase 1 boss transition (or triggered automatically when player approaches).
func activate_phase2(spawn_pos: Vector2 = Vector2.INF) -> void:
	if dead or state != State.WAITING:
		return
	if spawn_pos.is_finite():
		global_position = Vector2(clampf(spawn_pos.x, arena_min_x + 70.0, arena_max_x - 70.0), floor_y)
	else:
		global_position = Vector2(global_position.x, floor_y)

	visible = true
	state = State.SPAWNING
	_timer = 1.15
	_ambient_mist.emitting = true
	anim_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
	anim_sprite.scale = Vector2(0.62, 0.62)
	anim_sprite.play("cast_meteor")

	_spawn_black_mist_cloud(global_position + Vector2(0.0, -48.0), 1.45)
	MountainSound.play(get_parent(), MountainSound.ALIEN_ROAR, -4.0, global_position.x, 0.84)

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if invincible_last_stand and player:
		player.last_stand = true
	if player and player.has_method("shake_camera"):
		player.shake_camera(7.5)

	var tw := create_tween().set_parallel()
	tw.tween_property(anim_sprite, "modulate:a", 1.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(anim_sprite, "scale", Vector2(0.86, 0.86), 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	GameState.boss_active = true
	var bar_max := maxi(max_hp, hud_max_hp)
	GameState.boss_started.emit(boss_title, bar_max)
	GameState.boss_hp_changed.emit(hp, bar_max)
	GameState.show_message("Black mist surges as Kirmada reveals his true form!")
	phase2_started.emit()


func _process(delta: float) -> void:
	if state == State.CUTSCENE:
		return
	_hover_t += delta
	if visible and not dead:
		if state != State.REPOSITION:
			anim_sprite.position.y = -76.0 + 6.0 * sin(_hover_t * 1.45) + 2.5 * sin(_hover_t * 3.65)
		var charge := maxf(_spell_charge, _meteor_charge)
		back_light.texture_scale = 0.95 + charge * charge * 0.8
		if _flash_timer > 0.0:
			_flash_timer -= delta
			anim_sprite.modulate = Color(2.1, 0.85, 2.3, anim_sprite.modulate.a)
		elif state != State.SPAWNING and state != State.REPOSITION:
			anim_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
		back_light.energy = 1.25 + sin(_hover_t * 4.0) * 0.25 + _spell_charge * 0.9 + _meteor_charge * 1.1
		queue_redraw()


func _physics_process(delta: float) -> void:
	if dead or state == State.CUTSCENE:
		return

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if _touch_cooldown > 0.0:
		_touch_cooldown -= delta

	if state == State.WAITING:
		if not wait_for_phase1 and player and player.global_position.x >= trigger_x:
			activate_phase2()
		return

	if invincible_last_stand and player and state not in [State.SPAWNING, State.DOOM]:
		_survival_elapsed += delta
		if GameState.hp <= 1.0 or _survival_elapsed >= survival_seconds:
			_begin_doom(player)
			return

	if player and state != State.REPOSITION and state != State.DOOM:
		_dir = 1 if player.global_position.x >= global_position.x else -1
		# Source art holds the purple flame in its right-side hand (+X), so flip when facing left
		anim_sprite.flip_h = (_dir < 0)

	# Speed up combat and its animation together, keeping the opening grace,
	# survival clock and final cutscene on real time.
	var tempo := 1.0
	if _attack_cycle > 0 and state != State.DOOM:
		tempo = 1.25
	anim_sprite.speed_scale = tempo
	delta *= tempo

	match state:
		State.SPAWNING:
			_timer -= delta
			if int(_timer * 10.0) != int((_timer + delta) * 10.0):
				_spawn_black_mist_cloud(global_position + Vector2(randf_range(-28.0, 28.0), randf_range(-65.0, -15.0)), 0.75)
			if _timer <= 0.0:
				collision_shape.disabled = false
				state = State.IDLE
				_timer = 1.05
				anim_sprite.play("idle")

		State.IDLE:
			_timer -= delta
			_spell_charge = move_toward(_spell_charge, 0.0, delta * 3.0)
			_meteor_charge = move_toward(_meteor_charge, 0.0, delta * 3.0)
			if _timer <= 0.0:
				_choose_next_action(player)

		State.WINDUP_METEOR:
			_timer -= delta
			_meteor_charge = 1.0 - clampf(_timer / 0.85, 0.0, 1.0)
			if _timer <= 0.0:
				state = State.CAST_METEOR
				_burst_remaining = 3 if _enraged_cast else 2
				_burst_cooldown = 0.0
				anim_sprite.play("cast_meteor")

		State.CAST_METEOR:
			_burst_cooldown -= delta
			if _burst_remaining > 0 and _burst_cooldown <= 0.0:
				_spawn_single_meteor(player, _burst_remaining)
				_burst_remaining -= 1
				_burst_cooldown = 0.36 if _enraged_cast else 0.42
			elif _burst_remaining <= 0:
				_meteor_charge = 0.0
				state = State.IDLE
				_timer = 0.85 if _enraged_cast else 1.05
				anim_sprite.play("idle")

		State.WINDUP_SPELL:
			_timer -= delta
			_spell_charge = 1.0 - clampf(_timer / 0.7, 0.0, 1.0)
			if _timer <= 0.0:
				state = State.CAST_SPELL
				_burst_remaining = 3 if _enraged_cast else 2
				_burst_cooldown = 0.0
				anim_sprite.play("cast_spell")

		State.CAST_SPELL:
			_burst_cooldown -= delta
			if _burst_remaining > 0 and _burst_cooldown <= 0.0:
				_fire_magic_spell(player, _burst_remaining)
				_burst_remaining -= 1
				_burst_cooldown = 0.30
			elif _burst_remaining <= 0:
				_spell_charge = 0.0
				state = State.IDLE
				_timer = 0.80 if _enraged_cast else 1.0
				anim_sprite.play("idle")

		State.REPOSITION:
			_update_reposition(delta)

		State.DOOM:
			_timer -= delta
			queue_redraw()
			if _timer <= 0.0:
				_trigger_last_stand_cutscene()
			return

	if state != State.SPAWNING and state != State.REPOSITION and state != State.DOOM:
		_check_player_touch(player)


func _choose_next_action(_player: Node2D) -> void:
	_attack_cycle += 1
	if _is_airborne:
		if _sky_attacks_left <= 0:
			_start_reposition(false)
			return
		_sky_attacks_left -= 1
		_begin_attack(_attack_cycle % 2 == 0)
		return

	# Stay grounded for 3 attacks so melee openings feel fair; teleport to sky only every 4th cycle
	if _attack_cycle % 4 == 0:
		_start_reposition(true)
		return

	_begin_attack(_attack_cycle % 2 == 1)


func _begin_attack(use_meteor: bool) -> void:
	# Lock the volley pattern so a threshold crossing cannot change its spread mid-cast.
	_enraged_cast = hp <= max_hp / 2 or (invincible_last_stand and _survival_elapsed >= survival_seconds * 0.5)
	if use_meteor:
		state = State.WINDUP_METEOR
		_timer = 0.85
		anim_sprite.play("cast_meteor")
		_spawn_black_mist_cloud(global_position + Vector2(0.0, -30.0), 0.7)
		MountainSound.play(get_parent(), MountainSound.INHALE, -7.0, global_position.x, 1.0)
	else:
		state = State.WINDUP_SPELL
		_timer = 0.7
		anim_sprite.play("cast_spell")
		_spawn_black_mist_cloud(_hand_world_pos(), 0.5)
		SoundFX.play_bolt()


func _start_reposition(to_sky: bool) -> void:
	state = State.REPOSITION
	_reposition_step = 0
	_timer = 0.36
	collision_shape.set_deferred("disabled", true)
	var mid_x := (arena_min_x + arena_max_x) * 0.5
	if to_sky:
		_is_airborne = true
		_sky_attacks_left = 1
		var sky_slots := [arena_min_x + 125.0, mid_x, arena_max_x - 125.0]
		var chosen_x: float = sky_slots[randi() % sky_slots.size()]
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player and absf(chosen_x - player.global_position.x) < 60.0:
			chosen_x = (arena_min_x + 125.0) if player.global_position.x >= mid_x else (arena_max_x - 125.0)
		_reposition_target_pos = Vector2(chosen_x, sky_y)
	else:
		_is_airborne = false
		var target_x := (arena_min_x + 85.0) if global_position.x >= mid_x else (arena_max_x - 85.0)
		_reposition_target_pos = Vector2(target_x, floor_y)
	_spawn_black_mist_cloud(global_position + Vector2(0.0, -45.0), 1.15)
	MountainSound.play(get_parent(), MountainSound.RETREAT, -8.0, global_position.x, 1.15)


func _update_reposition(delta: float) -> void:
	_timer -= delta
	if _reposition_step == 0:
		var windup := 1.0 - smoothstep(0.09, 0.36, _timer)
		anim_sprite.position.y = -76.0 + 13.0 * windup - 32.0 * (1.0 - smoothstep(0.0, 0.09, _timer))
		anim_sprite.modulate.a = smoothstep(0.0, 0.09, _timer)
		if _timer <= 0.0:
			var ghost := Sprite2D.new()
			ghost.texture = anim_sprite.sprite_frames.get_frame_texture(anim_sprite.animation, anim_sprite.frame)
			ghost.flip_h = anim_sprite.flip_h
			ghost.scale = anim_sprite.scale
			ghost.position = anim_sprite.global_position
			ghost.material = _unshaded_mat
			ghost.modulate = Color(0.63, 0.2, 1.0, 0.55)
			get_parent().add_child(ghost)
			var fade := ghost.create_tween()
			fade.tween_property(ghost, "modulate:a", 0.0, 0.34)
			fade.tween_callback(ghost.queue_free)
			global_position = _reposition_target_pos
			_reposition_step = 1
			_timer = 0.38
			_spawn_black_mist_cloud(global_position + Vector2(0.0, -45.0), 1.35 if _is_airborne else 1.2)
	else:
		anim_sprite.modulate.a = 1.0 - smoothstep(0.21, 0.34, _timer)
		anim_sprite.position.y = -76.0 - 34.0 * smoothstep(0.14, 0.38, _timer)
		if _reposition_step == 1 and _timer <= 0.14:
			_reposition_step = 2
			var spark = get_tree().get_first_node_in_group("player")
			if spark:
				spark.shake_camera(2.4 if _is_airborne else 5.5)
			var origin := global_position + Vector2.UP * (62 if _is_airborne else 4)
			VFXUtil.spawn_burst(get_parent(), origin, Color("b457ff"), 25, 144).material = _unshaded_mat
			MountainSound.play(get_parent(), MountainSound.RUSH if _is_airborne else MountainSound.STONE, -12, origin.x, 0.84)
		if _timer <= 0.0:
			anim_sprite.modulate.a = 1.0
			collision_shape.set_deferred("disabled", false)
			state = State.IDLE
			_timer = 0.65 if _is_airborne else 0.85
			anim_sprite.play("idle")


func _hand_world_pos() -> Vector2:
	return global_position + Vector2(_dir * 34.0, -82.0)


func _spawn_single_meteor(player: Node2D, slot_left: int) -> void:
	var aim_pos := Vector2(clampf(global_position.x - 160.0, arena_min_x + 40.0, arena_max_x - 40.0), floor_y)
	if player:
		var total := 3 if _enraged_cast else 2
		var idx := clampi(total - slot_left, 0, 2)
		var spread := [0.0, -72.0, 72.0]
		var off: float = spread[idx] + randf_range(-10.0, 10.0)
		aim_pos = Vector2(
			clampf(player.global_position.x + off, arena_min_x + 36.0, arena_max_x - 36.0),
			clampf(player.global_position.y, 80.0, floor_y)
		)

	# Project straight from the boss's sky hand when airborne & nearby, otherwise from the sky above the boss's side
	var hand := _hand_world_pos()
	var launch_from_hand := _is_airborne and absf(hand.x - aim_pos.x) <= 135.0
	var start_y := hand.y if launch_from_hand else -32.0
	var dx_to_boss := (hand.x if launch_from_hand else global_position.x) - aim_pos.x
	var side_offset := dx_to_boss if launch_from_hand else signf(dx_to_boss) * clampf(absf(dx_to_boss) * 0.42, 0.0, 130.0)
	var start_x := clampf(aim_pos.x + side_offset, arena_min_x + 20.0, arena_max_x - 20.0)
	var start_pos := Vector2(start_x, start_y)

	# Extend the ray straight from start_pos through aim_pos down to floor_y
	var dy_total := floor_y - start_y
	var dy_aim := maxf(40.0, aim_pos.y - start_y)
	var land_x := clampf(start_x + (aim_pos.x - start_x) * (dy_total / dy_aim), arena_min_x + 20.0, arena_max_x - 20.0)

	var meteor := MeteoroidScene.instantiate()
	meteor.floor_y = floor_y
	meteor.intense = _enraged_cast
	meteor.rotate_to_direction = true
	meteor.flight_time = (0.86 if meteor.intense else 1.04) if launch_from_hand else (0.96 if meteor.intense else 1.14)
	meteor.landing_position = Vector2(land_x, floor_y)
	meteor.position = start_pos
	get_parent().add_child(meteor)

	if not launch_from_hand:
		_spawn_projection_flare(hand, Vector2(start_x, 6.0))
	VFXUtil.spawn_burst(get_parent(), hand, Color(0.85, 0.3, 1.0, 0.95), 10, 110.0)
	if player and player.has_method("shake_camera"):
		player.shake_camera(2.2)


func _spawn_projection_flare(from_pos: Vector2, sky_pos: Vector2) -> void:
	if get_parent() == null:
		return
	var line := Line2D.new()
	line.points = PackedVector2Array([from_pos, sky_pos])
	line.width = 3.0
	line.default_color = Color(0.88, 0.42, 1.0, 0.72)
	line.material = _unshaded_mat
	get_parent().add_child(line)
	var tw := line.create_tween()
	tw.tween_property(line, "modulate:a", 0.0, 0.24)
	tw.finished.connect(line.queue_free)


func _fire_magic_spell(player: Node2D, shot_index: int) -> void:
	var origin := _hand_world_pos()
	var target_pos := origin + Vector2(_dir * 180.0, 36.0)
	if player:
		player.shake_camera(2.0)
		target_pos = player.global_position + Vector2(0.0, 6.0)
	var base_dir := (target_pos - origin).normalized()
	var enraged := _enraged_cast

	var angles := [0.0]
	if shot_index == 1 and enraged:
		angles = [-0.15, 0.15]

	for ang in angles:
		var spell := BossMagicSpellScene.instantiate()
		spell.velocity_dir = base_dir.rotated(ang)
		spell.speed = 265.0 if enraged else 220.0
		spell.floor_y = floor_y
		spell.global_position = origin
		get_parent().add_child(spell)

	VFXUtil.spawn_burst(get_parent(), origin, Color(0.88, 0.36, 1.0, 0.95), 10, 110.0)
	SoundFX.play_bolt()


func _spawn_black_mist_cloud(origin: Vector2, strength: float = 1.0) -> void:
	if get_parent() == null:
		return
	var cloud := CPUParticles2D.new()
	cloud.position = origin
	cloud.emitting = true
	cloud.one_shot = true
	cloud.explosiveness = 0.85
	cloud.amount = int(round(22.0 * strength))
	cloud.lifetime = 0.85
	cloud.spread = 180.0
	cloud.initial_velocity_min = 24.0 * strength
	cloud.initial_velocity_max = 88.0 * strength
	cloud.gravity = Vector2(0.0, -18.0)
	cloud.scale_amount_min = 8.0 * strength
	cloud.scale_amount_max = 18.0 * strength
	cloud.color = Color(0.03, 0.015, 0.06, 0.88)
	cloud.material = _unshaded_mat
	get_parent().add_child(cloud)
	cloud.finished.connect(cloud.queue_free)

	var puff_count := int(round(6.0 * strength))
	for i in puff_count:
		var spr := Sprite2D.new()
		spr.texture = _mist_tex
		spr.global_position = origin + Vector2(randf_range(-42.0, 42.0), randf_range(-28.0, 22.0)) * strength
		spr.scale = Vector2(0.6, 0.45) * strength
		spr.z_index = 2
		spr.material = _unshaded_mat
		get_parent().add_child(spr)
		var tw := spr.create_tween().set_parallel()
		tw.tween_property(spr, "scale", Vector2(1.45, 1.05) * strength, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(spr, "position:y", spr.position.y - randf_range(12.0, 28.0), 0.85)
		tw.tween_property(spr, "modulate:a", 0.0, 0.85)
		tw.finished.connect(spr.queue_free)


func _check_player_touch(player: Node2D) -> void:
	if _touch_cooldown > 0.0 or player == null:
		return
	var rel_x := absf(player.global_position.x - global_position.x)
	var rel_y := player.global_position.y - global_position.y
	if rel_x < 18.0 and rel_y >= -98.0 and rel_y <= -2.0:
		if player.has_method("take_damage"):
			_touch_cooldown = 0.65
			var kb := Vector2((1.0 if player.global_position.x >= global_position.x else -1.0) * 210.0, -145.0)
			player.take_damage(1, kb)


func _begin_doom(player: Node2D) -> void:
	if state == State.DOOM or state == State.CUTSCENE:
		return
	state = State.DOOM
	anim_sprite.speed_scale = 1.0
	_timer = 1.2
	_is_airborne = false
	_spell_charge = 0.0
	_meteor_charge = 0.0
	collision_shape.set_deferred("disabled", true)
	for proj in get_tree().get_nodes_in_group("enemy_projectile"):
		proj.queue_free()
	var tw := create_tween()
	tw.tween_property(self, "global_position:y", floor_y, 0.35).set_trans(Tween.TRANS_SINE)
	anim_sprite.modulate.a = 1.0
	anim_sprite.play("cast_meteor")
	MountainSound.play(get_parent(), MountainSound.INHALE, -5.0, global_position.x)
	if player:
		if "last_stand" in player:
			player.last_stand = true
		if "invuln_timer" in player:
			player.invuln_timer = maxf(player.invuln_timer, 1.5)
		if player.has_method("shake_camera"):
			player.shake_camera(5.5)


func _trigger_last_stand_cutscene() -> void:
	state = State.CUTSCENE
	anim_sprite.modulate = Color.WHITE
	anim_sprite.position.y = -76.0
	_ambient_mist.emitting = false
	back_light.enabled = false
	_mist_puffs.clear()
	queue_redraw()
	_spell_charge = 0.0
	_meteor_charge = 0.0
	anim_sprite.modulate = Color.WHITE
	anim_sprite.play("idle")
	if GameState.hp > 1:
		GameState.damage_player(GameState.hp - 1)
	last_stand_triggered.emit()


func play_pursuit(moving: bool) -> void:
	anim_sprite.play("cast_meteor" if moving else "idle")


func play_collapse(gold_edge := Color("ffb326")) -> void:
	if _ambient_mist:
		_ambient_mist.emitting = false
	var mat := ShaderMaterial.new()
	mat.shader = ECLIPSE_SHADER
	mat.set_shader_parameter("trim_sheet_mark", false)
	mat.set_shader_parameter("edge", gold_edge)
	mat.set_shader_parameter("dissolve", 0.0)
	anim_sprite.material = mat
	anim_sprite.play("cast_spell")


func set_dissolve(amount: float) -> void:
	if anim_sprite.material is ShaderMaterial:
		(anim_sprite.material as ShaderMaterial).set_shader_parameter("dissolve", amount)


func _doom_hp_threshold() -> int:
	return maxi(1, int(round(float(max_hp) * doom_hp_ratio)))


func take_damage(amount: int, _knockback: Vector2 = Vector2.ZERO) -> void:
	if dead or state in [State.WAITING, State.SPAWNING, State.REPOSITION, State.DOOM, State.CUTSCENE]:
		return
	var doom_hp := _doom_hp_threshold() if invincible_last_stand else 0
	hp = maxi(doom_hp, hp - amount)
	_flash_timer = 0.12
	GameState.boss_hp_changed.emit(hp, maxi(max_hp, hud_max_hp))
	if invincible_last_stand and hp <= doom_hp:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player == null or not player.get("dead"):
			_begin_doom(player)
	elif not invincible_last_stand and hp <= 0:
		_die()


func receive_soul_beam() -> void:
	take_damage(3)


func _die() -> void:
	dead = true
	collision_shape.set_deferred("disabled", true)
	if _ambient_mist:
		_ambient_mist.emitting = false
	GameState.boss_active = false
	GameState.set_player_evolution(GameState.PlayerEvolution.WINGED_HALO)
	GameState.boss_defeated.emit()
	SoundFX.play_victory()

	var origin := global_position + Vector2(0.0, -56.0)
	_spawn_black_mist_cloud(origin, 1.7)
	VFXUtil.spawn_burst(get_parent(), origin, Color(0.82, 0.32, 1.0, 0.95), 30, 195.0)
	VFXUtil.spawn_burst(get_parent(), origin, Color(1.0, 0.92, 0.55, 0.95), 24, 155.0)
	_trigger_impact_frame()

	if drop_sun_shard:
		var shard := SunShardScene.instantiate()
		get_parent().add_child(shard)
		shard.drop_from(origin, Vector2(clampf(global_position.x, arena_min_x + 60.0, arena_max_x - 60.0), floor_y - 24.0))

	GameState.show_message("The Hollow Antler dissolves—enter the Sun Gate!")
	defeated.emit()
	queue_free()


func _trigger_impact_frame() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 12
	get_tree().current_scene.add_child(layer)

	var rect := ColorRect.new()
	rect.color = Color(0.95, 0.85, 1.0, 0.8)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)

	var tw := layer.create_tween()
	tw.tween_interval(0.05)
	tw.tween_property(rect, "color:a", 0.0, 0.2)
	tw.finished.connect(layer.queue_free)


func _draw() -> void:
	if not visible or dead:
		return
	var fade := anim_sprite.modulate.a
	for puff in _mist_puffs:
		var dx: float = float(puff.x) + sin(_hover_t * float(puff.speed) + float(puff.phase)) * 11.0
		var dy: float = float(puff.y) + cos(_hover_t * float(puff.speed) * 0.8 + float(puff.phase)) * 3.5
		var r: float = float(puff.r) + sin(_hover_t * 1.9 + float(puff.phase)) * 3.0
		draw_circle(Vector2(dx, dy), r, Color(0.03, 0.015, 0.06, float(puff.alpha) * fade))

	var hand := Vector2(_dir * 34.0, -82.0)
	if _spell_charge > 0.02:
		draw_arc(hand, 8.0 + _spell_charge * 12.0, _hover_t * 4.0, _hover_t * 4.0 + TAU * 0.8, 20, Color(0.85, 0.35, 1.0, _spell_charge * 0.85), 2.0, true)
		draw_circle(hand, 4.0 + _spell_charge * 5.0, Color(0.95, 0.72, 1.0, _spell_charge * 0.7))
	if _meteor_charge > 0.02:
		draw_circle(hand, 7.0 + _meteor_charge * 9.0, Color(0.75, 0.2, 0.98, _meteor_charge * 0.65))
		draw_arc(hand, 16.0 - _meteor_charge * 6.0, 0.0, TAU, 24, Color(1.0, 0.65, 0.95, _meteor_charge * 0.9), 2.0, true)
	if state == State.DOOM:
		var u := 1.0 - clampf(_timer / 1.2, 0.0, 1.0)
		draw_circle(hand, 720.0 * u * u, Color(0.22, 0.01, 0.36, 0.72 * u))
		draw_arc(hand, 720.0 * u * u, 0.0, TAU, 96, Color(0.88, 0.3, 1.0, 0.85), 4.0)
