extends "res://scripts/levels/LevelBase.gd"

const CAVE_ART := preload("res://initial-cave.png")
const CAVE_LIGHT := preload("res://shaders/intro_cave_light.gdshader")
const SHARD_POSITION := Vector2(450, 288)
const GOLD := Color(1, 0.78, 0.33)
const FLOOR_Y := 304.0
const FALL_START := Vector2(39, -26)


var _lighting := ShaderMaterial.new()
var _shard: Area2D
var _shard_halo: Sprite2D
var _fade: ColorRect
var _elapsed := 0.0
var _collecting := false
var _merged := false
var _light_surge := 0.0


func _ready() -> void:
	super._ready()
	player.set_camera_limits(-135, -148, level_width, level_height)
	var camera := player.get_node("Camera2D") as Camera2D
	camera.zoom = Vector2(1.8, 1.8)
	camera.position_smoothing_speed = 7.0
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
	var lead := clampf(player.velocity.x * 0.45, -22.0, 22.0)
	camera.position.x = lerpf(camera.position.x, lead, 1.0 - exp(-4.0 * delta))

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


func _setup_parallax() -> void:
	var darkness := Polygon2D.new()
	darkness.polygon = PackedVector2Array([
		Vector2(-600, -500), Vector2(1400, -500), Vector2(1400, 700), Vector2(-600, 700),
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
	player.begin_cave_descent(dungeon_floor)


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

	var shard := Polygon2D.new()
	shard.polygon = PackedVector2Array([Vector2(0, -9), Vector2(6, 6), Vector2(-6, 6)])
	shard.color = GOLD
	shard.material = glow_material
	_shard.add_child(shard)
	var facet := Polygon2D.new()
	facet.polygon = PackedVector2Array([Vector2(0, -7), Vector2(1, 4), Vector2(-4, 4)])
	facet.color = Color(1, 0.93, 0.71)
	facet.material = glow_material
	_shard.add_child(facet)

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

	# Player-controlled exit trigger inside the hazy white right edge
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
	player.begin_cave_collection()
	SoundFX.play_shard()
	var merge := create_tween().set_parallel()
	merge.tween_property(_shard, "global_position", player.global_position, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	merge.tween_property(_shard, "scale", Vector2.ONE * 0.15, 0.24)
	await merge.finished
	_merged = true
	_shard.hide()

	# Float gently and grow to Level 1 blob size, then return control to the player
	player.awaken_from_cave_shard()
	player.shake_camera(5.0)
	var motes := VFXUtil.spawn_burst(self, player.global_position, GOLD, 18, 85.0)
	motes.material = _shard_halo.material
	motes.gravity = Vector2(0, -65)

	var start_y := player.global_position.y
	var float_tw := create_tween().set_parallel()
	float_tw.tween_property(self, "_light_surge", 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	float_tw.tween_property(player, "global_position:y", start_y - 24.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await float_tw.finished

	var settle_tw := create_tween()
	settle_tw.tween_property(player, "global_position:y", start_y, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await settle_tw.finished

	player.set_cutscene_locked(false)
	GameState.show_message("Enter the white light on the right!")
