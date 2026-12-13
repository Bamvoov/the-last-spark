extends CharacterBody2D

const EyeGlow := preload("res://scripts/entities/SpiderEyeGlow.gd")
const WALK_EYES := [Vector2(11, 11), Vector2(12, 10), Vector2(12, 9), Vector2(11, 11)]
const ATTACK_EYES := [Vector2(10, 16), Vector2(10, 4), Vector2(11, 11), Vector2(6, 4), Vector2(9, 17)]
const TEX_WALK_0 := preload("res://assets/sprites/enemies/spider/walk_0.png")
const TEX_WALK_1 := preload("res://assets/sprites/enemies/spider/walk_1.png")
const TEX_WALK_2 := preload("res://assets/sprites/enemies/spider/walk_2.png")
const TEX_WALK_3 := preload("res://assets/sprites/enemies/spider/walk_3.png")

const TEX_ATK_0 := preload("res://assets/sprites/enemies/spider/attack_0.png")
const TEX_ATK_1 := preload("res://assets/sprites/enemies/spider/attack_1.png")
const TEX_ATK_2 := preload("res://assets/sprites/enemies/spider/attack_2.png")
const TEX_ATK_3 := preload("res://assets/sprites/enemies/spider/attack_3.png")
const TEX_ATK_4 := preload("res://assets/sprites/enemies/spider/attack_4.png")

@export var patrol_speed: float = 55.0
@export var patrol_min_x: float = 0.0
@export var patrol_max_x: float = 200.0
@export var max_hp: int = 3
@export var drop_from_web: bool = false
@export var web_drop_height: float = 165.0
@export var drop_trigger_distance: float = 230.0

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var eye_light: PointLight2D = $EyeLight

var _eye_glow := EyeGlow.new()
var hp: int
var _dir: int = 1
var _attacking: bool = false
var _attack_timer: float = 0.0
var _attack_cd: float = 0.8
var _recovery := 0.0
var _hit_stun: float = 0.0
var _flash_timer: float = 0.0
var _web_state: int = 0 # 0=landed, 1=hanging, 2=dropping
var _web_target_y: float = 0.0
var _web_alpha: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	if patrol_min_x == 0.0 and patrol_max_x == 200.0:
		patrol_min_x = global_position.x - 60.0
		patrol_max_x = global_position.x + 60.0
	_setup_animations()
	anim_sprite.add_child(_eye_glow)
	eye_light.texture = VFXUtil.make_radial_texture(64, Color(1.0, 0.18, 0.2, 0.9), Color(1.0, 0.05, 0.05, 0.0))
	if drop_from_web:
		_web_target_y = global_position.y
		global_position.y = _web_target_y - web_drop_height
		_web_state = 1
		_web_alpha = 0.85


func _setup_animations() -> void:
	var sf := SpriteFrames.new()
	sf.add_animation("walk")
	sf.set_animation_speed("walk", 8.0)
	sf.set_animation_loop("walk", true)
	sf.add_frame("walk", TEX_WALK_0)
	sf.add_frame("walk", TEX_WALK_1)
	sf.add_frame("walk", TEX_WALK_2)
	sf.add_frame("walk", TEX_WALK_3)

	sf.add_animation("attack")
	sf.set_animation_speed("attack", 11.0)
	sf.set_animation_loop("attack", false)
	sf.add_frame("attack", TEX_ATK_0)
	sf.add_frame("attack", TEX_ATK_1)
	sf.add_frame("attack", TEX_ATK_2)
	sf.add_frame("attack", TEX_ATK_3)
	sf.add_frame("attack", TEX_ATK_4)

	anim_sprite.sprite_frames = sf
	anim_sprite.play("walk")


func _process(delta: float) -> void:
	var offsets := ATTACK_EYES if anim_sprite.animation == &"attack" else WALK_EYES
	var cue := 1.0 if _attacking and anim_sprite.frame <= 1 else 0.0
	if not _attacking and _web_state == 0 and _attack_cd > 0.0 and _attack_cd < 0.16:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player and absf(player.global_position.x - global_position.x) < 90.0 and absf(player.global_position.y - global_position.y) < 34.0:
			cue = 1.0 - _attack_cd / 0.16
	_eye_glow.update_eyes(delta, offsets[anim_sprite.frame], anim_sprite.flip_h, cue)
	eye_light.position = to_local(_eye_glow.global_position)
	eye_light.energy = 0.6 + 0.35 * cue


