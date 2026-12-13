extends "res://scripts/levels/LevelBase.gd"

const TREE_TEX := preload("res://level3-tree.png")
const LUSH_FOREST_TEX := preload("res://Forest scene stage 1 final.png")
const FOREST_SHADER := preload("res://shaders/night_forest.gdshader")
const Sound := preload("res://scripts/levels/MountainSound.gd")
const TREE_ROOT_X := 1480.0
const BossPhase1Scene := preload("res://scenes/entities/BossUmbralEclipse.tscn")
const BossPhase2Scene := preload("res://scenes/entities/NightForestBossPhase2.tscn")
const FinaleScene := preload("res://scripts/levels/TreeFinale.gd")

var _bg_mat: ShaderMaterial
var _bg_mod: CanvasModulate
var _level_mod: CanvasModulate
var _wind_layer: Node2D
var _arena_wall_shape: CollisionShape2D
var _boss_p1: CharacterBody2D
var _boss_p2: CharacterBody2D
var _encounter_started: bool = false
var _wind_t: float = 0.0
var _wind_strength := 1.0
var _awakening_center := Vector2.ZERO
var _awakening_time := -1.0
var _arrival_shadow := 0.0
var _arrival_eyes := 0.0
var _arrival_mist := 0.0
var _arrival_glow := VFXUtil.make_radial_texture(64)
var _gusts: Array[Dictionary] = []
var _leaves: Array[Dictionary] = []
var _greenery_restore: float = 0.0


func _ready() -> void:
	super._ready()
	for child in get_children():
		if child is CanvasModulate:
			_level_mod = child
			break
	if player:
		player.set_camera_limits(0, 0, level_width, level_height)
	_setup_wind_and_leaves()


func _process(delta: float) -> void:
	_bg_mat.set_shader_parameter("arrival_shadow", _arrival_shadow)
	if _bg_mat:
		_greenery_restore = float(_bg_mat.get_shader_parameter("greenery_wave"))
	if _awakening_time >= 0.0:
		_awakening_time += delta
		if _awakening_time > 2.3:
			_awakening_time = -1.0
	_wind_t += delta * _wind_strength
	delta *= _wind_strength
	_bg_mat.set_shader_parameter("mist_time", _wind_t)
	if player:
		_bg_mat.set_shader_parameter("camera_x", player.camera.get_screen_center_position().x)
	if _wind_layer:
		for g in _gusts:
			g.progress += delta * float(g.speed)
			if g.progress > 1.35:
				g.progress = -0.35
				g.y = randf_range(55.0, 265.0)
				g.x = randf_range(60.0, float(level_width) - 240.0)
		for l in _leaves:
			var swirl := sin(_wind_t * float(l.freq) + float(l.phase))
			l.pos.x += (float(l.vx) + swirl * 24.0) * delta
			l.pos.y += (float(l.vy) + cos(_wind_t * float(l.freq) * 1.4 + float(l.phase)) * 26.0) * delta
			l.rot += float(l.spin) * delta
			if l.pos.x > float(level_width) + 30.0:
				l.pos.x = -20.0
				l.pos.y = randf_range(40.0, 290.0)
			elif l.pos.y > 306.0:
				l.pos.y = randf_range(20.0, 140.0)
				l.pos.x = fposmod(float(l.pos.x) - 120.0, float(level_width))
		_wind_layer.queue_redraw()


func _setup_parallax() -> void:
	_bg_mat = ShaderMaterial.new()
	_bg_mat.shader = FOREST_SHADER
	_bg_mat.set_shader_parameter("desaturation", 1.0)
	_bg_mat.set_shader_parameter("lush_forest_tex", LUSH_FOREST_TEX)
	_bg_mat.set_shader_parameter("greenery_wave", 0.0)

	var pbg := ParallaxBackground.new()
	pbg.name = "ParallaxBackground"
	add_child(pbg)

	_bg_mod = CanvasModulate.new()
	_bg_mod.color = Color(0.28, 0.28, 0.34, 1.0)
	pbg.add_child(_bg_mod)

	var bg_layer := ParallaxLayer.new()
	bg_layer.motion_scale = Vector2(1.0, 1.0)
	bg_layer.motion_mirroring = Vector2.ZERO
	pbg.add_child(bg_layer)

	# Cover the edges of the painting when a footstep shakes the camera.
	var backing := ColorRect.new()
	backing.position = Vector2(-48.0, -48.0)
	backing.size = Vector2(1696.0, 456.0)
	backing.color = Color("080710")
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_layer.add_child(backing)

	var forest := Sprite2D.new()
	forest.texture = TREE_TEX
	forest.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	forest.centered = false
	forest.scale = Vector2(1600, 360) / TREE_TEX.get_size()
	forest.material = _bg_mat
	bg_layer.add_child(forest)


