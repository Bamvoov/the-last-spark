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
const MountainSound := preload("res://scripts/levels/MountainSound.gd")
var flight_time := 1.30
var landing_position := Vector2.INF
var above_ice := false
var _start: Vector2
var _rush: AudioStreamPlayer2D
var _age := 0.0
@export var intense: bool = false
@export var rotate_to_direction: bool = false

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var light: PointLight2D = $PointLight2D

var _direction := Vector2.DOWN
var _impacted: bool = false
var _landing_pos: Vector2 = Vector2.ZERO
var _trail: CPUParticles2D
var _t: float = 0.0


func _ready() -> void:
	_start = position
	z_index = 3
	add_to_group("enemy_projectile")
	body_entered.connect(_on_body_entered)
	anim.animation_finished.connect(_on_anim_finished)
	_build_sprite_frames()

	light.texture = VFXUtil.make_radial_texture(96, Color(0.88, 0.38, 1.0, 0.95), Color(0.55, 0.1, 0.9, 0.0))

	_landing_pos = landing_position if landing_position.is_finite() else Vector2(_start.x, floor_y)
	_direction = (_landing_pos - _start).normalized()
	if rotate_to_direction:
		anim.offset = Vector2(0.0, -34.0)
		anim.rotation = _direction.angle() - PI * 0.5
		anim.play("fall_down")
	elif _direction.x < -0.01:
		anim.offset = Vector2(20.0, -22.0)
		anim.play("fall_diag_left")
	elif _direction.x > 0.01:
		anim.offset = Vector2(-20.0, -22.0)
		anim.play("fall_diag_right")
	else:
		anim.offset = Vector2(0.0, -34.0)
		anim.play("fall_down")

	_spawn_trail()
	_rush = MountainSound.play(self, MountainSound.RUSH, -10, 0, 1.85 / flight_time)
	_rush.position = Vector2.ZERO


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
	_trail.amount = 24 if intense else 14
	_trail.lifetime = 0.38
	_trail.local_coords = false
	_trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_trail.emission_sphere_radius = 4.0
	_trail.direction = -_direction
	_trail.spread = 20.0
	_trail.initial_velocity_min = 24.0
	_trail.initial_velocity_max = 60.0
	_trail.gravity = Vector2.ZERO
	_trail.scale_amount_min = 1.6
	_trail.scale_amount_max = 3.2
	_trail.color = Color(1.0, 0.67, 0.93, 1.0) if intense else Color(0.92, 0.35, 1.0, 0.9)
	_trail.material = unshaded
	add_child(_trail)


func _physics_process(delta: float) -> void:
	_t += delta
	if _impacted:
		return
	var progress := minf(1.0, _t / flight_time)
	position = _start.lerp(_landing_pos, progress * (0.48 + 0.52 * progress))
	queue_redraw()
	if progress >= 1.0:
		position = Vector2(_landing_pos.x, floor_y)
		_impact(true)


func _draw() -> void:
	if _impacted:
		var fade := 1.0 - _age
		draw_arc(Vector2.ZERO, 8 + 42 * _age, PI, TAU, 24, Color(1, 0.65, 0.88, fade * fade), 2)
		for i in 8:
			var point := Vector2((i - 3.5) * (4 + _age * 5), -_age * (18 + (i % 3) * 14))
			draw_circle(point, 4 + _age * 7, Color(0.19, 0.14, 0.29, fade * 0.45))
		return
	var to_land := _landing_pos - position
	var progress := clampf(_t / flight_time, 0, 1)
	var warning := Color("ff96e7").lerp(Color("fff0b7"), smoothstep(0.65, 1.0, progress)).lerp(Color("fff6d4"), 0.65 if intense else 0.0)
	draw_line(Vector2.ZERO, to_land, Color(warning, 0.38), 1.5)
	draw_circle(to_land, 11, Color(warning, 0.45))
	draw_arc(to_land, 28 - 17 * progress, 0, TAU, 32, warning, 2)
	if above_ice:
		# Mark the flight path across the moving platforms, not only the floor.
		for y in [200.0, 234.0]:
			if position.y < y:
				var point: Vector2 = to_land * ((y - position.y) / to_land.y)
				draw_line(point - Vector2(7, 0), point + Vector2(7, 0), warning, 2)


func _fade_impact(value: float) -> void:
	_age = value
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _impacted:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		var kb := Vector2((-1 if _direction.x < 0.0 else 1) * 160.0, -140.0)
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
	if is_instance_valid(_rush):
		_rush.stop()
	MountainSound.play(get_parent(), MountainSound.STRIKE, -7 if intense else -9, position.x, randf_range(0.87, 1.09))
	light.energy = 2.8
	create_tween().tween_method(_fade_impact, 0.0, 1.0, 0.62).finished.connect(queue_free)
	if on_ground:
		var player := get_tree().get_first_node_in_group("player")
		if player and player.has_method("shake_camera"):
			var nearby := 1.0 - smoothstep(0, 255, absf(player.global_position.x - position.x))
			player.shake_camera(1.2 + nearby * (6.0 if intense else 3.2))
	if get_parent():
		VFXUtil.spawn_burst(get_parent(), global_position, Color(0.95, 0.42, 1.0) if intense else Color(0.9, 0.32, 1.0), 30 if intense else 18, 215.0 if intense else 120.0)
	anim.rotation = 0.0
	anim.offset = Vector2(0.0, -21.0) if on_ground else Vector2.ZERO
	anim.play("impact")
	var tw := create_tween()
	tw.tween_property(light, "energy", 0.0, 0.2)


func _on_anim_finished() -> void:
	if anim.animation == "impact":
		anim.hide()
