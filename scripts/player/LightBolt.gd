extends Area2D

const TEX_CAST_0 := preload("res://assets/sprites/player/beam_blast/cast_0.png")
const TEX_CAST_1 := preload("res://assets/sprites/player/beam_blast/cast_1.png")
const TEX_CAST_2 := preload("res://assets/sprites/player/beam_blast/cast_2.png")
const TEX_CAST_3 := preload("res://assets/sprites/player/beam_blast/cast_3.png")
const TEX_LOOP_0 := preload("res://assets/sprites/player/beam_blast/loop_0.png")
const TEX_LOOP_1 := preload("res://assets/sprites/player/beam_blast/loop_1.png")
const TEX_LOOP_2 := preload("res://assets/sprites/player/beam_blast/loop_2.png")
const TEX_LOOP_3 := preload("res://assets/sprites/player/beam_blast/loop_3.png")
const TEX_IMPACT_0 := preload("res://assets/sprites/player/beam_blast/impact_0.png")
const TEX_IMPACT_1 := preload("res://assets/sprites/player/beam_blast/impact_1.png")
const TEX_IMPACT_2 := preload("res://assets/sprites/player/beam_blast/impact_2.png")
const TEX_IMPACT_3 := preload("res://assets/sprites/player/beam_blast/impact_3.png")

var is_soul_beam := false
var _spent := false

@export var speed: float = 460.0
@export var damage: int = 2
@export var lifetime: float = 1.2

var velocity_dir: Vector2 = Vector2.RIGHT
var _elapsed: float = 0.0
var _facing_left: bool = false

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	velocity_dir = velocity_dir.normalized() if velocity_dir.length_squared() > 0.0 else Vector2.RIGHT
	_facing_left = velocity_dir.x < -0.05

	_build_sprite_frames()
	anim.flip_h = _facing_left
	anim.rotation = atan2(-velocity_dir.y, -velocity_dir.x) if _facing_left else velocity_dir.angle()
	anim.offset = Vector2(12.0 if _facing_left else -12.0, 0.0)
	anim.modulate = Color(1.0, 0.94, 0.68, 1.0)
	anim.animation_finished.connect(_on_anim_finished)
	anim.play("cast")

	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	var light := get_node_or_null("PointLight2D") as PointLight2D
	if light and light.texture == null:
		light.texture = VFXUtil.make_radial_texture(72, Color(1.0, 0.94, 0.62, 0.9), Color(1.0, 0.88, 0.35, 0.0))


func _build_sprite_frames() -> void:
	var sf := SpriteFrames.new()

	sf.add_animation("cast")
	sf.set_animation_speed("cast", 20.0)
	sf.set_animation_loop("cast", false)
	for tex: Texture2D in [TEX_CAST_0, TEX_CAST_1, TEX_CAST_2, TEX_CAST_3]:
		sf.add_frame("cast", tex)

	sf.add_animation("loop")
	sf.set_animation_speed("loop", 14.0)
	sf.set_animation_loop("loop", true)
	for tex: Texture2D in [TEX_LOOP_0, TEX_LOOP_1, TEX_LOOP_2, TEX_LOOP_3]:
		sf.add_frame("loop", tex)

	sf.add_animation("impact")
	sf.set_animation_speed("impact", 16.0)
	sf.set_animation_loop("impact", false)
	for tex: Texture2D in [TEX_IMPACT_0, TEX_IMPACT_1, TEX_IMPACT_2, TEX_IMPACT_3]:
		sf.add_frame("impact", tex)

	anim.sprite_frames = sf
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var blast_mat := CanvasItemMaterial.new()
	blast_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	blast_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	anim.material = blast_mat


func _physics_process(delta: float) -> void:
	if _spent:
		return
	position += velocity_dir * speed * delta
	_elapsed += delta
	if _elapsed >= lifetime:
		_impact()


func _on_anim_finished() -> void:
	if anim.animation == &"cast" and not _spent:
		anim.play("loop")
	elif anim.animation == &"impact":
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _spent:
		return
	if is_soul_beam and body.has_method("receive_soul_beam"):
		body.receive_soul_beam()
		SoundFX.play_hit()
	elif body.has_method("take_damage"):
		body.take_damage(damage, velocity_dir.normalized() * 140.0 + Vector2(0, -55.0))
		SoundFX.play_hit()
	_impact()


func _on_area_entered(area: Area2D) -> void:
	if _spent:
		return
	if area.is_in_group("enemy_projectile"):
		area.queue_free()
		_impact()


func _impact() -> void:
	if _spent:
		return
	_spent = true
	collision_shape.set_deferred("disabled", true)
	set_deferred("monitoring", false)
	anim.offset = Vector2.ZERO
	anim.play("impact")
	var light := get_node_or_null("PointLight2D") as PointLight2D
	if light:
		var tw := create_tween()
		tw.tween_property(light, "energy", 0.0, 0.22)
