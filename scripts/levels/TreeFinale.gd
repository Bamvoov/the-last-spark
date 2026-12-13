extends Node2D

const Sound := preload("res://scripts/levels/MountainSound.gd")
const HEART := preload("res://assets/audio/prequel/heartbeat.ogg")
const SONG := preload("res://assets/audio/prequel/seven_flames.ogg")
const GOLD := Color("ffb326")
const WHITE := Color("fffad1")
const ROOT := Vector2(540, 299)
const WOUND := Vector2(572, 244)
# All cue times are in the original 17-second timeline.
const TIME_STRETCH := 1.30
const DAWN_SHADER := preload("res://shaders/tree_dawn.gdshader")
const CANOPY := preload("res://erdtree-origin.png")
const FOREST := preload("res://level3-tree.png")
const SILENCE := 9.0
const STRIKE := SILENCE + 0.45
const IMPACT := STRIKE + 0.11
const RESUME := IMPACT + 0.14
const CONTACT := Vector2(336, 225)
const DAWN := preload("res://assets/audio/prequel/great_light_tree.ogg")

var _actor: CharacterBody2D
var _enemy: CharacterBody2D
var _tree: ShaderMaterial
var _bg_mod: CanvasModulate
var level_mod: CanvasModulate
var _hud: CanvasLayer
var _start: Vector2
var _enemy_start: Vector2
var _count: int
var _time := 0.0
var _dawn_material := ShaderMaterial.new()
var _glow := VFXUtil.make_radial_texture(96)
var _bass: AudioStreamPlayer2D
var _song := AudioStreamPlayer.new()


func begin(actor: CharacterBody2D, enemy: CharacterBody2D, tree: ShaderMaterial, bg_mod: CanvasModulate, hud: CanvasLayer) -> void:
	_actor = actor
	_enemy = enemy
	_tree = tree
	_bg_mod = bg_mod
	_hud = hud
	_count = maxi(1, GameState.total_shards)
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
	Sound.play(self, Sound.STRIKE, -3, ROOT.x, 0.69)
	actor.shake_camera(9.0)


func _process(delta: float) -> void:
	var previous := _time
	_time += delta / TIME_STRETCH
	var t := _time
	if t < 0.85:
		var u := minf(t / 0.8, 1.0)
		_actor.position = _start.lerp(global_position + ROOT, u) - Vector2(0, 65.0 * sin(PI * u))
		_actor.visuals.rotation = -1.35 * smoothstep(0.0, 0.75, u)
		if is_instance_valid(_enemy):
			_enemy.position = _enemy_start.lerp(global_position + Vector2(115, 308), smoothstep(0.0, 0.8, t))
	if previous < 0.8 and t >= 0.8:
		_actor.position = global_position + ROOT
		_actor.shake_camera(5.0)
		VFXUtil.spawn_burst(self, ROOT, Color("9c7959"), 24, 96.0)
		if _hud:
			_hud.get_node("MarginContainer").modulate.a = 0.0
			_hud.get_node("MessageLabel").hide()
			_hud.boss_box.hide()
		_song.stream = HEART
		_song.play()
	if previous < 0.95 and t >= 0.95:
		SoundFX.play_shard()
	if previous < 2.35 and t >= 2.35:
		_actor.collapse_to_spark()
		Sound.play(self, Sound.FRACTURE, -5, ROOT.x, 1.29)
	if previous < 3.1 and t >= 3.1:
		VFXUtil.spawn_burst(self, ROOT, WHITE, 32, 170.0).material = material
	if t >= 0.85 and t < SILENCE and is_instance_valid(_enemy):
		var advance := smoothstep(2.65, 7.45, t)
		_enemy.position.x = global_position.x + lerpf(115.0, 324.0, advance) - 10.0 * smoothstep(8.48, SILENCE, t)
		_enemy.position.y = 308.0
		_enemy.play_pursuit(t > 2.65 and t < 7.45)
	_update_charge(previous, t)
	_update_strike(previous, t)
	if t >= 0.85 and t < 3.35:
		_focus_shard(t)
	if previous < 13.45 and t >= 13.45:
		_begin_dawn()
	if t >= 13.45:
		_grow_tree(t)
	if t >= 17.0:
		set_process(false)
		GameState.advance_level.call_deferred()
	queue_redraw()


