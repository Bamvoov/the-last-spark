extends "res://scripts/levels/LevelBase.gd"

const CAVE_ART := preload("res://initial-cave.png")
const EVOLUTION_SHADER := preload("res://shaders/cave_evolution.gdshader")
const CAVE_LIGHT := preload("res://shaders/intro_cave_light.gdshader")
const SHARD_POSITION := Vector2(450, 288)
const GOLD := Color(1, 0.78, 0.33)
const FLOOR_Y := 304.0
const FALL_START := Vector2(-10, -1190)
const METEOR_VELOCITY := Vector2(22, 95)
const METEOR_ZOOM := 3.05
const CAVE_ZOOM := 1.8
const MeteorOpening := preload("res://scripts/levels/CaveMeteor.gd")


var _lighting := ShaderMaterial.new()
var _shard: Area2D
var _shard_halo: Sprite2D
var _fade: ColorRect
var _elapsed := 0.0
var _collecting := false
var _merged := false
var _light_surge := 0.0
var _evolution_zoom := 0.0
var _meteor: Node2D


func _ready() -> void:
	super._ready()
	player.set_camera_limits(-135, -1490, level_width, level_height)
	var camera := player.get_node("Camera2D") as Camera2D
	_update_fall_camera(camera, 0.0)
	camera.force_update_scroll()
	camera.reset_smoothing()

	var transition := CanvasLayer.new()
	transition.layer = 5
	add_child(transition)
	_fade = ColorRect.new()
	_fade.color = Color.TRANSPARENT
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_elapsed += delta
	var camera := player.get_node("Camera2D") as Camera2D
	_update_fall_camera(camera, delta)
	_meteor.update_fall(player.global_position, player.velocity, player.is_cave_meteor_falling())

	var pulse := sin(_elapsed * 3.2)
	var near_shard := 1.0 - smoothstep(40.0, 105.0, player.position.distance_to(_shard.position))
	if not _collecting:
		_shard.position.y = SHARD_POSITION.y + sin(_elapsed * 2.6) * 3.0
		_shard_halo.modulate.a = 0.85 + pulse * 0.12
	var energy: float = player.cave_glow_energy() + pulse * (0.018 + near_shard * 0.015)
	_lighting.set_shader_parameter("spark_position", player.global_position)
	_lighting.set_shader_parameter("spark_energy", energy * 1.2 + _light_surge * 0.42)
	_lighting.set_shader_parameter("spark_radius", 145.0 + _light_surge * 65.0)
	_lighting.set_shader_parameter("shard_position", _shard.global_position)
	_lighting.set_shader_parameter("shard_energy", 0.0 if _merged else (0.43 + pulse * 0.05) * _shard.scale.x)


func _update_fall_camera(camera: Camera2D, delta: float) -> void:
	var sky_amount := 1.0 - smoothstep(-540.0, 95.0, player.position.y)
	camera.zoom = Vector2.ONE * (lerpf(CAVE_ZOOM, METEOR_ZOOM, sky_amount) + _evolution_zoom)
	var falling: bool = player.is_cave_meteor_falling()
	var follow_speed := 24.0 if falling else 7.0
	camera.position_smoothing_speed = lerpf(camera.position_smoothing_speed, follow_speed, 1.0 - exp(-8.0 * delta))
	var lead := clampf(player.velocity.x * 0.45, -22.0, 22.0)
	camera.position.x = lerpf(camera.position.x, lead, 1.0 - exp(-4.0 * delta))
	var fall_speed := clampf(player.velocity.y / 520.0, 0.0, 1.0)
	var vertical_lead := lerpf(19.0, 39.0, fall_speed) if falling else 0.0
	camera.position.y = vertical_lead if delta == 0.0 else lerpf(camera.position.y, vertical_lead, 1.0 - exp(-6.0 * delta))
	if delta == 0.0:
		camera.position_smoothing_speed = follow_speed


func _setup_parallax() -> void:
	var darkness := Polygon2D.new()
	darkness.polygon = PackedVector2Array([
		Vector2(-600, MeteorOpening.SKY_TOP), Vector2(1400, MeteorOpening.SKY_TOP), Vector2(1400, 700), Vector2(-600, 700),
	])
	darkness.color = Color.BLACK
	darkness.z_index = -2
	add_child(darkness)

	# The visible rock and its collision outline share world coordinates.
	var cave := Sprite2D.new()
	cave.texture = CAVE_ART
	cave.centered = false
	cave.scale = Vector2(0.68, 360.0 / CAVE_ART.get_height())
	cave.modulate = Color(0.52, 0.52, 0.58, 1.0)
	_lighting.shader = CAVE_LIGHT
	cave.material = _lighting
	cave.z_index = -1
	add_child(cave)


