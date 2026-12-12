extends "res://scripts/levels/LevelBase.gd"

const SwordInRockScene := preload("res://sword animation/SwordInRock.tscn")
const SpiderEnemyScene := preload("res://scenes/entities/SpiderEnemy.tscn")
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
	# 2880x1440 scaled by 0.25 -> 720x360 (exact aspect ratio, seamless 720px mirror)
	add_parallax_layer("res://Forest scene stage 1 final.png", Vector2(0.35, 0.0), Vector2(720.0, 0.0), Vector2(0.25, 0.25))
	var pbg := get_node_or_null("ParallaxBackground")
	if pbg:
		_bg_mod = CanvasModulate.new()
		_bg_mod.color = Color(0.08, 0.08, 0.11, 1.0)
		pbg.add_child(_bg_mod)
		for layer in pbg.get_children():
			for child in layer.get_children():
				if child is Sprite2D:
					_forest_mat = ShaderMaterial.new()
					_forest_mat.shader = GREYSCALE_SHADER
					_forest_mat.set_shader_parameter("desaturation", 1.0)
					child.material = _forest_mat


func _build_level() -> void:
	level_index = 1
	level_width = 2200
	level_height = 360

	# Boundary walls and solid ground aligned with the grass turf in Forest scene stage 1 final.png
	add_solid_block(-32, -320, 32, 720, null, null)
	add_solid_block(level_width, -320, 32, 720, null, null)
	add_solid_block(0, 308, level_width, 64, null, null)

	# Huge cliff in the middle of Level 1 with roomy platforms, spiders & sword at summit
	_build_mountain(Vector2(1060.0, 308.0), 2.4)

	# Spiders, Wisp, and 2 Sun Shards along the forest floor
	_add_spider(Vector2(450, 306), 350.0, 560.0)
	add_shard(Vector2(660, 274))

	add_enemy("wisp", Vector2(1420, 215))
	_add_spider(Vector2(1580, 306), 1460.0, 1700.0)
	add_shard(Vector2(1780, 274))

	add_exit(Vector2(2040, 278), false)

	spawn_player(Vector2(72, 296))
	player.set_sprite_scale(2.0)
	player.sword_locked = not GameState.has_light_sword


func _add_spider(pos: Vector2, min_x: float, max_x: float) -> void:
	var sp := SpiderEnemyScene.instantiate()
	sp.position = pos
	sp.patrol_min_x = min_x
	sp.patrol_max_x = max_x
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
	m_spr.z_index = -1
	world_node.add_child(m_spr)

	# Exact one-way climb ledges matching the visible flat rock surfaces
	var ledges := [
		[0.0, 188.0, 114.0],  # 0: Bottom-left base shelf
		[48.0, 155.0, 32.0],  # 1: Lower-left step
		[84.0, 134.0, 76.0],  # 2: Lower-right ledge
		[22.0, 90.0, 64.0],   # 3: Mid-left ledge
		[70.0, 66.0, 26.0],   # 4: Center rock step
		[88.0, 49.0, 44.0],   # 5: Upper-right ledge
		[54.0, 7.0, 62.0],    # 6: Summit plateau
	]
	for l in ledges:
		add_one_way_platform(top_left.x + l[0] * s, top_left.y + l[1] * s, l[2] * s, null)

	# Roaming spiders on the main cliff platforms
	for idx in [2, 3, 5]:
		var l: Array = ledges[idx]
		var lx0: float = top_left.x + float(l[0]) * s + 14.0
		var lx1: float = top_left.x + (float(l[0]) + float(l[2])) * s - 14.0
		var ly: float = top_left.y + float(l[1]) * s - 2.0
		_add_spider(Vector2((lx0 + lx1) * 0.5, ly), lx0, lx1)

	# Place light_sword_pedestal (SwordInRock) at the summit of the mountain
	var sword := SwordInRockScene.instantiate()
	sword.position = Vector2(top_left.x + 85.0 * s, top_left.y + 7.0 * s)
	add_child(sword)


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

	# Phase 3 (2.25s - 4.0s): Sky & forest brighten to full color as flash fades and blob descends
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
