extends "res://scripts/levels/LevelBase.gd"

const VineBarrier := preload("res://scripts/levels/VineBarrier.gd")
const SwordInRockScene := preload("res://sword animation/SwordInRock.tscn")
const SpiderEnemyScene := preload("res://scenes/entities/SpiderEnemy.tscn")
const BossSpiderScene := preload("res://scenes/entities/BossSpider.tscn")
const MOUNTAIN_TEX := preload("res://assets/sprites/props/mountain_level1.png")
const GREYSCALE_SHADER := preload("res://shaders/greyscale.gdshader")

var _first_spider: CharacterBody2D
var _climb_hint_x: float
var _passage_gate: StaticBody2D
var _bg_mod: CanvasModulate
var _level_mod: CanvasModulate
var _forest_mat: ShaderMaterial
var _light_restored: bool = false
var _forest_music: AudioStreamPlayer


func _ready() -> void:
	super._ready()
	_setup_forest_music()
	if player:
		player.set_camera_limits(0, -300, 2200, level_height)
	for child in get_children():
		if child is CanvasModulate:
			_level_mod = child
			break
	GameState.shard_collected.connect(_on_shard_collected)


func _setup_forest_music() -> void:
	var stream := load("res://assets/audio/forest_theme.mp3") as AudioStreamMP3
	if not stream:
		return
	stream.loop = true
	_forest_music = AudioStreamPlayer.new()
	_forest_music.stream = stream
	_forest_music.volume_db = -18.0
	add_child(_forest_music)
	_forest_music.play()
	create_tween().tween_property(_forest_music, "volume_db", -5.0, 1.0).set_trans(Tween.TRANS_SINE)


func _exit_tree() -> void:
	if _forest_music:
		_forest_music.stop()
		_forest_music.stream = null


func _setup_parallax() -> void:
	# Split Forest scene stage 1 final.png (2880x1440 @ 0.25x = 720x360):
	# Sky/trees scroll at 0.45x parallax; grass/ground is locked 1:1 with the mountain & player.
	var forest_tex: Texture2D = load("res://Forest scene stage 1 final.png")
	_forest_mat = ShaderMaterial.new()
	_forest_mat.shader = GREYSCALE_SHADER
	_forest_mat.set_shader_parameter("desaturation", 1.0)

	var pbg := ParallaxBackground.new()
	pbg.name = "ParallaxBackground"
	add_child(pbg)

	_bg_mod = CanvasModulate.new()
	_bg_mod.color = Color(0.08, 0.08, 0.11, 1.0)
	pbg.add_child(_bg_mod)

	var sky_layer := ParallaxLayer.new()
	sky_layer.motion_scale = Vector2(0.45, 0.0)
	sky_layer.motion_mirroring = Vector2(720.0, 0.0)
	pbg.add_child(sky_layer)

	# Dark backdrop so the default grey viewport clear color never shows below sky_spr
	var sky_fill := ColorRect.new()
	sky_fill.color = Color(0.06, 0.06, 0.08, 1.0)
	sky_fill.position = Vector2(0, 290)
	sky_fill.size = Vector2(720, 120)
	sky_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_layer.add_child(sky_fill)

	var sky_spr := Sprite2D.new()
	sky_spr.texture = forest_tex
	sky_spr.centered = false
	sky_spr.region_enabled = true
	sky_spr.region_rect = Rect2(0, 0, 2880, 1218)
	sky_spr.scale = Vector2(0.25, 0.25)
	sky_spr.material = _forest_mat
	sky_layer.add_child(sky_spr)

	var ground_layer := ParallaxLayer.new()
	ground_layer.motion_scale = Vector2(1.0, 1.0)
	ground_layer.motion_mirroring = Vector2(720.0, 0.0)
	pbg.add_child(ground_layer)
	var ground_spr := Sprite2D.new()
	ground_spr.texture = forest_tex
	ground_spr.centered = false
	ground_spr.region_enabled = true
	ground_spr.region_rect = Rect2(0, 1218, 2880, 222)
	ground_spr.position = Vector2(0, 304.5)
	ground_spr.scale = Vector2(0.25, 0.25)
	ground_spr.material = _forest_mat
	ground_layer.add_child(ground_spr)


