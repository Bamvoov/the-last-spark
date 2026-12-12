extends "res://scripts/levels/LevelBase.gd"

const VineBarrier := preload("res://scripts/levels/VineBarrier.gd")
const SwordInRockScene := preload("res://sword animation/SwordInRock.tscn")
const SpiderEnemyScene := preload("res://scenes/entities/SpiderEnemy.tscn")
const BossSpiderScene := preload("res://scenes/entities/BossSpider.tscn")
const MOUNTAIN_TEX := preload("res://assets/sprites/props/mountain_level1.png")
const GREYSCALE_SHADER := preload("res://shaders/greyscale.gdshader")

var _bg_mod: CanvasModulate
var _level_mod: CanvasModulate
var _forest_mat: ShaderMaterial
var _light_restored: bool = false


func _ready() -> void:
	super._ready()
	if player:
		player.set_camera_limits(0, -300, level_width, level_height)
	for child in get_children():
		if child is CanvasModulate:
			_level_mod = child
			break
	GameState.shard_collected.connect(_on_shard_collected)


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
	level_width = 2200
	level_height = 360

	# Boundary walls and solid ground aligned with the grass turf in Forest scene stage 1 final.png
	add_solid_block(-32, -320, 32, 720, null, null)
	add_solid_block(level_width, -320, 32, 720, null, null)
	add_solid_block(0, 308, level_width, 64, null, null)

	# Huge cliff planted firmly into the ground (y=314) so it stays locked to the land
	_build_mountain(Vector2(1060.0, 314.0), 2.4)

	# Spiders and 2 Sun Shards along the forest floor
	_add_spider(Vector2(450, 306), 350.0, 560.0)
	add_shard(Vector2(660, 274))

	var boss_spider := BossSpiderScene.instantiate()
	boss_spider.position = Vector2(1560, 308)
	boss_spider.trigger_x = 1340.0
	boss_spider.arena_min_x = 1320.0
	boss_spider.arena_max_x = 1800.0
	boss_spider.floor_y = 308.0
	add_child(boss_spider)

	_add_right_exit_glow()
	var ex := LevelExitScene.instantiate()
	ex.invisible_portal = true
	ex.portal_height = 680.0
	ex.position = Vector2(2160, 120)
	add_child(ex)

	spawn_player(Vector2(72, 296))
	player.set_sprite_scale(2.0)
	player.sword_locked = not GameState.has_light_sword


func _add_spider(pos: Vector2, min_x: float, max_x: float, from_web: bool = false) -> void:
	var sp := SpiderEnemyScene.instantiate()
	sp.position = pos
	sp.patrol_min_x = min_x
	sp.patrol_max_x = max_x
	sp.drop_from_web = from_web
	add_child(sp)


func _build_mountain(base_center: Vector2, s: float) -> void:
	var mw := MOUNTAIN_TEX.get_width() * s
	var mh := MOUNTAIN_TEX.get_height() * s
	var top_left := Vector2(base_center.x - mw * 0.5, base_center.y - mh)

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

	# Generous, evenly-spaced climb ledges (<=48px vertical step) & wide spider platforms
	var ledges := [
		[-12.0, 188.0, 130.0], # 0: Bottom-left base shelf
		[6.0, 170.0, 48.0],    # 1: Left-base rock step
		[44.0, 152.0, 52.0],   # 2: Lower-left step
		[76.0, 134.0, 96.0],   # 3: Lower-right spider platform (wide)
		[72.0, 114.0, 52.0],   # 4: Mid-right diagonal step
		[46.0, 98.0, 52.0],    # 5: Mid-center diagonal step
		[10.0, 86.0, 88.0],    # 6: Mid-left spider platform (wide)
		[56.0, 68.0, 48.0],    # 7: Center rock step
		[22.0, 58.0, 48.0],    # 8: Left-upper rock step
		[78.0, 46.0, 74.0],    # 9: Upper-right spider platform (wide)
		[58.0, 26.0, 46.0],    # 10: Pre-summit step
		[46.0, 7.0, 82.0],     # 11: Summit plateau
	]
	for l in ledges:
		add_one_way_platform(top_left.x + l[0] * s, top_left.y + l[1] * s, l[2] * s, null)

	# Spiders drop on white web strings onto the main cliff platforms
	for idx in [3, 6, 9]:
		var l: Array = ledges[idx]
		var lx0: float = top_left.x + float(l[0]) * s + 14.0
		var lx1: float = top_left.x + (float(l[0]) + float(l[2])) * s - 14.0
		var ly: float = top_left.y + float(l[1]) * s - 2.0
		_add_spider(Vector2((lx0 + lx1) * 0.5, ly), lx0, lx1, true)

	# Place light_sword_pedestal (SwordInRock) at the summit of the mountain
	var sword := SwordInRockScene.instantiate()
	sword.position = Vector2(top_left.x + 85.0 * s, top_left.y + 7.0 * s)
	add_child(sword)

	if not GameState.has_light_sword:
		var vines := VineBarrier.new()
		vines.name = "VineBarrier"
		vines.position = Vector2(top_left.x + mw + 22.0, 308.0)
		world_node.add_child(vines)
		sword.extracted.connect(vines.open, CONNECT_ONE_SHOT)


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
	edge_glow.position = Vector2(1940.0, -320.0)
	edge_glow.size = Vector2(260.0, 720.0)
	edge_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge_glow.material = unshaded
	edge_glow.z_index = 2
	add_child(edge_glow)

	var exit_light := PointLight2D.new()
	exit_light.position = Vector2(2140.0, 220.0)
	exit_light.texture = VFXUtil.make_radial_texture(256, Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.0))
	exit_light.texture_scale = 2.0
	exit_light.energy = 1.4
	add_child(exit_light)

	var motes := CPUParticles2D.new()
	motes.position = Vector2(2120.0, 160.0)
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


func _restore_normal_forest() -> void:
	var tw := create_tween().set_parallel()
	if _forest_mat:
		tw.tween_property(_forest_mat, "shader_parameter/desaturation", 0.0, 1.25).set_trans(Tween.TRANS_SINE)
	if _bg_mod:
		tw.tween_property(_bg_mod, "color", Color(1.0, 1.0, 1.0, 1.0), 1.25).set_trans(Tween.TRANS_SINE)
	if _level_mod:
		tw.tween_property(_level_mod, "color", Color(1.0, 1.0, 1.0, 1.0), 1.25).set_trans(Tween.TRANS_SINE)
