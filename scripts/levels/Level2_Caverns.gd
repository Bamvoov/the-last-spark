extends "res://scripts/levels/LevelBase.gd"

const STAGE2_TEX := preload("res://Final environment stage 2.png")
const MOUNTAINS_FG_TEX := preload("res://assets/sprites/props/stage2_mountains_fg.png")
const MountainSound := preload("res://scripts/levels/MountainSound.gd")
const Avalanche := preload("res://scripts/levels/MountainAvalanche.gd")
const Watcher := preload("res://scripts/levels/MountainWatcher.gd")
const MeteoroidScene := preload("res://scenes/entities/Meteoroid.tscn")
const SnowyFlipPlatformScript := preload("res://scripts/entities/SnowyFlipPlatform.gd")

const PHASE_DURATION := 15.0
const DIFFICULTY_SCALE := 1.4
const TRIGGER_X := 140.0
const PATH_WIDTH := 6500
const ARENA_WIDTH := 640
const ARENA_INSET := 24

enum BossPhase { WAITING, AWAKENING, PHASE1, ANGRY_TRANSITION, PHASE2, FINISHED }

@export var boss_base_x: float = 338.0
@export var intensity_delay: float = 10.0
@export_range(1.0, 2.0) var speed_boost_after_10s := 1.5
@export var meteor_target_spread := 12.0
@export var meteor_lead_factor := 0.18
@export_range(0.5, 1.0) var spawn_interval_multiplier := 0.8

# Launch times at normal cadence. Late slots are used only if the meteor can land before the wave ends.
const FIRST := [0.85, 2.15, 3.45, 4.75, 6.05, 7.35, 8.65, 9.95, 11.25, 12.55, 13.85, 15.15, 16.45, 17.75, 19.05, 20.35, 21.65, 22.95]
const SECOND := [0.7, 1.4, 2.1, 2.8, 4.1, 5.2, 6.2, 7.3, 8.4, 9.5, 10.6, 11.7, 12.8, 13.9, 15.0, 16.1, 17.2, 18.3, 19.4, 20.5, 21.6, 22.7, 23.8]

var _boss := Watcher.new()
var _storm := preload("res://scripts/levels/FrozenPassage.gd").new()
var _phase := BossPhase.WAITING
var _t := 0.0
var _phase_elapsed := 0.0
var _next := 0
var _sky := Sprite2D.new()
var _ridge := Sprite2D.new()
var _arena_left := 0
var _arena_set := false
var _ridge_scroll := 0.0
var _rumble := 0.0
var _jolt := Vector2.ZERO
var _frost := 0.0
var _timer_lbl: Label
var _icicle_floor: Area2D
var _snow_platforms: Array[AnimatableBody2D] = []
var _meteor_music: AudioStreamPlayer
var _meteor_music_started := false
var _meteor_music_fading := false


func _ready() -> void:
	super._ready()
	if player:
		player.set_camera_limits(0, 0, PATH_WIDTH, 360)