func _build_level() -> void:
	level_index = 3
	level_width = 1600
	level_height = 360

	# Boundary walls and ground aligned with the grass line in level3-tree.png (y = 308)
	add_solid_block(-32, -160, 32, 560, null, null)
	add_solid_block(level_width, -160, 32, 560, null, null)
	add_solid_block(0, 308, level_width, 64, null, null)

	var arena_wall := add_solid_block(912, -160, 28, 560, null, null)
	_arena_wall_shape = arena_wall.get_child(0) as CollisionShape2D
	_arena_wall_shape.disabled = true

	spawn_player(Vector2(72, 296))
	player.set_sprite_scale(2.0)
	GameState.has_light_sword = true
	GameState.has_light_strike = true
	GameState.has_winter_form = true
	GameState.has_soul_beam = true
	if GameState.player_evolution == GameState.PlayerEvolution.BASE:
		GameState.player_evolution = GameState.PlayerEvolution.HALO

	_boss_p1 = BossPhase1Scene.instantiate()
	_boss_p1.player = player
	_boss_p1.left = 940.0
	_boss_p1.entrance_stop_x = 1100.0
	_boss_p1.entrance_footstep.connect(_scatter_leaves)
	_boss_p1.entrance_revealed.connect(_on_entrance_revealed, CONNECT_ONE_SHOT)
	_boss_p1.entrance_finished.connect(_on_phase1_entrance_finished, CONNECT_ONE_SHOT)
	_boss_p1.awakening_started.connect(_awaken_darkness, CONNECT_ONE_SHOT)
	_boss_p1.phase2_triggered.connect(_on_phase2_triggered, CONNECT_ONE_SHOT)
	add_child(_boss_p1)

	_boss_p2 = BossPhase2Scene.instantiate()
	_boss_p2.position = Vector2(1410.0, 308.0)
	_boss_p2.arena_min_x = 940.0
	_boss_p2.arena_max_x = 1530.0
	_boss_p2.trigger_x = 99999.0
	_boss_p2.floor_y = 308.0
	_boss_p2.wait_for_phase1 = true
	_boss_p2.invincible_last_stand = true
	_boss_p2.max_hp = 100
	_boss_p2.hud_max_hp = 100
	_boss_p2.last_stand_triggered.connect(_on_last_stand_cutscene, CONNECT_ONE_SHOT)
	_boss_p2.defeated.connect(_on_boss_defeated, CONNECT_ONE_SHOT)
	add_child(_boss_p2)


func _physics_process(_delta: float) -> void:
	if not _encounter_started and player and player.global_position.x >= TREE_ROOT_X and player.is_on_floor():
		_encounter_started = true
		_start_final_boss()


func _start_final_boss() -> void:
	if _arena_wall_shape:
		_arena_wall_shape.set_deferred("disabled", false)
	if player:
		player.set_cutscene_locked(true)
		player.is_dashing = false
		player.dash_timer = 0.0
		player.set_camera_limits(940, 0, level_width, level_height)
	Sound.play(self, Sound.BELOW, -17, 924, 0.72)
	var warning := create_tween().set_parallel()
	warning.tween_property(self, "_arrival_shadow", 1.0, 1.85).set_trans(Tween.TRANS_SINE)
	warning.tween_property(self, "_wind_strength", 0.0, 1.4)
	warning.tween_callback(func() -> void: player.facing = -1).set_delay(0.36)
	warning.tween_callback(_distant_footstep.bind(0.72)).set_delay(0.78)
	warning.tween_callback(_distant_footstep.bind(0.84)).set_delay(1.55)
	warning.tween_property(self, "_arrival_eyes", 1.0, 0.22).set_delay(1.95)
	warning.tween_property(self, "_arrival_mist", 1.0, 2.8).set_delay(1.9)
	warning.tween_property(player.camera, "zoom", Vector2.ONE * 1.05, 3.3).set_delay(2.2).set_trans(Tween.TRANS_SINE)
	warning.tween_callback(_boss_p1.begin_entrance).set_delay(2.18)
	warning.tween_property(self, "_arrival_eyes", 0.0, 0.48).set_delay(2.45)