func _build_level() -> void:
	level_index = 1
	level_width = 3440
	level_height = 360

	# Boundary walls and solid ground aligned with the grass turf in Forest scene stage 1 final.png
	add_solid_block(-32, -320, 32, 720, null, null)
	add_solid_block(level_width, -320, 32, 720, null, null)
	add_solid_block(0, 308, level_width, 64, null, null)

	# Huge cliff planted firmly into the ground (y=314) so it stays locked to the land
	_build_mountain(Vector2(1060.0, 314.0), 2.4)

	# Spiders and 2 Sun Shards along the forest floor
	_first_spider = _add_spider(Vector2(450, 306), 350.0, 560.0)
	add_shard(Vector2(660, 274))

	var boss_spider := BossSpiderScene.instantiate()
	boss_spider.position = Vector2(1560, 308)
	boss_spider.trigger_x = 1340.0
	boss_spider.arena_min_x = 1320.0
	boss_spider.arena_max_x = 1800.0
	boss_spider.floor_y = 308.0
	add_child(boss_spider)

	_passage_gate = add_solid_block(2200, -320, 32, 720, null, null)
	_add_right_exit_glow()
	var ex := LevelExitScene.instantiate()
	ex.invisible_portal = true
	ex.portal_height = 680.0
	ex.requires_boss = true
	ex.position = Vector2(3400, 120)
	add_child(ex)

	spawn_player(Vector2(72, 296))
	player.set_sprite_scale(2.0)
	player.sword_locked = not GameState.has_light_sword


func _add_spider(pos: Vector2, min_x: float, max_x: float, from_web: bool = false) -> CharacterBody2D:
	var sp := SpiderEnemyScene.instantiate()
	sp.position = pos
	sp.patrol_min_x = min_x
	sp.patrol_max_x = max_x
	sp.drop_from_web = from_web
	add_child(sp)
	return sp


func _physics_process(_delta: float) -> void:
	if player.global_position.x >= _climb_hint_x:
		$HUD.show_hint("Press Space or W again in midair to double jump")
		set_physics_process(false)
	elif is_instance_valid(_first_spider) and _first_spider.global_position.x - player.global_position.x <= 270.0:
		$HUD.show_hint("Press Space or W to jump over the spider")
		_first_spider = null


