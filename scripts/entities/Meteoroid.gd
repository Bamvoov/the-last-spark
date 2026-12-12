extends Area2D

const SHEET_TEX := preload("res://Meteor Sprite Sheet.png")

const REGIONS := {
	"fall_diag_left": Rect2(7, 27, 125, 128),
	"fall_down": Rect2(173, 6, 73, 170),
	"fall_diag_right": Rect2(286, 27, 126, 128),
	"impact_1": Rect2(424, 80, 129, 96),
	"impact_2": Rect2(571, 75, 115, 101),
}

@export var floor_y: float = 308.0
@export var damage: int = 1
@export var speed: float = 285.0
@export var intense: bool = false

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var light: PointLight2D = $PointLight2D

var direction_mode: String = "down" # "diag_left", "down", "diag_right"
var velocity: Vector2 = Vector2(0.0, 285.0)
var _impacted: bool = false
var _landing_pos: Vector2 = Vector2.ZERO
var _trail: CPUParticles2D
var _t: float = 0.0


func _ready() -> void:
	add_to_group("enemy_projectile")
	body_entered.connect(_on_body_entered)
	anim.animation_finished.connect(_on_anim_finished)
	_build_sprite_frames()

	light.texture = VFXUtil.make_radial_texture(96, Color(0.88, 0.38, 1.0, 0.95), Color(0.55, 0.1, 0.9, 0.0))

	# Match velocity vector & sprite animation without distorting pixel art via rotation
	anim.rotation = 0.0
	match direction_mode:
		"diag_left":
			velocity = Vector2(-0.62, 1.0).normalized() * speed
			anim.offset = Vector2(20.0, -22.0)
			anim.play("fall_diag_left")
		"diag_right":
			velocity = Vector2(0.62, 1.0).normalized() * speed
			anim.offset = Vector2(-20.0, -22.0)
			anim.play("fall_diag_right")
		_:
			velocity = Vector2(0.0, speed)
			anim.offset = Vector2(0.0, -34.0)
			anim.play("fall_down")

	# Compute exact predicted ground landing X
	var dy := maxf(1.0, floor_y - global_position.y)
	var dx := dy * (velocity.x / velocity.y)
	_landing_pos = Vector2(global_position.x + dx, floor_y)

	_spawn_trail()


func _build_sprite_frames() -> void:
	var sf := SpriteFrames.new()
	for anim_name in ["fall_diag_left", "fall_down", "fall_diag_right"]:
		sf.add_animation(anim_name)
		sf.set_animation_speed(anim_name, 8.0)
		sf.set_animation_loop(anim_name, true)
		sf.add_frame(anim_name, _make_atlas(REGIONS[anim_name]))

	sf.add_animation("impact")
	sf.set_animation_speed("impact", 13.0)
	sf.set_animation_loop("impact", false)
	sf.add_frame("impact", _make_atlas(REGIONS["impact_1"]))
	sf.add_frame("impact", _make_atlas(REGIONS["impact_2"]))

	anim.sprite_frames = sf
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	anim.material = unshaded


func _make_atlas(region: Rect2) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = SHEET_TEX
	at.region = region
	at.filter_clip = true
	return at


func _spawn_trail() -> void:
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_trail = CPUParticles2D.new()
	_trail.amount = 14
	_trail.lifetime = 0.38
	_trail.local_coords = false
	_trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_trail.emission_sphere_radius = 4.0
	_trail.direction = -velocity.normalized()
	_trail.spread = 20.0
	_trail.initial_velocity_min = 24.0
	_trail.initial_velocity_max = 60.0
	_trail.gravity = Vector2.ZERO
	_trail.scale_amount_min = 1.6
	_trail.scale_amount_max = 3.2
	_trail.color = Color(0.92, 0.35, 1.0, 0.9)
	_trail.material = unshaded
	add_child(_trail)


func _physics_process(delta: float) -> void:
	_t += delta
	if _impacted:
		return
	position += velocity * delta
	queue_redraw()
	if position.y >= floor_y - 6.0:
		position = Vector2(_landing_pos.x, floor_y)
		_impact(true)


func _draw() -> void:
	if _impacted:
		return
	# Subtle pulsing purple trajectory line & ground warning reticle
	var to_land := _landing_pos - global_position
	var pulse_rate := 22.0 if intense else 14.0
	var pulse := (0.65 if intense else 0.45) + 0.35 * sin(_t * pulse_rate)
	var line_col := Color(1.0, 0.48, 1.0, 0.36 * pulse) if intense else Color(0.85, 0.35, 1.0, 0.24 * pulse)
	var fill_col := Color(1.0, 0.42, 1.0, 0.50 * pulse) if intense else Color(0.88, 0.35, 1.0, 0.35 * pulse)
	var ring_col := Color(1.0, 0.72, 1.0, 0.85 * pulse) if intense else Color(1.0, 0.55, 1.0, 0.65 * pulse)
	draw_line(Vector2.ZERO, to_land, line_col, 1.8 if intense else 1.4, true)
	draw_circle(to_land, (9.5 if intense else 8.0) + sin(_t * pulse_rate) * 2.2, fill_col)
	draw_arc(to_land, 12.5 if intense else 11.0, 0.0, TAU, 16, ring_col, 1.8 if intense else 1.5, true)


func _on_body_entered(body: Node2D) -> void:
	if _impacted:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		var kb := Vector2((-1 if velocity.x < 0.0 else 1) * 160.0, -140.0)
		body.take_damage(damage, kb)
		_impact(false)


func _impact(on_ground: bool) -> void:
	if _impacted:
		return
	_impacted = true
	set_deferred("monitoring", false)
	if _trail:
		_trail.emitting = false
	queue_redraw()
	SoundFX.play_hit()
	if on_ground:
		var player := get_tree().get_first_node_in_group("player")
		if player and player.has_method("shake_camera"):
			player.shake_camera(5.2 if intense else 3.0)
	if get_parent():
		VFXUtil.spawn_burst(get_parent(), global_position, Color(0.95, 0.42, 1.0) if intense else Color(0.9, 0.32, 1.0), 24 if intense else 14, 165.0 if intense else 120.0)
	anim.offset = Vector2(0.0, -44.0)
	anim.play("impact")
	var tw := create_tween()
	tw.tween_property(light, "energy", 0.0, 0.2)


func _on_anim_finished() -> void:
	if anim.animation == "impact":
		queue_free()