func _shard_position(t: float) -> Vector2:
	var u := clampf((t - 0.9) / 2.1, 0.0, 1.0)
	return ROOT + Vector2(-62 * smoothstep(0.0, 1.0, u) + 6 * sin(u * TAU), -12 - 56 * sin(PI * pow(u, 0.68)))


func _focus_shard(t: float) -> void:
	var focus := smoothstep(0.92, 1.72, t) * (1.0 - smoothstep(2.46, 3.35, t))
	var camera: Camera2D = _actor.camera
	camera.zoom = Vector2.ONE * (1.0 + 2.75 * focus)
	camera.force_update_scroll()
	var base := camera.get_screen_center_position() - camera.offset
	# Let the shard drift down through the close-up as the camera follows it.
	var drift := Vector2(0, lerpf(13.0, -16.0, smoothstep(1.56, 2.65, t)))
	_actor.cinematic_camera_offset = (global_position + _shard_position(t) + drift - base) * focus
	camera.offset = _actor.cinematic_camera_offset


func _begin_dawn() -> void:
	var panorama := Sprite2D.new()
	panorama.texture = FOREST
	panorama.scale = Vector2(2400, 1400) / FOREST.get_size()
	panorama.position = global_position + Vector2(573, 308 - 400)
	panorama.z_index = -3
	_dawn_material.shader = DAWN_SHADER
	_dawn_material.set_shader_parameter("canopy", CANOPY)
	panorama.material = _dawn_material
	get_parent().add_child(panorama)


func _grow_tree(t: float) -> void:
	var growth := smoothstep(13.6, 15.85, t)
	_dawn_material.set_shader_parameter("opacity", smoothstep(13.45, 14.18, t))
	_dawn_material.set_shader_parameter("growth", growth)
	_dawn_material.set_shader_parameter("clock", t)
	if t < 14.18:
		return
	var pull := smoothstep(14.18, 15.92, t)
	var camera: Camera2D = _actor.camera
	_actor.set_camera_limits(-1000, -1500, 3500, 1500)
	camera.position_smoothing_enabled = false
	camera.zoom = Vector2.ONE * lerpf(1.0, 0.405, pull)
	var target := Vector2(340, 180).lerp(Vector2(573, -65), pull)
	_actor.cinematic_camera_offset = global_position + target - _actor.position
	camera.offset = _actor.cinematic_camera_offset
	camera.force_update_scroll()


func _beat(index: int) -> float:
	var u := float(index) / maxi(1, _count - 1)
	return 5.0 + 2.8 * (1.45 * u - 0.45 * u * u)