func _distant_footstep(pitch: float) -> void:
	Sound.play(self, Sound.STONE, -15, 923, pitch)
	player.shake_camera(2.5 + 1.25 * pitch)


func _scatter_leaves(foot: Vector2, strength: float) -> void:
	for leaf in _leaves:
		var offset: Vector2 = leaf.pos - foot
		if absf(offset.x) < 96.0 and offset.y > -90.0:
			var lift := Vector2(signf(offset.x) * 48.0, -62.0) * strength
			create_tween().tween_method(_shift_leaf.bind(leaf, leaf.pos), Vector2.ZERO, lift, 0.54).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _shift_leaf(offset: Vector2, leaf: Dictionary, origin: Vector2) -> void:
	leaf.pos = origin + offset


func _on_entrance_revealed() -> void:
	$HUD.animate_boss_reveal()
	var light := create_tween().set_parallel()
	light.tween_property(self, "_arrival_shadow", 0.16, 1.5).set_trans(Tween.TRANS_SINE)
	light.tween_property(self, "_wind_strength", 1.0, 1.5)
	light.tween_property(self, "_arrival_mist", 0.22, 1.5)
	light.tween_property(player.camera, "zoom", Vector2.ONE, 1.5).set_trans(Tween.TRANS_SINE)


func _on_phase1_entrance_finished() -> void:
	$HUD.show_hint("Shift to dash through Kirmada   •   J to slash")
	if player:
		player.set_cutscene_locked(false)