func _process(delta: float) -> void:
	_t += delta
	if _phase == BossPhase.WAITING and player.global_position.x >= TRIGGER_X:
		_awaken()
	var camera := player.get_node("Camera2D") as Camera2D
	var screen_position := player.global_position - camera.get_screen_center_position() + Vector2(320, 180)
	player.cinematic_camera_offset = _jolt + Vector2(sin(_t * 39) + 0.3 * sin(_t * 82), sin(_t * 54) * 0.72) * _rumble
	var shake := camera.offset
	var center_x := camera.get_screen_center_position().x - shake.x
	if not _arena_set:
		_ridge_scroll = clampf((center_x - 320) * 0.048, 0, 134)
	_sky.position = Vector2(-26 - _ridge_scroll * 0.33, -209) - shake
	_ridge.position = Vector2(-30 - _ridge_scroll, -195) - shake
	_boss.position.x = boss_base_x - _ridge_scroll * 0.31
	_boss.screen_shake = -shake
	_boss.watch(screen_position, delta, _t)
	if player.dead or _phase != BossPhase.PHASE1 and _phase != BossPhase.PHASE2:
		if player.dead and _meteor_music and _meteor_music.playing and not _meteor_music_fading:
			_fade_out_meteor_music(0.8)
		return
	_phase_elapsed += delta
	if _phase == BossPhase.PHASE2 and not _meteor_music_fading and _phase_elapsed >= PHASE_DURATION - 2.6:
		_fade_out_meteor_music(2.3)
	_boss.meteor_pressure = smoothstep(intensity_delay - 0.25, intensity_delay + 0.25, _phase_elapsed)
	var second := _phase == BossPhase.PHASE2
	var schedule := SECOND if second else FIRST
	_timer_lbl.text = "SURVIVE   %02d" % maxi(0, ceili(PHASE_DURATION - _phase_elapsed))
	if _next < schedule.size():
		var normal_time: float = (schedule[_next] / 1.15) / DIFFICULTY_SCALE
		var launch_time := normal_time
		if normal_time >= intensity_delay:
			launch_time = intensity_delay + (normal_time - intensity_delay) * spawn_interval_multiplier
		var intense := launch_time >= intensity_delay
		var flight_time := (1.55 if _next == 0 else 1.30) / DIFFICULTY_SCALE
		if intense:
			flight_time /= speed_boost_after_10s
		if launch_time + flight_time + 0.10 <= PHASE_DURATION:
			var remaining := launch_time - _phase_elapsed
			_boss.charge = smoothstep(0.72, 0.0, remaining)
			if remaining <= 0:
				_spawn_meteor(intense, flight_time)
				_next += 1
				_boss.charge = 0
	if _phase_elapsed >= PHASE_DURATION:
		_boss.meteor_pressure = 0.0
		_boss.charge = 0.0
		if second:
			_finish_encounter()
		else:
			_start_angry_transition()


func _begin_wave(phase: BossPhase) -> void:
	if phase == BossPhase.PHASE1:
		$HUD.show_hint("Keep moving to dodge the meteors")
	else:
		$HUD.show_hint("Jump between platforms to dodge the meteors")
	_phase = phase
	_phase_elapsed = 0
	_next = 0
	_timer_lbl.visible = true


func _setup_parallax() -> void:
	var pbg := ParallaxBackground.new()
	pbg.name = "ParallaxBackground"
	add_child(pbg)

	# 1. Sky & Clouds (single frame, no looping)
	var sky_layer := ParallaxLayer.new()
	sky_layer.motion_scale = Vector2.ZERO
	sky_layer.motion_mirroring = Vector2.ZERO
	pbg.add_child(sky_layer)

	var sky_fill := ColorRect.new()
	sky_fill.color = Color(0.04, 0.06, 0.13, 1.0)
	sky_fill.position = Vector2(-40, 265)
	sky_fill.size = Vector2(760, 155)
	sky_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_layer.add_child(sky_fill)

	_sky.texture = STAGE2_TEX
	_sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sky.centered = false
	_sky.region_enabled = true
	_sky.region_rect = Rect2(0, 0, 2048, 1720)
	_sky.position = Vector2(0, -195.0)
	_sky.scale = Vector2(0.37, 0.34)
	sky_layer.add_child(_sky)

	# 2. Giant Shadow Boss looming in full view between the mountain peaks (single frame)
	var boss_layer := ParallaxLayer.new()
	boss_layer.motion_scale = Vector2.ZERO
	boss_layer.motion_mirroring = Vector2.ZERO
	pbg.add_child(boss_layer)

	_boss.position = Vector2(boss_base_x, 117)
	boss_layer.add_child(_boss)

	# 3. Foreground Mountains (single frame, in front of the boss)
	var mountains_layer := ParallaxLayer.new()
	mountains_layer.motion_scale = Vector2.ZERO
	mountains_layer.motion_mirroring = Vector2.ZERO
	pbg.add_child(mountains_layer)

	_ridge.texture = MOUNTAINS_FG_TEX
	_ridge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ridge.centered = false
	_ridge.region_enabled = true
	_ridge.region_rect = Rect2(0, 0, 640, 505)
	_ridge.position = Vector2(0, -195.0)
	_ridge.scale.x = 1.32
	mountains_layer.add_child(_ridge)