func _build_mountain(base_center: Vector2, s: float) -> void:
	var mw := MOUNTAIN_TEX.get_width() * s
	var mh := MOUNTAIN_TEX.get_height() * s
	var top_left := Vector2(base_center.x - mw * 0.5, base_center.y - mh)

	_climb_hint_x = top_left.x - 120.0

	var m_spr := Sprite2D.new()
	m_spr.name = "Mountain"
	m_spr.texture = MOUNTAIN_TEX
	m_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	m_spr.centered = false
	m_spr.position = top_left
	m_spr.scale = Vector2(s, s)
	m_spr.modulate = Color(0.76, 0.72, 0.88, 1.0)
	if _forest_mat:
		m_spr.material = _forest_mat
	m_spr.z_index = -1
	world_node.add_child(m_spr)

	# Soft violet forest mist & grass tufts blending the mountain base into the ground
	var mist_grad := Gradient.new()
	mist_grad.colors = PackedColorArray([
		Color(0.38, 0.30, 0.56, 0.0),
		Color(0.38, 0.30, 0.56, 0.42),
		Color(0.18, 0.16, 0.28, 0.0),
	])
	mist_grad.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	var mist_tex := GradientTexture2D.new()
	mist_tex.width = 16
	mist_tex.height = 64
	mist_tex.gradient = mist_grad
	mist_tex.fill = GradientTexture2D.FILL_LINEAR
	mist_tex.fill_from = Vector2(0.5, 0.0)
	mist_tex.fill_to = Vector2(0.5, 1.0)

	var base_mist := TextureRect.new()
	base_mist.texture = mist_tex
	base_mist.position = Vector2(top_left.x - 24.0, base_center.y - 68.0)
	base_mist.size = Vector2(mw + 48.0, 82.0)
	base_mist.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _forest_mat:
		base_mist.material = _forest_mat
	base_mist.z_index = 0
	world_node.add_child(base_mist)

	# Each segment follows the front edge of a shelf in mountain_level1.png,
	# in texture pixels. Keep one continuous surface across each broad shelf.
	var shelves: Array[Vector4] = [
		Vector4(0, 189, 115, 191),   # Base shelf
		Vector4(10, 154, 29, 155),   # Small shelf on the left face
		Vector4(50, 155, 77, 152),   # Step below the first spider
		Vector4(80, 136, 161, 133),  # Lower-right spider shelf
		Vector4(94, 114, 109, 111),  # Lower diagonal step
		Vector4(86, 106, 100, 104),  # Upper diagonal step
		Vector4(24, 88, 86, 94),    # Mid-left shelf
		Vector4(34, 59, 54, 60),    # Left spur
		Vector4(74, 67, 94, 64),    # Step below the upper-right shelf
		Vector4(90, 52, 133, 45),   # Upper-right spider shelf
		Vector4(44, 38, 63, 39),    # Small shelf below the summit
		Vector4(53, 9, 117, 8),     # Summit
	]
	var summit: Vector4 = shelves.back()
	var extra_steps: Array[Vector4] = [
		Vector4(27, 173, 57, 173),
		Vector4(74, 172, 103, 172),
		Vector4(59, 120, 85, 120),
		Vector4(48, 76, 72, 76),
		Vector4(66, 28, 100, 28),
	]
	# Draw the extended spurs and new steps from the same edges used for physics.
	for step in [shelves[1], shelves[7], shelves[10]]:
		_add_rock_step(m_spr, step)
	for step in extra_steps:
		_add_rock_step(m_spr, step)
	shelves.append_array(extra_steps)

	var terrain := StaticBody2D.new()
	terrain.name = "MountainShelves"
	terrain.collision_layer = 1
	terrain.collision_mask = 0
	terrain.position = top_left
	world_node.add_child(terrain)
	for shelf in shelves:
		var left := Vector2(shelf.x, shelf.y) * s
		var right := Vector2(shelf.z, shelf.w) * s
		var edge := right - left
		var platform := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		const THICKNESS := 8.0
		rect.size = Vector2(edge.length(), THICKNESS)
		platform.shape = rect
		platform.one_way_collision = true
		platform.rotation = edge.angle()
		platform.position = (left + right) * 0.5 + Vector2.DOWN.rotated(platform.rotation) * THICKNESS * 0.5
		terrain.add_child(platform)

	# Leave room for the spider's body at both ends of its shelf.
	for idx in [3, 9]:
		var shelf := shelves[idx]
		var center := Vector2((shelf.x + shelf.z) * 0.5, (shelf.y + shelf.w) * 0.5)
		_add_spider(top_left + center * s - Vector2(0, 2),
			top_left.x + shelf.x * s + 14.0, top_left.x + shelf.z * s - 14.0, true)

	const SWORD_X := 85.0
	var sword_y := lerpf(summit.y, summit.w, inverse_lerp(summit.x, summit.z, SWORD_X))
	var sword := SwordInRockScene.instantiate()
	sword.position = top_left + Vector2(SWORD_X, sword_y) * s
	add_child(sword)

	var vines := VineBarrier.new()
	vines.name = "VineBarrier"
	vines.position = Vector2(top_left.x + mw + 22.0, 308.0)
	world_node.add_child(vines)



func _add_rock_step(mountain: Sprite2D, edge: Vector4) -> void:
	# Reuse the lip and shaded underside of the lower spider shelf.
	var lip := Sprite2D.new()
	lip.texture = MOUNTAIN_TEX
	lip.region_enabled = true
	lip.region_rect = Rect2(99, 132, 28, 10)
	lip.centered = false
	lip.offset = Vector2(0, -3)
	var span := Vector2(edge.z - edge.x, edge.w - edge.y)
	lip.position = Vector2(edge.x, edge.y)
	lip.rotation = span.angle()
	lip.scale.x = span.length() / lip.region_rect.size.x
	lip.use_parent_material = true
	mountain.add_child(lip)


func _add_right_exit_glow() -> void:
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(0.95, 0.98, 1.0, 0.4),
		Color(1.0, 1.0, 1.0, 0.95),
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
	edge_glow.position = Vector2(3180.0, -320.0)
	edge_glow.size = Vector2(260.0, 720.0)
	edge_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge_glow.material = unshaded
	edge_glow.z_index = 2
	add_child(edge_glow)

	var exit_light := PointLight2D.new()
	exit_light.position = Vector2(3380.0, 220.0)
	exit_light.texture = VFXUtil.make_radial_texture(256, Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.0))
	exit_light.texture_scale = 2.0
	exit_light.energy = 1.4
	add_child(exit_light)

	var motes := CPUParticles2D.new()
	motes.position = Vector2(3360.0, 160.0)
	motes.amount = 18
	motes.lifetime = 2.0
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(55.0, 180.0)
	motes.direction = Vector2.LEFT
	motes.spread = 25.0
	motes.initial_velocity_min = 10.0
	motes.initial_velocity_max = 26.0
	motes.gravity = Vector2(0, -10)
	motes.scale_amount_min = 1.4
	motes.scale_amount_max = 2.8
	motes.color = Color(1.0, 1.0, 1.0, 0.78)
	motes.material = unshaded
	motes.z_index = 2
	add_child(motes)