func _awaken_darkness(center: Vector2) -> void:
	_awakening_center = center
	_awakening_time = 0.0
	_wind_strength = 0.0
	var pull := create_tween().set_parallel()
	pull.tween_property(self, "_arrival_shadow", 1.0, 0.72)
	for child in get_children():
		if child is AudioStreamPlayer2D and child.playing:
			pull.tween_property(child, "volume_db", -55.0, 0.12)
	for leaf in _leaves:
		var offset: Vector2 = center - leaf.pos
		if offset.length() < 310.0:
			pull.tween_method(_shift_leaf.bind(leaf, leaf.pos), Vector2.ZERO, offset, 1.08).set_delay(0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _on_phase2_triggered(transform_pos: Vector2) -> void:
	if is_instance_valid(_boss_p2):
		GameState.heal_player(GameState.max_hp)
		_boss_p2.activate_phase2(transform_pos)
		player.shake_camera(10.0)
		var release := create_tween().set_parallel()
		release.tween_property(self, "_arrival_shadow", 0.16, 1.05)
		release.tween_property(self, "_wind_strength", 1.0, 1.05)
		release.tween_callback(player.set_cutscene_locked.bind(false)).set_delay(0.68)
		release.tween_callback($HUD.show_hint.bind("Survive Kirmada’s attacks")).set_delay(1.15)
		for leaf in _leaves:
			if leaf.pos.distance_to(_awakening_center) < 40:
				var impulse := Vector2.from_angle(leaf.phase) * 175.0
				release.tween_method(_shift_leaf.bind(leaf, leaf.pos), Vector2.ZERO, impulse, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_last_stand_cutscene() -> void:
	_wind_strength = 0.0
	_wind_layer.hide()
	set_process(false)
	_arrival_mist = 0.0
	var finale := FinaleScene.new()
	finale.position.x = 940.0
	finale.level_mod = _level_mod
	add_child(finale)
	finale.begin(player, _boss_p2, _bg_mat, _bg_mod, get_node_or_null("HUD"))


func _on_boss_defeated() -> void:
	if _arena_wall_shape:
		_arena_wall_shape.set_deferred("disabled", true)
	if player:
		player.set_camera_limits(0, 0, level_width, level_height)


func _setup_wind_and_leaves() -> void:
	_wind_layer = Node2D.new()
	_wind_layer.name = "WindAndLeaves"
	_wind_layer.z_index = 2
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_wind_layer.material = unshaded
	_wind_layer.draw.connect(_draw_wind_and_leaves)
	world_node.add_child(_wind_layer)

	for i in 7:
		_gusts.append({
			"x": 90.0 + float(i) * 210.0,
			"y": randf_range(65.0, 250.0),
			"span": randf_range(160.0, 240.0),
			"loop_r": randf_range(14.0, 22.0),
			"loops": 2.0,
			"progress": randf_range(-0.2, 1.1),
			"speed": randf_range(0.32, 0.48),
		})

	for i in 48:
		_leaves.append({
			"pos": Vector2(randf_range(0.0, float(level_width)), randf_range(30.0, 295.0)),
			"vx": randf_range(52.0, 105.0),
			"vy": randf_range(10.0, 26.0),
			"freq": randf_range(2.2, 4.2),
			"phase": randf_range(0.0, TAU),
			"rot": randf_range(0.0, TAU),
			"spin": randf_range(-4.5, 4.5),
			"size": randf_range(2.2, 3.8),
			"shade": randf_range(0.55, 0.85),
		})


func _draw_awakening() -> void:
	var pull := smoothstep(0.15, 1.27, _awakening_time)
	var blast := maxf(0.0, _awakening_time - 1.27)
	var fade := 1.0 - smoothstep(0.0, 0.85, blast)
	var radius := 125.0 * pull + 190.0 * smoothstep(0.0, 0.26, blast)
	var violet := Color(0.63, 0.13, 1.0, pull * fade)
	_wind_layer.draw_texture_rect(_arrival_glow, Rect2(_awakening_center - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, violet)
	for i in 54:
		var axis := Vector2.from_angle(i * 2.4 + pull * 1.7)
		var distance := (1.0 - pull) * (90 + i * 3) + blast * (175 + i * 6)
		var point := _awakening_center + axis * distance
		_wind_layer.draw_line(point, point + axis * 11, violet, 1.5)
	if blast > 0.0:
		_wind_layer.draw_arc(_awakening_center, 390 * (1.0 - exp(-blast * 4)), 0, TAU, 96, Color(0.91, 0.68, 1.0, fade), 4 * fade + 0.1)


func _draw_wind_and_leaves() -> void:
	if _awakening_time >= 0.0:
		_draw_awakening()
	if _arrival_mist > 0.0:
		for i in 6:
			var x := 945.0 + i * 80.0
			var opacity := smoothstep(i * 0.13, i * 0.13 + 0.3, _arrival_mist)
			var rect := Rect2(x - 85.0, 258.0 + sin(_wind_t * 2.0 + i) * 5.0, 180.0, 65.0)
			_wind_layer.draw_texture_rect(_arrival_glow, rect, false, Color(0.38, 0.11, 0.68, opacity * 0.32))
	if _arrival_eyes > 0.0:
		for eye in [970.0, 983.0]:
			var point := Vector2(eye, 205.0)
			_wind_layer.draw_texture_rect(_arrival_glow, Rect2(point - Vector2.ONE * 18, Vector2.ONE * 36), false, Color(0.62, 0.12, 1.0, _arrival_eyes))
			_wind_layer.draw_rect(Rect2(point, Vector2(3, 2)), Color(0.88, 0.55, 1.0, _arrival_eyes))
	for g in _gusts:
		var prog: float = g.progress
		var head := clampf(prog, 0.0, 1.0)
		var tail := clampf(prog - 0.36, 0.0, 1.0)
		if head - tail <= 0.02:
			continue
		var steps := 26
		var prev := Vector2.ZERO
		for s in steps + 1:
			var u := lerpf(tail, head, float(s) / float(steps))
			var ang := u * float(g.loops) * TAU
			var px: float = float(g.x) + u * float(g.span) - float(g.loop_r) * sin(ang)
			var py: float = float(g.y) - float(g.loop_r) * (1.0 - cos(ang)) * 0.85 - sin(u * PI) * 14.0
			var pt := Vector2(px, py)
			if s > 0:
				var t_norm := float(s) / float(steps)
				var alpha := sin(t_norm * PI) * 0.34 * _wind_strength
				var gust_col := Color(0.84, 0.86, 0.92, alpha).lerp(Color(0.92, 0.98, 0.65, alpha), _greenery_restore)
				_wind_layer.draw_line(prev, pt, gust_col, 1.4, true)
			prev = pt

	for l in _leaves:
		var p: Vector2 = l.pos
		var sz: float = l.size
		var r: float = l.rot
		var c: float = l.shade
		var dead_col := Color(c, c, c + 0.05, lerpf(0.22, 0.82, _wind_strength))
		var green_col := Color(0.32, 0.78, 0.28, 0.92).lerp(Color(1.0, 0.88, 0.28, 0.95), fposmod(float(l.phase), 1.0) * 0.6)
		var col := dead_col.lerp(green_col, _greenery_restore)
		var fwd := Vector2(cos(r), sin(r)) * sz
		var side := Vector2(-sin(r), cos(r)) * (sz * 0.48)
		_wind_layer.draw_colored_polygon(PackedVector2Array([
			p + fwd,
			p + side,
			p - fwd,
			p - side,
		]), col)