func _build_level() -> void:
	level_index = 0
	level_width = 800
	level_height = 360

	# Invisible boundary walls and cave floor aligned with initial-cave.png floor
	add_solid_block(-32, -240, 32, 640, null, null)
	add_solid_block(level_width, -240, 32, 640, null, null)
	var dungeon_floor := add_solid_block(0, FLOOR_Y, level_width, 64, null, null)
	_add_left_rock()

	_add_floor_edge()
	_add_story_shard()
	_add_right_exit_glow()

	spawn_player(FALL_START)
	player.begin_cave_descent(dungeon_floor, METEOR_VELOCITY)
	_meteor = MeteorOpening.new()
	add_child(_meteor)
	player.cave_meteor_impacted.connect(_meteor.stop_burning)
	_meteor.update_fall(player.global_position, player.velocity, true)


func _add_left_rock() -> void:
	var rock := StaticBody2D.new()
	rock.name = "LeftRock"
	rock.collision_mask = 0
	var outline := CollisionPolygon2D.new()
	outline.polygon = PackedVector2Array([
		Vector2(0, 95), Vector2(19, 113), Vector2(59, 161), Vector2(75, 181),
		Vector2(105, 197), Vector2(140, 211), Vector2(157, 221), Vector2(177, 249),
		Vector2(193, 277), Vector2(204, 284), Vector2(235, 288), Vector2(246, 292),
		Vector2(249, 306), Vector2(249, 368), Vector2(0, 368),
	])
	rock.add_child(outline)
	world_node.add_child(rock)


func _add_floor_edge() -> void:
	var floor_edge := Line2D.new()
	floor_edge.points = PackedVector2Array([
		Vector2(249, 304), Vector2(320, 304), Vector2(348, 305), Vector2(412, 304),
		Vector2(475, 304), Vector2(612, 304), Vector2(675, 305), Vector2(800, 304),
	])
	floor_edge.width = 1.0
	floor_edge.default_color = Color(0.31, 0.26, 0.23)
	floor_edge.material = _lighting
	add_child(floor_edge)



func _add_story_shard() -> void:
	_shard = Area2D.new()
	_shard.name = "LostShard"
	_shard.position = SHARD_POSITION
	_shard.collision_layer = 0
	_shard.collision_mask = 2
	var shape := CollisionShape2D.new()
	var reach := CircleShape2D.new()
	reach.radius = 13.0
	shape.shape = reach
	_shard.add_child(shape)
	add_child(_shard)
	_shard.body_entered.connect(_on_shard_touched)

	var glow_material := CanvasItemMaterial.new()
	glow_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_shard_halo = Sprite2D.new()
	_shard_halo.texture = VFXUtil.make_radial_texture(48, Color(1, 0.71, 0.25, 0.75), Color(1, 0.52, 0.12, 0.0))
	_shard_halo.material = glow_material
	_shard.add_child(_shard_halo)

	var orb := Polygon2D.new()
	var outline := PackedVector2Array()
	for point in range(20):
		outline.append(Vector2.RIGHT.rotated(TAU * point / 20.0) * 7.0)
	orb.polygon = outline
	orb.color = GOLD
	orb.material = glow_material
	_shard.add_child(orb)

	var highlight := Polygon2D.new()
	highlight.polygon = outline
	highlight.position = Vector2(-1.5, -2.0)
	highlight.scale = Vector2.ONE * 0.48
	highlight.color = Color(1, 0.93, 0.71)
	highlight.material = glow_material
	_shard.add_child(highlight)

	var motes := CPUParticles2D.new()
	motes.amount = 3
	motes.lifetime = 1.2
	motes.direction = Vector2.UP
	motes.spread = 35.0
	motes.initial_velocity_min = 4.0
	motes.initial_velocity_max = 11.0
	motes.gravity = Vector2.ZERO
	motes.color = Color(1, 0.74, 0.24, 0.52)
	motes.material = glow_material
	_shard.add_child(motes)