func _on_shard_collected(level_shards: int, required_shards: int, _total_shards: int) -> void:
	if _light_restored or level_shards < required_shards:
		return
	_light_restored = true
	_play_forest_restore_flash()


func _play_forest_restore_flash() -> void:
	_run_restore_cutscene.call_deferred()


func _run_restore_cutscene() -> void:
	if not player or not is_instance_valid(player):
		_restore_normal_forest()
		return

	player.set_cutscene_locked(true)
	var start_pos := player.global_position
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	SoundFX.play_shard()

	# Phase 1 (0.0s - 1.8s): Blob floats upward with swirling golden particles & camera zoom
	var swirl := CPUParticles2D.new()
	swirl.global_position = start_pos
	swirl.amount = 24
	swirl.lifetime = 1.2
	swirl.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	swirl.emission_sphere_radius = 18.0
	swirl.gravity = Vector2(0, -45)
	swirl.scale_amount_min = 1.8
	swirl.scale_amount_max = 3.8
	swirl.color = Color(1.0, 0.92, 0.4, 0.9)
	add_child(swirl)

	var float_tw := create_tween().set_parallel()
	float_tw.tween_property(player, "global_position:y", start_pos.y - 44.0, 1.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	float_tw.tween_property(swirl, "global_position:y", start_pos.y - 44.0, 1.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if camera:
		float_tw.tween_property(camera, "zoom", Vector2(1.22, 1.22), 1.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await float_tw.finished

	await get_tree().create_timer(0.2).timeout
	swirl.emitting = false

	# Phase 2 (1.85s - 2.65s): Blob flash & radiant burst
	SoundFX.play_victory()
	player.shake_camera(8.5)
	VFXUtil.spawn_burst(self, player.global_position, Color(1.0, 0.96, 0.55), 42, 210.0)

	var flash_layer := CanvasLayer.new()
	flash_layer.layer = 11
	add_child(flash_layer)

	var flash_rect := ColorRect.new()
	flash_rect.color = Color(1.0, 0.98, 0.82, 0.0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_layer.add_child(flash_rect)

	var flash_in := flash_layer.create_tween()
	flash_in.tween_property(flash_rect, "color:a", 0.98, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flash_in.tween_interval(0.18)
	await flash_in.finished

	# Phase 3 (2.25s - 4.0s): Switch to winter scarf sprite, brighten forest, and descend
	player.activate_winter_form()
	_restore_normal_forest()
	var settle_tw := create_tween().set_parallel()
	settle_tw.tween_property(flash_rect, "color:a", 0.0, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	settle_tw.tween_property(player, "global_position:y", start_pos.y, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if camera:
		settle_tw.tween_property(camera, "zoom", Vector2.ONE, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await settle_tw.finished

	flash_layer.queue_free()
	swirl.queue_free()
	player.set_cutscene_locked(false)
	_passage_gate.queue_free()
	player.set_camera_limits(0, -300, level_width, level_height)
	var passage := preload("res://scripts/levels/FrozenPassage.gd").new()
	passage.player = player
	add_child(passage)
	move_child(passage, get_node("HUD").get_index())


func _restore_normal_forest() -> void:
	var tw := create_tween().set_parallel()
	if _forest_mat:
		tw.tween_property(_forest_mat, "shader_parameter/desaturation", 0.0, 1.25).set_trans(Tween.TRANS_SINE)
	if _bg_mod:
		tw.tween_property(_bg_mod, "color", Color(1.0, 1.0, 1.0, 1.0), 1.25).set_trans(Tween.TRANS_SINE)
	if _level_mod:
		tw.tween_property(_level_mod, "color", Color(1.0, 1.0, 1.0, 1.0), 1.25).set_trans(Tween.TRANS_SINE)