func _update_charge(previous: float, t: float) -> void:
	var pulse := 0.0
	for i in _count:
		var beat := _beat(i)
		if previous < beat and t >= beat:
			Sound.play(self, Sound.PULSE, -8, ROOT.x, 0.82 + 0.05 * i)
		if t >= beat:
			pulse = maxf(pulse, 1.0 - smoothstep(beat, beat + 0.42, t))
	if previous < 5.0 and t >= 5.0:
		_actor.play_cave_pose(&"idle")
		_song.stream = SONG
		_song.play()
		_bass = Sound.play(self, Sound.BELOW, -20, ROOT.x, 0.62)
	if t >= 5.0 and t < SILENCE:
		var charge := smoothstep(5.0, SILENCE, t)
		var duck := 70.0 * smoothstep(8.91, SILENCE, t)
		_song.pitch_scale = 0.8 + charge * 0.55
		_song.volume_db = -9.0 + charge * 4 - duck
		if is_instance_valid(_bass):
			_bass.volume_db = -20.0 + charge * 13 - duck
	if previous < SILENCE and t >= SILENCE:
		_song.stop()
		if is_instance_valid(_bass):
			_bass.stop()
			_bass.queue_free()
		_enemy.sprite.pause()
		_actor.visuals.process_mode = Node.PROCESS_MODE_DISABLED
	if previous < RESUME and t >= RESUME:
		_actor.visuals.process_mode = Node.PROCESS_MODE_INHERIT
	if t < 3.35:
		return
	var lift := smoothstep(5.3, 8.55, t) * (1.0 - smoothstep(13.2, 15.35, t))
	var recoil := smoothstep(STRIKE, IMPACT, t) * (1.0 - smoothstep(RESUME, 12.0, t))
	_actor.position = global_position + ROOT + Vector2(24 * recoil, -92 * lift)
	var focus := smoothstep(2.0, 8.9, t) * (1.0 - smoothstep(RESUME, 13.8, t))
	_actor.camera.zoom = Vector2.ONE * (1.0 + 0.28 * focus)
	var tremor := smoothstep(6.0, 8.9, t) * (1.0 - smoothstep(8.91, SILENCE, t))
	var offset := Vector2(sin(t * 91), cos(t * 73)) * tremor * 3
	if t >= RESUME:
		var age := t - RESUME
		offset = Vector2(-19 * cos(age * 38), 7 * sin(age * 54)) * exp(-age * 4.5)
		offset += Vector2(sin(age * 95), cos(age * 72)) * 2.8 * (1.0 - smoothstep(10.6, 11.2, t))
	_actor.cinematic_camera_offset = offset
	var life := 0.09 * smoothstep(5.0, SILENCE, t) + 0.91 * smoothstep(13.0, 15.3, t)
	_tree.set_shader_parameter("heartbeat", pulse + smoothstep(6.5, 8.9, t) * 0.85)
	_tree.set_shader_parameter("arrival_shadow", focus * 0.95)
	_tree.set_shader_parameter("tree_life", life)
	var bloom := smoothstep(13.0, 15.3, t)
	_tree.set_shader_parameter("greenery_wave", bloom)
	if level_mod:
		level_mod.color = Color(0.28, 0.28, 0.34).lerp(Color(1.0, 0.98, 0.92), bloom)
	_bg_mod.color = Color(0.28, 0.28, 0.34).lerp(Color(0.95, 0.90, 0.85), life)


func _update_strike(previous: float, t: float) -> void:
	if previous < STRIKE and t >= STRIKE:
		Sound.play(self, Sound.RUSH, -7, ROOT.x, 1.1)
	if t < IMPACT or not is_instance_valid(_enemy):
		return
	if previous < IMPACT:
		_enemy.z_index = z_index + 1
		_enemy.play_collapse(GOLD)
		_enemy.sprite.pause()
		Sound.play(self, Sound.STRIKE, -4, CONTACT.x, 0.71)
		Sound.play(self, Sound.STONE, -7, CONTACT.x, 0.77)
	if previous < RESUME and t >= RESUME:
		_enemy.sprite.play()
		Sound.play(self, Sound.BELOW, -10, CONTACT.x, 1.18)
		var sparks := VFXUtil.spawn_burst(self, CONTACT, GOLD, 90, 290)
		sparks.material = material
		sparks.gravity = Vector2(-115, 110)
	var struggle := smoothstep(RESUME, 9.8, t) * (1.0 - smoothstep(10.72, 11.2, t))
	_enemy.position.x = global_position.x + 314 - 92 * smoothstep(RESUME, 11.25, t) + 2.5 * sin(t * 72) * struggle
	_enemy.sprite.skew = -0.14 * struggle + 0.04 * struggle * sin(t * 51)
	_enemy.sprite.position.y = -76.0 + 31 * smoothstep(11.0, 12.4, t)
	_enemy.sprite.rotation = -0.75 * smoothstep(11.0, 12.35, t)
	_enemy.sprite.material.set_shader_parameter("silhouette", 1.0 - smoothstep(10.75, 11.65, t))
	_enemy.sprite.material.set_shader_parameter("fractures", smoothstep(RESUME, 11.4, t))
	if previous < 11.0 and t >= 11.0:
		Sound.play(self, Sound.FRACTURE, -6, 222, 0.77)
		SoundFX.play_afterglow()
		_song.stream = DAWN
		_song.pitch_scale = 1.0
		_song.volume_db = -14
		_song.play()
	_enemy.set_dissolve(smoothstep(11.8, 13.96, t))
	if t >= 14.0:
		_enemy.queue_free()
		GameState.boss_active = false
		GameState.set_player_evolution(GameState.PlayerEvolution.WINGED_HALO)
		GameState.boss_defeated.emit()


