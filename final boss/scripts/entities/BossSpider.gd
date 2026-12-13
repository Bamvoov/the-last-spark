extends CharacterBody2D

const EyeGlow := preload("res://scripts/entities/SpiderEyeGlow.gd")
const WALK_EYES := [Vector2(19, 8), Vector2(18, 20), Vector2(13, -5), Vector2(17, 16)]
const JUMP_EYES := [Vector2(19, 8), Vector2(13, -5)]
const JUMP_SPEED := 360.0
const JUMP_GRAVITY := 1180.0
const TEX_0 := preload("res://assets/sprites/enemies/boss_spider/frame_0.png")
const TEX_1 := preload("res://assets/sprites/enemies/boss_spider/frame_1.png")
const TEX_2 := preload("res://assets/sprites/enemies/boss_spider/frame_2.png")
const TEX_3 := preload("res://assets/sprites/enemies/boss_spider/frame_3.png")
const WebProjectileScene := preload("res://scenes/entities/WebProjectile.tscn")
const SunShardScene := preload("res://scenes/entities/SunShard.tscn")

@export var max_hp: int = 20
@export var trigger_x: float = 1340.0
@export var arena_min_x: float = 1320.0
@export var arena_max_x: float = 1760.0
@export var floor_y: float = 308.0

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var back_light: PointLight2D = $BackLight

enum State { WAITING, DROPPING, IDLE, WINDUP_WEB, WINDUP_JUMP, JUMPING }

var _eye_glow := EyeGlow.new()
var _targeted_pounce := false
var hp: int
var state: State = State.WAITING
var dead: bool = false
var _dir: int = -1
var _timer: float = 0.0
var _flash_timer: float = 0.0
var _next_is_jump: bool = false
var _web_alpha: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	_setup_animations()
	anim_sprite.add_child(_eye_glow)
	back_light.texture = VFXUtil.make_radial_texture(128, Color(1.0, 0.85, 0.35, 0.9), Color(1.0, 0.55, 0.1, 0.0))
	global_position.y = floor_y - 340.0
	visible = false


func _setup_animations() -> void:
	var sf := SpriteFrames.new()
	sf.add_animation("walk")
	sf.set_animation_speed("walk", 7.0)
	sf.set_animation_loop("walk", true)
	sf.add_frame("walk", TEX_0)
	sf.add_frame("walk", TEX_1)
	sf.add_frame("walk", TEX_2)
	sf.add_frame("walk", TEX_3)

	sf.add_animation("windup")
	sf.set_animation_speed("windup", 4.0)
	sf.set_animation_loop("windup", false)
	sf.add_frame("windup", TEX_2)

	sf.add_animation("jump")
	sf.set_animation_speed("jump", 6.0)
	sf.set_animation_loop("jump", false)
	sf.add_frame("jump", TEX_0)
	sf.add_frame("jump", TEX_2)

	anim_sprite.sprite_frames = sf
	anim_sprite.play("walk")


func _process(delta: float) -> void:
	var offset: Vector2
	match anim_sprite.animation:
		&"jump": offset = JUMP_EYES[anim_sprite.frame]
		&"windup": offset = WALK_EYES[2]
		_: offset = WALK_EYES[anim_sprite.frame]
	var cue := 0.0
	if state == State.WINDUP_JUMP:
		cue = 1.0 - clampf(_timer / (0.35 if _targeted_pounce else 0.25), 0.0, 1.0)
	elif state == State.WINDUP_WEB:
		cue = 1.0 - clampf(_timer / 0.22, 0.0, 1.0)
	_eye_glow.update_eyes(delta, offset, anim_sprite.flip_h, cue)


func _physics_process(delta: float) -> void:
	if dead:
		return

	if _flash_timer > 0.0:
		_flash_timer -= delta
		anim_sprite.modulate = Color(2.6, 2.6, 2.6, 1.0)
	else:
		anim_sprite.modulate = Color.WHITE

	var player := get_tree().get_first_node_in_group("player") as Node2D

	if state == State.WAITING:
		if GameState.has_light_sword and player and player.global_position.x >= trigger_x:
			_start_drop()
		return

	if state == State.DROPPING:
		velocity.x = 0.0
		velocity.y = minf(680.0, velocity.y + 1800.0 * delta)
		global_position.y += velocity.y * delta
		queue_redraw()
		if global_position.y >= floor_y:
			global_position.y = floor_y
			velocity.y = 0.0
			_on_drop_impact(player)
		return

	if _web_alpha > 0.0:
		_web_alpha = maxf(0.0, _web_alpha - delta * 2.5)
		queue_redraw()

	if not is_on_floor():
		velocity.y = minf(640.0, velocity.y + JUMP_GRAVITY * delta)

	_timer -= delta
	if player and state != State.JUMPING:
		_dir = 1 if player.global_position.x >= global_position.x else -1
	anim_sprite.flip_h = _dir < 0

	match state:
		State.IDLE:
			velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			if anim_sprite.animation != "walk":
				anim_sprite.play("walk")
			if _timer <= 0.0:
				if _next_is_jump:
					state = State.WINDUP_JUMP
					_targeted_pounce = randf() < 0.4
					_timer = 0.35 if _targeted_pounce else 0.25
					anim_sprite.play("windup")
				else:
					state = State.WINDUP_WEB
					_timer = 0.22
					anim_sprite.play("windup")
				_next_is_jump = not _next_is_jump

		State.WINDUP_WEB:
			velocity.x = 0.0
			if _timer <= 0.0:
				_throw_web(player)
				state = State.IDLE
				_timer = 0.55

		State.WINDUP_JUMP:
			velocity.x = 0.0
			if _timer <= 0.0:
				state = State.JUMPING
				velocity.x = _dir * 290.0
				velocity.y = -JUMP_SPEED
				if _targeted_pounce and player:
					var landing_x := clampf(player.global_position.x, arena_min_x, arena_max_x)
					var flight_time := ceilf(1.0 + 2.0 * JUMP_SPEED / (JUMP_GRAVITY * delta)) * delta
					velocity.x = (landing_x - global_position.x) / flight_time
				anim_sprite.play("jump")
				SoundFX.play_jump()

		State.JUMPING:
			if is_on_floor() and velocity.y >= 0.0:
				velocity.x = 0.0
				state = State.IDLE
				_timer = 0.55
				if player and player.has_method("shake_camera"):
					player.shake_camera(7.0 if _targeted_pounce else 4.5)
				VFXUtil.spawn_burst(get_parent(), global_position, Color(0.85, 0.85, 0.9), 18 if _targeted_pounce else 10, 110.0 if _targeted_pounce else 85.0)

	move_and_slide()
	global_position.x = clampf(global_position.x, arena_min_x, arena_max_x)
	_check_player_touch(player)


