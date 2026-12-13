extends Node2D

const Sound := preload("res://scripts/levels/MountainSound.gd")
const HEART := preload("res://assets/audio/prequel/heartbeat.ogg")
const SONG := preload("res://assets/audio/prequel/seven_flames.ogg")
const GREAT_TREE_SONG := preload("res://assets/audio/prequel/great_light_tree.ogg")
const GOLD := Color("ffb326")
const WHITE := Color("fffad1")
const EMERALD := Color("4ec44b")
const LEAF_GREEN := Color("2e8b3c")
const ROOT := Vector2(540, 299)
const WOUND := Vector2(572, 244)
const TREE_HEART := Vector2(566, 178)
const STRIKE := 8.8
const IMPACT := 9.06
const MERGE_START := 10.35
const MERGE_HIT := 12.10
const RESTORE_END := 15.55
const FADE_START := 16.55
const END_TIME := 17.65

var level_mod: CanvasModulate

var _actor: CharacterBody2D
var _enemy: CharacterBody2D
var _tree: ShaderMaterial
var _bg_mod: CanvasModulate
var _hud: CanvasLayer
var _start: Vector2
var _enemy_start: Vector2
var _count: int
var _time := 0.0
var _glow := VFXUtil.make_radial_texture(96)
var _impact_position: Vector2
var _song := AudioStreamPlayer.new()
var _tree_song := AudioStreamPlayer.new()
var _leaf_particles: CPUParticles2D
var _canopy_clusters: Array[Dictionary] = []
var _grass_tufts: Array[Dictionary] = []


func begin(actor: CharacterBody2D, enemy: CharacterBody2D, tree: ShaderMaterial, bg_mod: CanvasModulate, hud: CanvasLayer) -> void:
	_actor = actor
	_enemy = enemy
	_tree = tree
	_bg_mod = bg_mod
	_hud = hud
	_count = maxi(6, GameState.total_shards)
	GameState.total_shards = _count
	_start = actor.position
	_enemy_start = enemy.position
	actor.set_cutscene_locked(true)
	actor.invuln_timer = 0.0
	actor.is_dashing = false
	actor.facing = -1
	if enemy and enemy.get("sprite"):
		enemy.sprite.flip_h = false
	z_index = 8
	var unlit := CanvasItemMaterial.new()
	unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unlit
	add_child(_song)
	add_child(_tree_song)
	_build_restoration_props()
	Sound.play(self, Sound.STRIKE, -3, ROOT.x, 0.69)
	actor.shake_camera(9.0)