func _halo(at: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(_glow, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


func _draw() -> void:
	var t := _time
	var center := _actor.position - global_position
	if t < 3.1:
		if t >= 0.9:
			_draw_falling_shard(t)
		return
	if t < SILENCE:
		_draw_shards(center, t)
	if t >= 8.55 and t < 11.1:
		var power := smoothstep(8.55, SILENCE, t) * (1.0 - smoothstep(10.65, 11.1, t))
		_halo(center, 95 * power, GOLD)
		_halo(center, 38 * power, WHITE)
		for i in 8:
			var axis := Vector2.from_angle(i * PI / 4)
			var side := axis.orthogonal() * 5 * power
			var tip := center + axis * (47 if i % 2 == 0 else 17) * power
			if power > 0.01:
				draw_colored_polygon(PackedVector2Array([center + side, tip, center - side]), WHITE)
	if t >= STRIKE and t < 11.12:
		_draw_beam(center, IMPACT if t >= IMPACT and t < RESUME else t)
	if t > 11.6:
		_draw_leaves(t)
	if t > 14.4:
		var spark := center + Vector2.UP * 6
		var glow := smoothstep(14.4, 15.7, t)
		_halo(spark, 35, Color(0.26, 0.07, 0.01, glow * 0.9))
		_halo(spark, 16, Color(GOLD, glow))
		draw_circle(spark, 4.5, Color(WHITE, glow))
	if t >= 16.6:
		draw_rect(Rect2(-640, -860, 2400, 1500), Color(WHITE, smoothstep(16.6, 16.98, t)))


func _draw_falling_shard(t: float) -> void:
	var isolated := smoothstep(1.02, 1.62, t) * (1.0 - smoothstep(2.48, 3.02, t))
	draw_rect(Rect2(-640, -600, 2400, 1500), Color(0.005, 0.003, 0.013, isolated))
	var point := _shard_position(t)
	var axis := Vector2.from_angle(t * 2.8)
	var side := axis.orthogonal() * (2.8 + 2 * absf(sin(t * 4)))
	_halo(point, 33, Color(GOLD, 0.68))
	for signum in [-1, 1]:
		var tip: Vector2 = point + axis * 10 * signum
		draw_colored_polygon(PackedVector2Array([point - side, tip, point + side]), WHITE if signum == 1 else GOLD)


func _draw_leaves(t: float) -> void:
	for i in 125:
		var age := (t - 11.6 - fposmod(i * 0.31, 2.1)) / 2.9
		if age <= 0.0 or age >= 1.0:
			continue
		var origin := Vector2(222 + sin(i * 3.91) * 48, 251 + cos(i * 1.47) * 52)
		var point := origin + Vector2(425 * age * age + sin(i * 2.1) * age * 145, -age * (75 + i * 1.9))
		point += Vector2(22 * sin(age * 8 + i), 18 * cos(age * 11 + i)) * age
		var axis := Vector2.from_angle(i + age * 7)
		var across := axis.orthogonal() * (0.4 + 2.5 * absf(sin(i + age * 13)))
		var tint := Color("602c92").lerp(GOLD, smoothstep(0.05, 0.52, age))
		tint.a = smoothstep(0.0, 0.08, age) * (1 - smoothstep(0.7, 1.0, age))
		_halo(point, 11, Color(tint, tint.a * 0.5))
		draw_colored_polygon(PackedVector2Array([point - axis * 5, point + across, point + axis * 6, point - across]), tint)


func _draw_shards(center: Vector2, t: float) -> void:
	var rise := smoothstep(5.0, 7.1, t)
	var charge := clampf((t - 6.1) / 2.9, 0.0, 1.0)
	var pull := smoothstep(8.43, SILENCE, t)
	var orbit := Vector2(ROOT.x, lerpf(255, 207, rise))
	var radius := (42 + rise * 47) * (1.0 - pull)
	for i in _count:
		var angle := TAU * i / _count + rise * 1.6 + charge * charge * TAU * 1.85
		var axis := Vector2.from_angle(angle)
		var scatter := smoothstep(3.1, 3.78, t)
		var point := (_shard_position(3.0).lerp(ROOT, scatter) if i == 0 else ROOT) + Vector2(146 * ((i + 0.5) / _count - 0.5), -5 - 9 * sin(i)) * scatter
		point.y -= sin(scatter * PI) * (45 + 6 * i)
		var lit := smoothstep(_beat(i), _beat(i) + 0.19, t)
		point = point.lerp(orbit + axis * radius, smoothstep(_beat(i), _beat(i) + 0.72, t))
		if lit > 0:
			_filament(WOUND, point, i, lit * (1 - pull))
			_halo(point, 36, Color(GOLD, lit))
		if charge > 0.4 and radius > 1:
			draw_arc(orbit, radius, angle - charge * 0.75, angle, 20, Color(GOLD, charge * 0.65), 2)
		var side := axis.orthogonal() * 4
		for signum in [-1, 1]:
			var tip: Vector2 = point + axis * signum * 10
			var tint := WHITE if signum == 1 else GOLD
			draw_colored_polygon(PackedVector2Array([point - side, tip, point + side]), Color("745231").lerp(tint, lit))
	if t >= 7.5:
		for i in 62:
			var angle := i * 2.4 + charge * 4
			var distance := (55 + fposmod(i * 17.7, 160)) * (1 - pull)
			var axis := Vector2.from_angle(angle)
			var pos := center + axis * distance
			var opacity := smoothstep(7.5, 8.4, t)
			draw_line(pos, pos + axis * (3 + 15 * pull), Color(GOLD, opacity), 1.5)
			if i % 5 == 0:
				var across := axis.orthogonal() * 2.3
				draw_colored_polygon(PackedVector2Array([pos - across, pos + axis * 8, pos + across, pos - axis * 4]), Color(0.85, 0.55, 0.24, opacity))


func _draw_beam(center: Vector2, t: float) -> void:
	var surge := smoothstep(RESUME, RESUME + 0.18, t)
	var fade := 1.0 - smoothstep(10.73, 11.12, t)
	var tip := center.lerp(CONTACT, smoothstep(STRIKE, IMPACT, t))
	tip += Vector2(-390, 35) * surge
	var width := (11 + surge * 54) * fade
	if tip.distance_to(center) < 1 or width < 0.1:
		return
	for layer in 3:
		var upper := PackedVector2Array()
		var lower := PackedVector2Array()
		for j in 49:
			var u := j / 48.0
			var point := center.lerp(tip, u)
			var noise := sin(u * 34 - t * 42) * 0.09 + sin(u * 79 - t * 55) * 0.05
			var spread := width * (0.24 + u * 1.36) * (1.35 - layer * 0.38 + noise)
			upper.append(point + Vector2.UP * spread)
			lower.append(point + Vector2.DOWN * spread)
		lower.reverse()
		upper.append_array(lower)
		draw_colored_polygon(upper, [Color(1, 0.48, 0.07, 0.36), GOLD, WHITE][layer])
	for i in 36:
		var u := fposmod(t * 2.65 + i * 0.618, 1.0)
		var point := center.lerp(tip, u)
		point.y += sin(i * 47.0) * width * (0.22 + u * 1.5)
		draw_line(point, point.lerp(center, 0.12), Color(WHITE, fade * 0.8), 1.6)
	_halo(tip, 62, WHITE)
	if t < IMPACT:
		return
	for i in 3:
		var age := (t - RESUME - i * 0.18) / 0.88
		if age > 0 and age < 1:
			draw_arc(CONTACT, 355 * (1 - pow(1 - age, 2)), 0, TAU, 120, Color(WHITE, 1 - age), 5 - age * 4)
	draw_rect(Rect2(-40, -40, 740, 440), Color(WHITE, 0.69 * (1 - smoothstep(RESUME, RESUME + 0.13, t))))


func _filament(start: Vector2, end: Vector2, index: int, strength: float) -> void:
	var arc := PackedVector2Array()
	for j in 21:
		var u := j / 20.0
		var bend := sin(PI * u) * (18.0 + 12.0 * sin(index + _time * 4.0))
		arc.append(start.lerp(end, u) - Vector2(0.0, bend))
	draw_polyline(arc, Color(GOLD, 0.45 * strength), 1.5, true)
	var spark := arc[int(fposmod(_time * 1.35 + index * 0.28, 1.0) * 20.0)]
	_halo(spark, 11.0, Color(WHITE, strength))