func _add_right_exit_glow() -> void:
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(0.95, 0.98, 1.0, 0.35),
		Color(1.0, 1.0, 1.0, 0.92),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.52, 1.0])

	var tex := GradientTexture2D.new()
	tex.width = 256
	tex.height = 16
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.0, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)

	var edge_glow := TextureRect.new()
	edge_glow.name = "RightExitGlow"
	edge_glow.texture = tex
	edge_glow.position = Vector2(490.0, -160.0)
	edge_glow.size = Vector2(310.0, 560.0)
	edge_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge_glow.material = unshaded
	edge_glow.z_index = 2
	add_child(edge_glow)

	var exit_light := PointLight2D.new()
	exit_light.position = Vector2(610.0, 240.0)
	exit_light.texture = VFXUtil.make_radial_texture(256, Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.0))
	exit_light.texture_scale = 1.8
	exit_light.energy = 1.4
	add_child(exit_light)

	var motes := CPUParticles2D.new()
	motes.position = Vector2(585.0, 220.0)
	motes.amount = 14
	motes.lifetime = 2.0
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(45.0, 120.0)
	motes.direction = Vector2.LEFT
	motes.spread = 25.0
	motes.initial_velocity_min = 8.0
	motes.initial_velocity_max = 22.0
	motes.gravity = Vector2(0, -10)
	motes.scale_amount_min = 1.2
	motes.scale_amount_max = 2.4
	motes.color = Color(1.0, 1.0, 1.0, 0.72)
	motes.material = unshaded
	motes.z_index = 2
	add_child(motes)

	var exit_area := Area2D.new()
	exit_area.name = "RightExitTrigger"
	exit_area.position = Vector2(615.0, 120.0)
	exit_area.collision_layer = 0
	exit_area.collision_mask = 2
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(90.0, 560.0)
	col.shape = rect
	exit_area.add_child(col)
	add_child(exit_area)
	exit_area.body_entered.connect(_on_right_exit_entered)


var _exiting := false


func _on_right_exit_entered(body: Node2D) -> void:
	if _exiting or not _merged or body != player:
		return
	_exiting = true
	player.set_cutscene_locked(true)
	var tw := create_tween()
	tw.tween_property(_fade, "color", Color(1.0, 1.0, 1.0, 1.0), 0.35).set_trans(Tween.TRANS_SINE)
	await tw.finished
	GameState.advance_level()


func _on_shard_touched(body: Node2D) -> void:
	if _collecting or body != player:
		return
	_collecting = true
	_shard.set_deferred("monitoring", false)
	_collect_shard.call_deferred()


func _collect_shard() -> void:
	var silhouette := ShaderMaterial.new()
	silhouette.shader = EVOLUTION_SHADER
	player.begin_cave_collection(silhouette)
	SoundFX.play_shard()
	var merge := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "_evolution_zoom", 0.42, 0.85)
	merge.tween_property(_shard, "global_position", player.global_position, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	merge.tween_property(_shard, "scale", Vector2.ONE * 0.15, 0.24)
	await merge.finished
	_merged = true
	_shard.hide()
	var motes := VFXUtil.spawn_burst(self, player.global_position, GOLD, 8, 45.0)
	motes.material = _shard_halo.material
	motes.gravity = Vector2(0, -75)
	var pulses := create_tween().set_trans(Tween.TRANS_SINE)
	for hold in [0.08, 0.16, 0.28]:
		pulses.tween_method(_set_evolution_glow.bind(silhouette), 0.25, 1.0, 0.20)
		pulses.tween_callback(player.show_cave_evolution.bind(true))
		pulses.tween_interval(hold)
		pulses.tween_method(_set_evolution_glow.bind(silhouette), 1.0, 0.25, 0.17)
		if hold < 0.28:
			pulses.tween_callback(player.show_cave_evolution.bind(false))
			pulses.tween_interval(0.12)
	await pulses.finished

	_expand_evolution_ring()
	var reveal := create_tween().set_trans(Tween.TRANS_SINE)
	reveal.tween_method(_set_evolution_glow.bind(silhouette), 0.25, 0.0, 0.22)
	reveal.tween_property(self, "_evolution_zoom", 0.0, 0.45)
	await reveal.finished
	player.finish_cave_evolution()
	GameState.show_message("Enter the white light on the right!")


func _set_evolution_glow(amount: float, silhouette: ShaderMaterial) -> void:
	silhouette.set_shader_parameter("silhouette", amount)
	_light_surge = amount * 0.48


func _expand_evolution_ring() -> void:
	var ring := Line2D.new()
	for point in range(32):
		ring.add_point(Vector2.RIGHT.rotated(TAU * point / 32.0) * 12.0)
	ring.closed = true
	ring.width = 1.3
	ring.default_color = GOLD
	ring.antialiased = true
	ring.material = _shard_halo.material
	ring.z_index = 2
	add_child(ring)
	ring.global_position = player.global_position + Vector2.UP * 8.0
	var ripple := ring.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	ripple.tween_property(ring, "scale", Vector2.ONE * 3.6, 0.55)
	ripple.tween_property(ring, "modulate:a", 0.0, 0.55)
	ripple.chain().tween_callback(ring.queue_free)