func _start_drop() -> void:
	state = State.DROPPING
	visible = true
	_web_alpha = 0.9
	velocity = Vector2(0.0, 120.0)


func _on_drop_impact(player: Node2D) -> void:
	state = State.IDLE
	_timer = 1.1
	SoundFX.play_boss_roar()
	if player and player.has_method("shake_camera"):
		player.shake_camera(11.0)
	VFXUtil.spawn_burst(get_parent(), global_position, Color(1.0, 0.88, 0.4), 28, 170.0)
	_trigger_impact_frame()
	GameState.boss_active = true
	GameState.boss_started.emit("BROODMOTHER", max_hp)
	GameState.show_message("BROODMOTHER drops from the canopy!")


func _trigger_impact_frame() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 12
	get_tree().current_scene.add_child(layer)

	var rect := ColorRect.new()
	rect.color = Color(1.0, 1.0, 1.0, 0.85)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)

	var tw := layer.create_tween()
	tw.tween_interval(0.05)
	tw.tween_property(rect, "color:a", 0.0, 0.16)
	tw.finished.connect(layer.queue_free)


func _throw_web(player: Node2D) -> void:
	var base_dir := Vector2(_dir, -0.08).normalized()
	if player:
		base_dir = (player.global_position - (global_position + Vector2(0, -24))).normalized()
	var angles := [-0.14, 0.14] if hp <= max_hp / 2 else [0.0]
	for ang in angles:
		var web := WebProjectileScene.instantiate()
		web.velocity_dir = base_dir.rotated(ang)
		web.speed = 225.0
		web.global_position = global_position + Vector2(_dir * 26.0, -24.0)
		get_parent().add_child(web)
	SoundFX.play_bolt()


func _check_player_touch(player: Node2D) -> void:
	if player and global_position.distance_to(player.global_position + Vector2(0, 14)) < 34.0:
		if player.has_method("take_damage"):
			var kb := Vector2((1 if player.global_position.x >= global_position.x else -1) * 200.0, -150.0)
			player.take_damage(1, kb)


func take_damage(amount: int, _knockback: Vector2 = Vector2.ZERO) -> void:
	if dead or state == State.WAITING or state == State.DROPPING:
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

	# Black shadow bursts and dissolves from the defeated boss, releasing the Sun Shard
	var origin := global_position + Vector2(0, -34)
	VFXUtil.spawn_burst(get_parent(), origin, Color(0.05, 0.03, 0.08, 0.95), 34, 185.0)
	VFXUtil.spawn_burst(get_parent(), origin, Color(0.18, 0.06, 0.25, 0.9), 20, 130.0)
	_spawn_shadow_release(origin)

	var shard := SunShardScene.instantiate()
	get_parent().add_child(shard)
	shard.drop_from(origin, Vector2(global_position.x, floor_y - 26.0))

	GameState.show_message("A dark shadow bursts away, releasing the Sun Shard!")
	queue_free()


func _spawn_shadow_release(origin: Vector2) -> void:
	var shadow := Sprite2D.new()
	shadow.global_position = origin
	shadow.texture = VFXUtil.make_radial_texture(128, Color(0.04, 0.02, 0.06, 0.95), Color(0.08, 0.02, 0.12, 0.0))
	shadow.scale = Vector2(0.8, 0.8)
	get_parent().add_child(shadow)
	var tw := shadow.create_tween().set_parallel()
	tw.tween_property(shadow, "scale", Vector2(2.6, 2.6), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(shadow, "modulate:a", 0.0, 0.55)
	tw.finished.connect(shadow.queue_free)


func _draw() -> void:
	if _web_alpha > 0.01:
		draw_line(Vector2(0.0, -48.0), Vector2(0.0, -450.0), Color(0.96, 0.98, 1.0, _web_alpha), 2.0, true)