func _physics_process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		anim_sprite.modulate = Color(2.5, 2.5, 2.5, 1.0)
	else:
		anim_sprite.modulate = Color.WHITE

	if _attack_cd > 0.0:
		_attack_cd -= delta

	var player := get_tree().get_first_node_in_group("player") as Node2D

	if _web_state == 1:
		# Hanging on white web string until player approaches
		if player and absf(player.global_position.x - global_position.x) < drop_trigger_distance:
			_web_state = 2
			velocity = Vector2.ZERO
		queue_redraw()
		return
	elif _web_state == 2:
		# Descend rapidly along the white web string onto the cliff
		velocity.x = 0.0
		velocity.y = move_toward(velocity.y, 260.0, 950.0 * delta)
		global_position.y += velocity.y * delta
		if global_position.y >= _web_target_y:
			global_position.y = _web_target_y
			velocity.y = 0.0
			_web_state = 0
			VFXUtil.spawn_burst(get_parent(), global_position, Color(0.92, 0.95, 1.0), 8, 65.0)
		queue_redraw()
		_check_player_touch(player)
		return

	if _web_alpha > 0.0:
		_web_alpha = maxf(0.0, _web_alpha - delta * 2.2)
		queue_redraw()

	if not is_on_floor():
		velocity.y = minf(480.0, velocity.y + 900.0 * delta)

	if _hit_stun > 0.0:
		_hit_stun -= delta
		velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
	elif _recovery > 0.0:
		_recovery = maxf(0.0, _recovery - delta)
		velocity.x = move_toward(velocity.x, 0.0, 460.0 * delta)
	elif _attacking:
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_end_lunge(false)
	else:
		# Check for leap attack if player is close on the same ledge
		if player and _attack_cd <= 0.0:
			var dx := player.global_position.x - global_position.x
			var dy := absf(player.global_position.y - global_position.y)
			if absf(dx) < 90.0 and dy < 34.0:
				_start_attack(1 if dx >= 0.0 else -1)
		if not _attacking:
			velocity.x = _dir * patrol_speed
			if anim_sprite.animation != "walk":
				anim_sprite.play("walk")

	# Sweep the spider body against the player only during a committed leap.
	var can_hit: bool = _attacking and player != null and not player.get("is_dashing")
	set_collision_mask_value(2, can_hit)
	move_and_slide()
	if can_hit:
		for i in get_slide_collision_count():
			if get_slide_collision(i).get_collider() == player:
				player.take_damage(1, Vector2(_dir * 190.0, -145.0))
				_end_lunge(true)
				break


	# Keep spider roaming cleanly within its platform bounds
	if global_position.x <= patrol_min_x:
		global_position.x = patrol_min_x
		_dir = 1
	elif global_position.x >= patrol_max_x:
		global_position.x = patrol_max_x
		_dir = -1
	elif is_on_wall() and _hit_stun <= 0.0 and _recovery <= 0.0:
		_dir *= -1

	anim_sprite.flip_h = _dir < 0

	_check_player_touch(player)


func _end_lunge(hit: bool) -> void:
	_attacking = false
	set_collision_mask_value(2, false)
	_recovery = 0.27
	velocity.x = -_dir * 82.0 if hit else 0.0
	if hit:
		velocity.y = -68.0
		_dir *= -1
	anim_sprite.play("walk")


func _start_attack(dir_to_player: int) -> void:
	_dir = dir_to_player
	_attacking = true
	_attack_timer = 0.45
	_attack_cd = 1.55
	velocity.x = _dir * 135.0
	velocity.y = -115.0
	anim_sprite.play("attack")
	anim_sprite.frame = 0


func _check_player_touch(player: Node2D) -> void:
	if _attacking or _recovery > 0.0:
		return
	if player and global_position.distance_to(player.global_position) < 20.0:
		if player.has_method("take_damage"):
			var kb := Vector2((1 if player.global_position.x >= global_position.x else -1) * 190.0, -145.0)
			player.take_damage(1, kb)


func take_damage(amount: int, knockback: Vector2 = Vector2.ZERO) -> void:
	if _web_state != 0:
		_web_state = 0
	hp -= amount
	_flash_timer = 0.14
	_hit_stun = 0.22
	_attacking = false
	set_collision_mask_value(2, false)
	velocity = knockback
	if hp <= 0:
		GameState.restore_energy(15.0)
		VFXUtil.spawn_burst(get_parent(), global_position, Color(0.85, 0.15, 0.22), 16, 125.0)
		queue_free()


func _draw() -> void:
	if _web_alpha > 0.01:
		var web_col := Color(0.95, 0.97, 1.0, _web_alpha)
		draw_line(Vector2(0.0, -16.0), Vector2(0.0, -420.0), web_col, 1.3, true)