func _add_ground() -> void:
	for tile in range(-1, ceili(float(PATH_WIDTH) / 640.0) + 1):
		var ground := Sprite2D.new()
		ground.texture = MOUNTAINS_FG_TEX
		ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ground.region_enabled = true
		ground.region_rect = Rect2(0, 537, 640, 103)
		ground.position = Vector2(tile * 640 + 320, 356.5)
		ground.flip_h = tile % 2 != 0
		ground.z_index = -5
		world_node.add_child(ground)


func _build_level() -> void:
	level_index = 2
	level_width = PATH_WIDTH
	level_height = 360

	add_solid_block(-32, -200, 32, 600, null, null)
	add_solid_block(level_width, -200, 32, 600, null, null)
	add_solid_block(0, 308, level_width, 64, null, null)
	_add_ground()

	var timer_ui := CanvasLayer.new()
	timer_ui.layer = 6
	add_child(timer_ui)
	_timer_lbl = Label.new()
	_timer_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_timer_lbl.offset_top = 8
	_timer_lbl.add_theme_constant_override("outline_size", 4)
	_timer_lbl.add_theme_color_override("font_outline_color", Color("0a0b16"))
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_lbl.add_theme_font_size_override("font_size", 14)
	_timer_lbl.add_theme_color_override("font_color", Color(0.92, 0.65, 1.0, 1.0))
	_timer_lbl.visible = false
	timer_ui.add_child(_timer_lbl)

	spawn_player(Vector2(72, 296))
	player.set_sprite_scale(2.0)
	GameState.has_light_sword = true
	GameState.has_light_strike = true
	GameState.has_winter_form = true

	_storm.player = player
	_storm.continuous_storm = true
	_storm.ground_y = 312.0
	add_child(_storm)


func _sound(clip: AudioStream, db: float, x := -1.0, pitch := 1.0) -> void:
	MountainSound.play(self, clip, db, player.position.x if x < 0 else x, pitch)