func _build_restoration_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777

	# Golden & emerald canopy foliage clusters along the Great Golden Tree branches (local x=405..660, y=4..168).
	for i in 46:
		var cx := rng.randf_range(412.0, 658.0)
		var cy := rng.randf_range(6.0, 152.0)
		var dist_crown := Vector2(cx - 566.0, (cy - 76.0) * 1.45).length()
		if dist_crown > 168.0:
			continue
		_canopy_clusters.append({
			"pos": Vector2(cx, cy),
			"r": rng.randf_range(12.0, 26.0),
			"delay": clampf(dist_crown / 210.0, 0.0, 0.65),
			"gold_mix": rng.randf_range(0.32, 0.92),
			"phase": rng.randf_range(0.0, TAU),
		})

	# Sprouting green grass tufts & wildflowers along the forest floor (local x=0..655, y=308).
	for i in 88:
		var gx := float(i) * 7.5 + rng.randf_range(-2.5, 2.5)
		_grass_tufts.append({
			"x": gx,
			"h": rng.randf_range(5.0, 12.0),
			"lean": rng.randf_range(-3.0, 3.0),
			"bright": rng.randf_range(0.0, 1.0),
			"flower": i % 7 == 0,
			"dist": absf(gx - TREE_HEART.x) / 620.0,
		})

	# Drifting 2x2 golden & green leaves falling from the restored Great Light Tree (like IntroPrequel).
	var leaf_img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	leaf_img.fill(Color.WHITE)
	var leaf_tex := ImageTexture.create_from_image(leaf_img)
	_leaf_particles = CPUParticles2D.new()
	_leaf_particles.position = Vector2(360.0, 40.0)
	_leaf_particles.texture = leaf_tex
	_leaf_particles.emitting = false
	_leaf_particles.amount = 40
	_leaf_particles.lifetime = 5.0
	_leaf_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_leaf_particles.emission_rect_extents = Vector2(310.0, 80.0)
	_leaf_particles.direction = Vector2(-0.22, 1.0)
	_leaf_particles.spread = 28.0
	_leaf_particles.initial_velocity_min = 16.0
	_leaf_particles.initial_velocity_max = 36.0
	_leaf_particles.gravity = Vector2(-6.0, 8.0)
	_leaf_particles.scale_amount_min = 1.0
	_leaf_particles.scale_amount_max = 1.6
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.92, 0.35, 0.95), Color(0.55, 0.92, 0.42, 0.85), Color(0.35, 0.82, 0.35, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	_leaf_particles.color_ramp = grad
	_leaf_particles.material = material
	_leaf_particles.z_index = 2
	add_child(_leaf_particles)


func _process(delta: float) -> void:
	var previous := _time
	_time += delta
	var t := _time
	if t < 0.85:
		var u := minf(t / 0.8, 1.0)
		_actor.position = _start.lerp(global_position + ROOT, u) - Vector2(0, 65.0 * sin(PI * u))
		_actor.visuals.rotation = -1.35 * smoothstep(0.0, 0.75, u)
		if is_instance_valid(_enemy):
			_enemy.position = _enemy_start.lerp(global_position + Vector2(115, 308), smoothstep(0.0, 0.8, t))
	if previous < 0.8 and t >= 0.8:
		_actor.position = global_position + ROOT
		_actor.visuals.rotation = 0.0
		_actor.shake_camera(5.0)
		VFXUtil.spawn_burst(self, ROOT, Color("9c7959"), 24, 96.0)
		if _hud:
			_hud.get_node("MarginContainer").hide()
			_hud.boss_box.hide()
		_song.stream = HEART
		_song.play()
	if previous < 1.68 and t >= 1.68:
		_actor.collapse_to_spark()
		Sound.play(self, Sound.FRACTURE, -5, ROOT.x, 1.29)
		VFXUtil.spawn_burst(self, ROOT, WHITE, 32, 170.0).material = material
	if t >= 0.85 and t < IMPACT and is_instance_valid(_enemy):
		var advance := smoothstep(2.65, 7.45, t)
		_enemy.position.x = global_position.x + lerpf(115.0, 324.0, advance)
		_enemy.position.y = 308.0
		_enemy.play_pursuit(t > 2.65 and t < 7.45)
	if previous < 4.35 and t >= 4.35:
		_song.stream = SONG
		_song.volume_db = -5.0
		_song.play()
		_actor.play_cave_pose(&"idle")
	if t > 4.35 and t < MERGE_START:
		_actor.position.y = ROOT.y - 92.0 * smoothstep(5.5, 8.46, t)
		var life_val := 0.26 * smoothstep(4.8, 8.8, t)
		if _tree:
			_tree.set_shader_parameter("heartbeat", smoothstep(4.35, 5.25, t) * (0.72 + sin(t * 5.0) * 0.25))
			_tree.set_shader_parameter("tree_life", life_val)
		if _bg_mod:
			_bg_mod.color = Color(0.28, 0.28, 0.34, 1.0).lerp(Color(0.55, 0.52, 0.56, 1.0), life_val)
	if previous < STRIKE and t >= STRIKE:
		_actor.shake_camera(11.0)
		Sound.play(self, Sound.RUSH, -2, ROOT.x, 0.76)
	if previous < IMPACT and t >= IMPACT and is_instance_valid(_enemy):
		_impact_position = _enemy.position
		_enemy.play_collapse(GOLD)
		_actor.shake_camera(15.0)
		Sound.play(self, Sound.STONE, -3, 270.0, 0.69)
		var embers := VFXUtil.spawn_burst(self, Vector2(310, 202), GOLD, 94, 285.0)
		embers.material = material
		embers.gravity = Vector2(-94, -32)
	if t >= IMPACT and is_instance_valid(_enemy):
		_enemy.position.x = _impact_position.x - 34.0 * smoothstep(IMPACT, IMPACT + 0.35, t)
		_enemy.set_dissolve(smoothstep(IMPACT + 0.68, 10.23, t))
		if t >= 10.24:
			_enemy.queue_free()
			GameState.boss_active = false
			GameState.set_player_evolution(GameState.PlayerEvolution.WINGED_HALO)
			GameState.boss_defeated.emit()

	# Blob floats upward in the air and merges into the Great Golden Tree.
	if t >= MERGE_START and t < MERGE_HIT:
		var u := smoothstep(MERGE_START, MERGE_HIT, t)
		var start_pos := global_position + Vector2(ROOT.x, ROOT.y - 92.0)
		var target_pos := global_position + TREE_HEART
		_actor.position = start_pos.lerp(target_pos, u) - Vector2(0.0, 22.0 * sin(PI * u))
		var shrink := lerpf(1.0, 0.35, smoothstep(0.72, 1.0, u))
		_actor.scale = Vector2.ONE * shrink

	if previous < MERGE_HIT and t >= MERGE_HIT:
		_actor.visible = false
		_actor.scale = Vector2.ONE
		_actor.shake_camera(7.5)
		SoundFX.play_shard()
		SoundFX.play_victory()
		_tree_song.stream = GREAT_TREE_SONG
		_tree_song.volume_db = -18.0
		_tree_song.play()
		var audio_tw := create_tween().set_parallel()
		audio_tw.tween_property(_tree_song, "volume_db", -4.0, 1.0).set_trans(Tween.TRANS_SINE)
		audio_tw.tween_property(_song, "volume_db", -40.0, 0.9).set_trans(Tween.TRANS_SINE)
		var burst := VFXUtil.spawn_burst(self, TREE_HEART, GOLD, 48, 220.0)
		burst.material = material
		var green_burst := VFXUtil.spawn_burst(self, TREE_HEART, EMERALD, 32, 190.0)
		green_burst.material = material
		if _leaf_particles:
			_leaf_particles.emitting = true

	if t >= MERGE_HIT:
		var bloom := smoothstep(MERGE_HIT, RESTORE_END, t)
		var tree_glow := 0.26 + 0.74 * smoothstep(MERGE_HIT, MERGE_HIT + 1.8, t)
		var day_col := Color(0.55, 0.52, 0.56, 1.0).lerp(Color(1.0, 0.98, 0.92, 1.0), bloom)
		if _tree:
			_tree.set_shader_parameter("greenery_wave", bloom)
			_tree.set_shader_parameter("tree_life", tree_glow)
			_tree.set_shader_parameter("heartbeat", lerpf(0.75, 0.42 + sin(t * 3.0) * 0.14, bloom))
		if _bg_mod:
			_bg_mod.color = day_col
		if level_mod:
			level_mod.color = Color(0.28, 0.28, 0.34, 1.0).lerp(Color(1.0, 0.98, 0.92, 1.0), bloom)

	if t >= END_TIME:
		set_process(false)
		GameState.advance_level.call_deferred()
	queue_redraw()


func _halo(at: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(_glow, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


func _draw() -> void:
	var t := _time
	var center := _actor.position - global_position
	if t < 1.68:
		return

	# Sunbeams and lush golden-emerald canopy blooming after the blob merges into the Golden Tree.
	if t >= MERGE_HIT:
		var bloom := smoothstep(MERGE_HIT, RESTORE_END, t)
		var canopy_t := smoothstep(MERGE_HIT, MERGE_HIT + 2.1, t)
		var beam_alpha := smoothstep(MERGE_HIT, MERGE_HIT + 1.4, t) * (0.20 + 0.04 * sin(t * 2.2))

		# Diagonal warm sunbeams radiating from the Great Golden Tree across the forest.
		for ray in 6:
			var angle := 2.06 + float(ray) * 0.155
			var spread := 0.055 + float(ray % 2) * 0.02
			var ray_len := 760.0
			var p1 := TREE_HEART + Vector2.from_angle(angle - spread) * ray_len
			var p2 := TREE_HEART + Vector2.from_angle(angle + spread) * ray_len
			draw_colored_polygon(
				PackedVector2Array([TREE_HEART, p1, p2]),
				Color(1.0, 0.92, 0.52, beam_alpha * (0.75 if ray % 2 == 0 else 0.45))
			)

		_halo(TREE_HEART, 120.0 + bloom * 95.0, Color(GOLD, 0.38 * canopy_t))
		_halo(TREE_HEART, 65.0 + bloom * 45.0, Color(WHITE, 0.45 * canopy_t))

		# Expanding golden-emerald merge shockwave ring.
		if t < MERGE_HIT + 2.2:
			var wave := smoothstep(MERGE_HIT, MERGE_HIT + 2.1, t)
			draw_arc(TREE_HEART, 680.0 * wave, 0.0, TAU, 96, Color(WHITE, (1.0 - wave) * 0.85), 5.0 * (1.0 - wave) + 1.0)
			draw_arc(TREE_HEART, 650.0 * wave, 0.0, TAU, 96, Color(EMERALD, (1.0 - wave) * 0.55), 3.0)

		# Lush golden & emerald foliage canopy on the Great Golden Tree.
		for c in _canopy_clusters:
			var grow := smoothstep(float(c.delay), float(c.delay) + 0.55, canopy_t)
			if grow <= 0.01:
				continue
			var sway := Vector2(sin(t * 1.8 + float(c.phase)) * 1.6, cos(t * 1.4 + float(c.phase)) * 0.9)
			var pos: Vector2 = c.pos + sway
			var rad: float = float(c.r) * grow
			var leaf_col := LEAF_GREEN.lerp(GOLD, float(c.gold_mix))
			draw_circle(pos, rad, Color(leaf_col, 0.72 * grow))
			draw_circle(pos + Vector2(-rad * 0.22, -rad * 0.22), rad * 0.62, Color(WHITE.lerp(GOLD, 0.55), 0.42 * grow))

		# Green grass tufts and wildflowers sprouting across the forest floor behind the wave.
		for g in _grass_tufts:
			var sprout := smoothstep(float(g.dist) * 0.78, float(g.dist) * 0.78 + 0.22, bloom)
			if sprout <= 0.01:
				continue
			var base := Vector2(float(g.x), 308.0)
			var tip := base + Vector2(float(g.lean) * sprout, -float(g.h) * sprout)
			var grass_col := LEAF_GREEN.lerp(EMERALD, float(g.bright))
			draw_line(base, tip, Color(grass_col, 0.92 * sprout), 2.0)
			if g.flower:
				draw_circle(tip, 1.8 * sprout, Color(WHITE.lerp(GOLD, float(g.bright)), sprout))

		if t < MERGE_HIT + 0.65:
			draw_rect(Rect2(-40, -40, 720, 440), Color(WHITE, 0.72 * (1.0 - smoothstep(MERGE_HIT, MERGE_HIT + 0.65, t))))

	var rise := smoothstep(4.35, 6.5, t)
	var charge := smoothstep(6.3, STRIKE, t)
	var release := smoothstep(STRIKE, 9.35, t)
	var after := 1.0 - smoothstep(9.1, 10.6, t)
	var orbit := Vector2(ROOT.x, lerpf(272.0, 207.0, rise))
	var radius := (50.0 + rise * 41.0 - charge * 39.0) * (1.0 - release)
	if t < 9.35:
		_halo(center, 45.0 + charge * 105.0, Color(GOLD, 0.45 + charge * 0.44))
		for i in _count:
			var angle := TAU * i / float(_count) + rise * 1.9 + charge * TAU
			var radial := Vector2.from_angle(angle)
			var scattered := ROOT + Vector2(radial.x * 76.0, -6.0 - absf(radial.y) * 21.0)
			var burst := smoothstep(1.68, 2.25, t)
			var point := ROOT.lerp(scattered, burst) - Vector2(0.0, 72.0 * sin(burst * PI))
			point = point.lerp(orbit + radial * radius, smoothstep(2.4, 4.9, t))
			if t > 4.35:
				_filament(WOUND, point, i, rise * (1.0 - release))
				if charge > 0.0:
					_filament(point, center, i, charge * (1.0 - release))
			_halo(point, 19.0 + rise * 12.0, Color(GOLD, 0.7))
			var axis := Vector2.from_angle(angle + t * 2.0)
			var across := axis.orthogonal()
			for side in [-1, 1]:
				var split: Vector2 = point + axis * side * (1.0 + 3.0 * (1.0 - rise))
				draw_colored_polygon(PackedVector2Array([split - across * 4.0, split + axis * side * 9.0, split + across * 4.0]), WHITE if side == 1 else GOLD)
	if t > 6.2 and t < STRIKE:
		draw_arc(center, 112.0 - 88.0 * charge, 0.0, TAU, 80, Color(WHITE, charge), 1.6)
		_halo(center, 78.0 * charge, WHITE)
	if t >= STRIKE and t < 10.6:
		var end := center - Vector2(555.0 * smoothstep(STRIKE, 9.24, t), 0.0)
		var width := (28.0 + 69.0 * smoothstep(STRIKE, 9.3, t)) * after
		draw_line(center, end, Color(1.0, 0.53, 0.06, 0.34), width * 1.6)
		draw_line(center, end, GOLD, width)
		draw_line(center, end, WHITE, width * 0.65)
		for i in 24:
			var trail := center.lerp(end, fposmod(t * 2.8 + i * 0.13, 1.0))
			trail.y += sin(i * 7.7) * width * 0.8
			draw_line(trail, trail + Vector2(46.0, 0.0), Color(WHITE, after), 2.0)
		_halo(center, 160.0 * after, WHITE)
		if t >= IMPACT:
			var wave := smoothstep(IMPACT, 10.24, t)
			draw_arc(Vector2(324.0, 207.0), 320.0 * wave, 0.0, TAU, 96, Color(WHITE, 1.0 - wave), 5.0)
			draw_rect(Rect2(-40, -40, 720, 440), Color(WHITE, 0.62 * (1.0 - smoothstep(IMPACT, 9.42, t))))

	# Rising radiant halo as the combined spark floats into the Golden Tree.
	if t >= MERGE_START and t < MERGE_HIT:
		var u := smoothstep(MERGE_START, MERGE_HIT, t)
		_halo(center, lerpf(42.0, 96.0, u), Color(GOLD, 0.55 + 0.35 * u))
		_halo(center, lerpf(18.0, 46.0, u), Color(WHITE, 0.6 + 0.3 * u))
		_filament(TREE_HEART, center, 0, 0.85 * (1.0 - u * 0.3))

	if t > FADE_START:
		draw_rect(Rect2(-40, -40, 720, 440), Color(WHITE, smoothstep(FADE_START, END_TIME - 0.05, t)))


func _filament(start: Vector2, end: Vector2, index: int, strength: float) -> void:
	var arc := PackedVector2Array()
	for j in 21:
		var u := j / 20.0
		var bend := sin(PI * u) * (18.0 + 12.0 * sin(index + _time * 4.0))
		arc.append(start.lerp(end, u) - Vector2(0.0, bend))
	draw_polyline(arc, Color(GOLD, 0.45 * strength), 1.5, true)
	var spark := arc[int(fposmod(_time * 1.35 + index * 0.28, 1.0) * 20.0)]
	_halo(spark, 11.0, Color(WHITE, strength))