func _thump(amount: float) -> void:
	_jolt = Vector2(amount * 0.35, amount)
	create_tween().tween_property(self, "_jolt", Vector2.ZERO, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _grip(screen_x: float, pitch: float) -> void:
	var camera := player.get_node("Camera2D") as Camera2D
	var x := camera.get_screen_center_position().x + screen_x - 320
	_sound(MountainSound.STONE, -6, x, pitch)
	_thump(8.0 if pitch < 1.0 else 12.0)
	VFXUtil.spawn_burst(self, Vector2(x, 103), Color("647493"), 28, 96)
	VFXUtil.spawn_burst(self, Vector2(x, 103), Color("d6e3f3"), 16, 64)


func _roar() -> void:
	var voice := AudioStreamPlayer.new()
	voice.stream = MountainSound.ALIEN_ROAR
	voice.volume_db = -0.5
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()
	_thump(18.0)
	var tremor := create_tween()
	tremor.tween_property(self, "_rumble", 10.5, 0.14)
	tremor.tween_property(self, "_rumble", 6.0, 1.0)
	tremor.tween_property(self, "_rumble", 0.0, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	create_tween().tween_property(_boss, "hood_lean", 1.0, 0.26)
	var wave := create_tween()
	wave.tween_property(_storm, "blast", 0.7, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	wave.tween_property(_storm, "blast", 0.0, 1.4)
	create_tween().tween_property(_storm, "wind_factor", 0.76, 1.5)


func _awaken() -> void:
	_phase = BossPhase.AWAKENING
	# All cues share one pausable timeline. Movement and jumping stay live.
	var intro := create_tween().set_parallel()
	intro.tween_callback(func(): _sound(MountainSound.BELOW, -10, player.position.x + 120)).set_delay(0.35)
	intro.tween_property(self, "_rumble", 1.4, 1.7).set_delay(1.2)
	intro.tween_property(self, "_rumble", 4.0, 1.6).set_delay(7.95)
	intro.tween_property(_storm, "wind_factor", 0.0, 2.8)
	intro.tween_property(_storm, "snow_factor", 0.42, 2.8)
	intro.tween_property(_sky, "modulate", Color("435074"), 3.0)
	intro.tween_property(_ridge, "modulate", Color("636581"), 3.0)
	intro.tween_property(_boss, "lids", 0.85, 0.32).set_delay(3.0)
	intro.tween_callback(func(): _sound(MountainSound.PULSE, -9, player.position.x)).set_delay(3.12)
	intro.tween_property(_boss, "focus", 1.0, 0.42).set_delay(3.34)
	intro.tween_property(_boss, "hood_lean", 0.65, 1.15).set_delay(8.6)
	intro.tween_callback(func(): _sound(MountainSound.PULSE, -7, player.position.x)).set_delay(3.78)
	intro.tween_callback(func(): _sound(MountainSound.INHALE, -6, player.position.x)).set_delay(5.35)
	intro.tween_property(_boss.face, "modulate:a", 1.0, 1.0).set_delay(5.35)
	intro.tween_property(_boss.left, "position:y", 0.0, 0.56).set_delay(6.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	intro.tween_callback(_grip.bind(209.0, 0.92)).set_delay(6.81)
	intro.tween_property(_boss.right, "position:y", 0.0, 0.45).set_delay(7.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	intro.tween_callback(_grip.bind(462.0, 1.08)).set_delay(7.61)
	intro.tween_property(_boss, "position:y", 79.0, 0.9).set_delay(7.95).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	intro.tween_property(_boss, "position:y", 96.0, 0.65).set_delay(8.98)
	intro.tween_property(_boss, "lids", 0.42, 0.55).set_delay(9.0)
	intro.tween_property(_boss, "lids", 1.0, 0.12).set_delay(9.75)
	intro.tween_callback(_roar).set_delay(9.75)
	intro.tween_property(_boss, "breath", 2.0, 1.0).set_delay(10)
	intro.tween_property(_storm, "snow_factor", 0.72, 1.6).set_delay(9.75)
	intro.tween_callback(_form_arena).set_delay(13.0)
	intro.tween_callback(_begin_wave.bind(BossPhase.PHASE1)).set_delay(15.0)


func _form_arena() -> void:
	_arena_left = clampi(roundi(player.position.x) - ARENA_WIDTH / 2, 0, PATH_WIDTH - ARENA_WIDTH)
	_arena_set = true
	var camera := player.get_node("Camera2D") as Camera2D
	var current_left := camera.get_screen_center_position().x - ARENA_WIDTH * 0.5
	var settle := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	settle.tween_method(_frame_arena, current_left, float(_arena_left), 0.9)
	_raise_boundary(_arena_left + (ARENA_INSET if player.position.x >= _arena_left + 48 else 0), -1)
	_raise_boundary(_arena_left + ARENA_WIDTH - ARENA_INSET, 1)
	_sound(MountainSound.FRACTURE, -10, _arena_left + 320)


func _frame_arena(left: float) -> void:
	player.set_camera_limits(roundi(left), 0, roundi(left) + ARENA_WIDTH, 360)


func _raise_boundary(x: float, side: int) -> void:
	var wall := add_solid_block(x - (20 if side < 0 else 0), -200, 20, 520, null, null)
	for i in 4:
		var ice := Polygon2D.new()
		var edge := 20.0 if side < 0 else 0.0
		var reach := float(side) * (12 + 5 * i)
		var base := 508.0
		ice.polygon = PackedVector2Array([Vector2(edge, base), Vector2(edge + reach, base), Vector2(edge + reach * 0.45, base - 66 - 24 * i), Vector2(edge + reach * 0.15, base - 82 - 24 * i)])
		ice.color = Color("456683").lerp(Color("a3c8dd"), i * 0.18)
		ice.position.y = 160
		wall.add_child(ice)
		create_tween().tween_property(ice, "position:y", 0.0, 0.65 + 0.08 * i).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	if _frost <= 0:
		return
	# Fractures travel from the centre to the edges ahead of the ice.
	for side in [-1, 1]:
		var start := Vector2(_arena_left + 320, 308)
		for i in int(32 * _frost):
			var end := Vector2(_arena_left + 320 + side * (i + 1) * 10, 310 + absf(sin(i * 2.5)) * 7)
			draw_line(start, end, Color("8cd6ff"), 2)
			if i % 3 == 0:
				draw_line(end, end + Vector2(side * 9, 13), Color("72aadc"))
			start = end


func _set_frost(value: float) -> void:
	_frost = value
	queue_redraw()


func _start_angry_transition() -> void:
	_phase = BossPhase.ANGRY_TRANSITION
	_clear_meteors()
	_timer_lbl.visible = false
	var hush := create_tween().set_parallel()
	hush.tween_property(_storm, "wind_factor", 0.0, 0.7)
	hush.tween_property(_boss, "position:y", 115.0, 1.2)
	hush.tween_property(_boss, "lids", 0.0, 0.52)
	hush.tween_property(_boss, "rage", 1.0, 0.25).set_delay(1.8)
	hush.tween_property(_boss, "lids", 1.0, 0.14).set_delay(2.0)
	hush.tween_property(_boss, "position:y", 88.0, 0.38).set_delay(2.0)
	hush.tween_callback(_roar).set_delay(2.15)
	await hush.finished
	_sound(MountainSound.FRACTURE, -6)
	create_tween().tween_method(_set_frost, 0.0, 1.0, 0.68)
	_timer_lbl.visible = true
	_timer_lbl.text = "DOUBLE JUMP"
	_timer_lbl.add_theme_color_override("font_color", Color("b4e8ff"))

	# Slowly rise 5 right-to-left runner platforms with exact 162px spacing (810px seamless loop)
	var plat_specs := [
		[50.0, 236.0, 122.0],
		[212.0, 216.0, 122.0],
		[374.0, 232.0, 122.0],
		[536.0, 214.0, 122.0],
		[698.0, 228.0, 122.0],
	]
	var rise_tw := create_tween().set_parallel()
	for i in plat_specs.size():
		var spec: Array = plat_specs[i]
		var plat := _create_snowy_platform(Vector2(_arena_left + spec[0], 332.0), spec[2])
		_snow_platforms.append(plat)
		rise_tw.tween_property(plat, "position:y", spec[1], 1.6).set_delay(i * 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await rise_tw.finished
	if not is_instance_valid(self):
		return
	# The last platform is now reachable. No flipping or floor damage during grace.
	_icicle_floor = _create_icicle_floor()
	_icicle_floor.monitoring = false
	_icicle_floor.scale.y = 0.05
	for seconds in [3, 2, 1]:
		_timer_lbl.text = "DOUBLE JUMP   %d" % seconds
		_sound(MountainSound.FRACTURE, -13, _arena_left + 320, 1.1 - seconds * 0.08)
		await get_tree().create_timer(1.0, false).timeout
	_timer_lbl.text = "KEEP MOVING"
	_icicle_floor.monitoring = true
	var ice_tw := create_tween()
	ice_tw.tween_property(_icicle_floor, "scale:y", 1.0, 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await ice_tw.finished
	for plat in _snow_platforms:
		plat.enable_runner_motion(-72.0 * DIFFICULTY_SCALE, _arena_left - 150.0, _arena_left + 660.0)
	await get_tree().create_timer(2.5, false).timeout
	_timer_lbl.add_theme_color_override("font_color", Color("ff87aa"))
	_begin_wave(BossPhase.PHASE2)


func _create_snowy_platform(pos: Vector2, width: float) -> AnimatableBody2D:
	var body := SnowyFlipPlatformScript.new()
	body.width = width
	body.flip_delay = 2.0 / DIFFICULTY_SCALE
	body.position = pos
	world_node.add_child(body)
	return body


func _create_icicle_floor() -> Area2D:
	var area := Area2D.new()
	area.name = "BlueIcicleFloor"
	area.collision_layer = 16
	area.collision_mask = 2
	area.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	area.position = Vector2(_arena_left, 308)
	world_node.add_child(area)

	# Asymmetrical crystalline slate-blue icicles mixing big (1.2x-1.5x) and small (0.55x-0.8x) clusters
	var cur_x := 0.0
	var i := 0
	var big_pattern := [true, false, false, true, false, true, false]
	while cur_x < float(ARENA_WIDTH):
		var is_big: bool = big_pattern[i % big_pattern.size()]
		var scale_f := (1.2 + float((i * 5) % 4) * 0.1) if is_big else (0.55 + float((i * 3) % 4) * 0.08)
		var step := 9.0 * scale_f
		if cur_x + step > float(ARENA_WIDTH):
			step = float(ARENA_WIDTH) - cur_x
		if step < 3.0:
			break
		var h := 20.0 * scale_f
		var lean := 0.32 if (i % 2 == 0) else 0.68
		var tip_x := cur_x + step * lean

		var outline := Polygon2D.new()
		outline.polygon = PackedVector2Array([
			Vector2(cur_x - 0.8, 2.0),
			Vector2(tip_x, -h - 1.5),
			Vector2(cur_x + step + 0.8, 2.0),
		])
		outline.color = Color("#0b1122")
		outline.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		area.add_child(outline)

		var spike := Polygon2D.new()
		spike.polygon = PackedVector2Array([
			Vector2(cur_x, 2.0),
			Vector2(tip_x, -h),
			Vector2(cur_x + step, 2.0),
		])
		spike.color = Color("#395d8f")
		spike.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		area.add_child(spike)

		var highlight := Polygon2D.new()
		highlight.polygon = PackedVector2Array([
			Vector2(cur_x + 1.0, 2.0),
			Vector2(tip_x, -h + 2.0),
			Vector2(tip_x + (1.0 if lean < 0.5 else -1.0), 2.0),
		])
		highlight.color = Color("#b8dcff")
		highlight.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		area.add_child(highlight)

		# Match each icicle's damage hitbox accurately to its varied triangle geometry
		var col := CollisionPolygon2D.new()
		col.polygon = PackedVector2Array([
			Vector2(cur_x + 1.0, 0.0),
			Vector2(tip_x, -h + 2.0),
			Vector2(cur_x + step - 1.0, 0.0),
		])
		area.add_child(col)

		cur_x += step
		i += 1

	area.body_entered.connect(func(body: Node2D) -> void:
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.take_damage(1, Vector2.ZERO)
			if not body.get("dead"):
				_respawn_on_above_platform(body)
	)
	return area


func _respawn_on_above_platform(body: Node2D) -> void:
	var best_plat: AnimatableBody2D = null
	var best_dist := INF
	var px := body.global_position.x
	for plat in _snow_platforms:
		if not is_instance_valid(plat):
			continue
		var plat_w: float = float(plat.get("width"))
		var center_x: float = plat.global_position.x + plat_w * 0.5
		if center_x < _arena_left + 45.0 or center_x > _arena_left + ARENA_WIDTH - 45.0:
			continue
		if plat.get("_flipped") or plat.get("_flipping"):
			continue
		var d := absf(center_x - px)
		if d < best_dist:
			best_dist = d
			best_plat = plat
	if best_plat == null:
		for plat in _snow_platforms:
			if not is_instance_valid(plat):
				continue
			var plat_w: float = float(plat.get("width"))
			var center_x: float = plat.global_position.x + plat_w * 0.5
			if center_x >= _arena_left + 45.0 and center_x <= _arena_left + ARENA_WIDTH - 45.0:
				best_plat = plat
				plat.call("_reset_platform_state")
				break
	if best_plat:
		var best_w: float = float(best_plat.get("width"))
		var spawn_pos := Vector2(best_plat.global_position.x + best_w * 0.5, best_plat.global_position.y - 14.0)
		body.global_position = spawn_pos
		if "velocity" in body:
			body.velocity = Vector2.ZERO
		VFXUtil.spawn_burst(world_node, spawn_pos, Color(0.75, 0.92, 1.0), 14, 110.0)


func _spawn_meteor(intense: bool, flight_time: float) -> void:
	if not player:
		return
	if not _meteor_music_started:
		_meteor_music_started = true
		_start_meteor_music()
	var m := MeteoroidScene.instantiate()
	m.flight_time = flight_time
	m.intense = intense
	m.above_ice = _phase == BossPhase.PHASE2

	var spread := meteor_target_spread * (2.0 / 3.0 if intense else 1.0)
	var lead := clampf(player.velocity.x * meteor_lead_factor, -50.0, 50.0)
	var aim := player.global_position
	aim.x = clampf(aim.x + lead + randf_range(-spread, spread),
		_arena_left + 9.0, _arena_left + ARENA_WIDTH - 9.0)
	aim.y = clampf(aim.y, 0.0, m.floor_y)

	# A diagonal should cross the player's current height at the aim point.
	# Reject paths that would enter or land outside the arena.
	const SKY_Y := -50.0
	var slopes := [0.0, -0.62, 0.62]
	if _next > 0:
		slopes.shuffle()
	for slope: float in slopes:
		var start_x := aim.x + slope * (SKY_Y - aim.y)
		var land_x: float = aim.x + slope * (m.floor_y - aim.y)
		if minf(start_x, land_x) < _arena_left or maxf(start_x, land_x) > _arena_left + ARENA_WIDTH:
			continue
		m.position = Vector2(start_x, SKY_Y)
		m.landing_position = Vector2(land_x, m.floor_y)
		break
	add_child(m)


func _clear_meteors() -> void:
	for proj in get_tree().get_nodes_in_group("enemy_projectile"):
		proj.queue_free()


func _finish_encounter() -> void:
	_phase = BossPhase.FINISHED
	if not _meteor_music_fading:
		_fade_out_meteor_music(0.5)
	_clear_meteors()
	_timer_lbl.visible = false
	_set_frost(0)
	_icicle_floor.set_deferred("monitoring", false)
	var thaw_floor := create_tween()
	thaw_floor.tween_property(_icicle_floor, "scale:y", 0.0, 0.55)
	thaw_floor.tween_callback(_icicle_floor.queue_free)
	for plat in _snow_platforms:
		plat.process_mode = Node.PROCESS_MODE_DISABLED
		var thaw := plat.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
		thaw.tween_property(plat, "modulate:a", 0.0, 0.45)
		thaw.tween_callback(plat.queue_free)
	var avalanche := Avalanche.new()
	avalanche.name = "MountainAvalanche"
	avalanche.player = player
	avalanche.boss = _boss
	avalanche.storm = _storm
	avalanche.arena_left = _arena_left
	avalanche.ridge = _ridge
	avalanche.ridge_scroll = _ridge_scroll
	avalanche.hud = get_node("HUD")
	avalanche.escaped.connect(_open_sun_gate, CONNECT_ONE_SHOT)
	add_child(avalanche)


func _open_sun_gate() -> void:
	$HUD.show_hint("Enter the golden portal on the right")
	var gate := LevelExitScene.instantiate()
	gate.position = Vector2(_arena_left + 580, 257)
	gate.portal_height = 102.0
	gate.vertical_portal = true
	gate.required_shards = 0
	gate.requires_boss = true
	gate.modulate.a = 0.0
	add_child(gate)
	GameState.boss_defeated.emit()
	var dawn := create_tween().set_parallel()
	dawn.tween_property(_sky, "modulate", Color.WHITE, 1.6)
	dawn.tween_property(_ridge, "modulate", Color.WHITE, 1.6)
	dawn.tween_property(gate, "modulate:a", 1.0, 0.9)


func _start_meteor_music() -> void:
	var stream := load("res://assets/audio/mountain_meteors.mp3") as AudioStreamMP3
	if not stream:
		return
	stream.loop = false
	_meteor_music = AudioStreamPlayer.new()
	_meteor_music.stream = stream
	_meteor_music.volume_db = -14.0
	add_child(_meteor_music)
	_meteor_music.play()
	create_tween().tween_property(_meteor_music, "volume_db", -4.5, 0.25).set_trans(Tween.TRANS_SINE)


func _fade_out_meteor_music(duration: float = 2.3) -> void:
	if _meteor_music_fading or not _meteor_music:
		return
	_meteor_music_fading = true
	if not _meteor_music.playing:
		return
	var tw := create_tween()
	tw.tween_property(_meteor_music, "volume_db", -40.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		if _meteor_music and is_instance_valid(_meteor_music):
			_meteor_music.stop()
	)


func _exit_tree() -> void:
	if _meteor_music:
		_meteor_music.stop()
		_meteor_music.stream = null
