extends "res://scripts/levels/LevelBase.gd"

const STAGE2_TEX := preload("res://Final environment stage 2.png")
const MOUNTAINS_FG_TEX := preload("res://assets/sprites/props/stage2_mountains_fg.png")
const BOSS_FRAME_0 := preload("res://assets/sprites/enemies/boss_level2/frame_0.png")
const BOSS_FRAME_1 := preload("res://assets/sprites/enemies/boss_level2/frame_1.png")
const BOSS_FRAME_2 := preload("res://assets/sprites/enemies/boss_level2/frame_2.png")
const MeteoroidScene := preload("res://scenes/entities/Meteoroid.tscn")
const SnowyFlipPlatformScript := preload("res://scripts/entities/SnowyFlipPlatform.gd")

const PHASE_DURATION := 15.0
const TRIGGER_X := 140.0

enum BossPhase { WAITING, PHASE1, ANGRY_TRANSITION, PHASE2, FINISHED }

@export var boss_base_x: float = 338.0
@export var intensity_delay: float = 10.0
@export var speed_boost_after_10s: float = 1.2
@export var meteor_target_spread: float = 78.0
@export var meteor_lead_factor: float = 0.12

var _boss_spr: AnimatedSprite2D
var _boss_base_y: float = 192.0
var _t: float = 0.0

var _phase: BossPhase = BossPhase.WAITING
var _time_left: float = PHASE_DURATION
var _phase_elapsed: float = 0.0
var _spawn_cd: float = 0.4
var _timer_lbl: Label
var _exit_gate: Area2D
var _icicle_floor: Area2D
var _snow_platforms: Array[AnimatableBody2D] = []


func _ready() -> void:
	super._ready()
	if player:
		player.set_camera_limits(0, 0, 640, 360)


func _process(delta: float) -> void:
	_t += delta

	match _phase:
		BossPhase.WAITING:
			if player and player.global_position.x >= TRIGGER_X:
				_start_phase_1()

		BossPhase.PHASE1:
			_run_meteor_phase(delta, PHASE_DURATION, 0.69, 0.38, "METEOR SHOWER: %ds", _start_angry_transition)

		BossPhase.ANGRY_TRANSITION:
			if _boss_spr:
				_boss_spr.position.x = boss_base_x + sin(_t * 48.0) * 3.0

		BossPhase.PHASE2:
			if _boss_spr:
				_boss_spr.position.x = boss_base_x + sin(_t * 36.0) * 1.5
			_run_meteor_phase(delta, PHASE_DURATION, 0.60, 0.31, "ENRAGED SHOWER: %ds", _finish_encounter)


func _run_meteor_phase(delta: float, total: float, cd_start: float, cd_end: float, fmt: String, on_done: Callable) -> void:
	_phase_elapsed += delta
	_time_left = maxf(0.0, _time_left - delta)
	var intense := _phase_elapsed >= intensity_delay
	_timer_lbl.text = fmt % ceili(_time_left)
	_spawn_cd -= delta
	if _spawn_cd <= 0.0:
		var progress := 1.0 - (_time_left / total)
		_spawn_cd = lerpf(cd_start, cd_end, progress) * (0.90 if intense else 1.0)
		_spawn_meteor(intense)
	if _time_left <= 0.0:
		on_done.call()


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
	sky_fill.position = Vector2(0, 290)
	sky_fill.size = Vector2(640, 120)
	sky_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_layer.add_child(sky_fill)

	var sky_spr := Sprite2D.new()
	sky_spr.texture = STAGE2_TEX
	sky_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sky_spr.centered = false
	sky_spr.region_enabled = true
	sky_spr.region_rect = Rect2(0, 0, 2048, 1720)
	sky_spr.position = Vector2(0, -195.0)
	sky_spr.scale = Vector2(0.3125, 0.3125)
	sky_layer.add_child(sky_spr)

	# 2. Giant Shadow Boss looming in full view between the mountain peaks (single frame)
	var boss_layer := ParallaxLayer.new()
	boss_layer.motion_scale = Vector2.ZERO
	boss_layer.motion_mirroring = Vector2.ZERO
	pbg.add_child(boss_layer)

	var sf := SpriteFrames.new()
	sf.add_animation("loom")
	sf.set_animation_speed("loom", 3.5)
	sf.set_animation_loop("loom", true)
	sf.add_frame("loom", BOSS_FRAME_2)
	sf.add_frame("loom", BOSS_FRAME_1)
	sf.add_frame("loom", BOSS_FRAME_0)
	sf.add_frame("loom", BOSS_FRAME_1)

	_boss_spr = AnimatedSprite2D.new()
	_boss_spr.sprite_frames = sf
	_boss_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_boss_spr.offset = Vector2(0.0, -72.0)
	_boss_spr.position = Vector2(boss_base_x, _boss_base_y + 150.0)
	_boss_spr.scale = Vector2(1.35, 1.35)
	_boss_spr.modulate.a = 0.0
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_boss_spr.material = unshaded
	_boss_spr.play("loom")
	boss_layer.add_child(_boss_spr)

	# 3. Foreground Mountains (single frame, in front of the boss)
	var mountains_layer := ParallaxLayer.new()
	mountains_layer.motion_scale = Vector2.ZERO
	mountains_layer.motion_mirroring = Vector2.ZERO
	pbg.add_child(mountains_layer)

	var mt_spr := Sprite2D.new()
	mt_spr.texture = MOUNTAINS_FG_TEX
	mt_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mt_spr.centered = false
	mt_spr.region_enabled = true
	mt_spr.region_rect = Rect2(0, 0, 640, 505)
	mt_spr.position = Vector2(0, -195.0)
	mountains_layer.add_child(mt_spr)

	# 4. Ground Ridge (single frame)
	var ground_layer := ParallaxLayer.new()
	ground_layer.motion_scale = Vector2.ZERO
	ground_layer.motion_mirroring = Vector2.ZERO
	pbg.add_child(ground_layer)

	var ground_spr := Sprite2D.new()
	ground_spr.texture = MOUNTAINS_FG_TEX
	ground_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground_spr.centered = false
	ground_spr.region_enabled = true
	ground_spr.region_rect = Rect2(0, 537, 640, 103)
	ground_spr.position = Vector2(0, 305.0)
	ground_layer.add_child(ground_spr)


func _build_level() -> void:
	level_index = 2
	level_width = 640
	level_height = 360

	add_solid_block(-32, -200, 32, 600, null, null)
	add_solid_block(level_width, -200, 32, 600, null, null)
	add_solid_block(0, 308, level_width, 64, null, null)

	_exit_gate = LevelExitScene.instantiate()
	_exit_gate.requires_boss = true
	_exit_gate.required_shards = 0
	_exit_gate.position = Vector2(590, 278)
	add_child(_exit_gate)

	var timer_ui := CanvasLayer.new()
	timer_ui.layer = 6
	add_child(timer_ui)
	_timer_lbl = Label.new()
	_timer_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_timer_lbl.offset_top = 42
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

	var storm := preload("res://scripts/levels/FrozenPassage.gd").new()
	storm.player = player
	storm.continuous_storm = true
	storm.ground_y = 312.0
	add_child(storm)


func _start_phase_1() -> void:
	_phase = BossPhase.PHASE1
	_time_left = PHASE_DURATION
	_phase_elapsed = 0.0
	_spawn_cd = 0.35
	_timer_lbl.visible = true
	SoundFX.play_boss_roar()
	if player and player.has_method("shake_camera"):
		player.shake_camera(7.5)
	GameState.show_message("The Shadow Boss awakens! Dodge the meteors for 15s!")

	var tw := create_tween().set_parallel()
	tw.tween_property(_boss_spr, "position:y", _boss_base_y, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_boss_spr, "modulate:a", 1.0, 0.7)


func _start_angry_transition() -> void:
	_phase = BossPhase.ANGRY_TRANSITION
	_clear_meteors()
	_run_angry_sequence.call_deferred()


func _run_angry_sequence() -> void:
	SoundFX.play_boss_roar()
	if player and player.has_method("shake_camera"):
		player.shake_camera(9.5)
	_timer_lbl.text = "THE BOSS IS FURIOUS! JUMP TO THE SNOWY PLATFORMS!"
	_timer_lbl.add_theme_color_override("font_color", Color(0.55, 0.9, 1.0, 1.0))
	GameState.show_message("The ground is freezing into icicles! Climb the snowy platforms!")

	# Enrage boss color & speed
	_boss_spr.speed_scale = 1.75
	var rage_tw := create_tween()
	rage_tw.tween_property(_boss_spr, "modulate", Color(1.55, 0.42, 0.72, 1.0), 0.75)

	# Slowly rise 5 right-to-left runner platforms with exact 162px spacing (810px seamless loop)
	var plat_specs := [
		[50.0, 236.0, 122.0],
		[212.0, 200.0, 122.0],
		[374.0, 232.0, 122.0],
		[536.0, 204.0, 122.0],
		[698.0, 228.0, 122.0],
	]
	var rise_tw := create_tween().set_parallel()
	for i in plat_specs.size():
		var spec: Array = plat_specs[i]
		var plat := _create_snowy_platform(Vector2(spec[0], 332.0), spec[2])
		_snow_platforms.append(plat)
		rise_tw.tween_property(plat, "position:y", spec[1], 1.6).set_delay(i * 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await rise_tw.finished
	if not is_instance_valid(self):
		return
	for plat in _snow_platforms:
		if is_instance_valid(plat):
			plat.enable_runner_motion(-72.0, -150.0, 660.0)

	# Convert the entire ground into asymmetrical blue icicle spikes
	_icicle_floor = _create_icicle_floor()
	_icicle_floor.scale.y = 0.05
	var ice_tw := create_tween()
	ice_tw.tween_property(_icicle_floor, "scale:y", 1.0, 0.85).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await ice_tw.finished

	# Begin Phase 2
	_phase = BossPhase.PHASE2
	_time_left = PHASE_DURATION
	_phase_elapsed = 0.0
	_spawn_cd = 0.35
	_timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.48, 0.72, 1.0))


func _create_snowy_platform(pos: Vector2, width: float) -> AnimatableBody2D:
	var body := SnowyFlipPlatformScript.new()
	body.width = width
	body.flip_delay = 2.0
	body.position = pos
	world_node.add_child(body)
	return body


func _create_icicle_floor() -> Area2D:
	var area := Area2D.new()
	area.name = "BlueIcicleFloor"
	area.collision_layer = 16
	area.collision_mask = 2
	area.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	area.position = Vector2(0, 308)
	world_node.add_child(area)

	# Asymmetrical crystalline slate-blue icicles mixing big (1.2x-1.5x) and small (0.55x-0.8x) clusters
	var cur_x := 0.0
	var i := 0
	var big_pattern := [true, false, false, true, false, true, false]
	while cur_x < float(level_width):
		var is_big: bool = big_pattern[i % big_pattern.size()]
		var scale_f := (1.2 + float((i * 5) % 4) * 0.1) if is_big else (0.55 + float((i * 3) % 4) * 0.08)
		var step := 9.0 * scale_f
		if cur_x + step > float(level_width):
			step = float(level_width) - cur_x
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
		if center_x < 40.0 or center_x > float(level_width) - 40.0:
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
			if center_x >= 40.0 and center_x <= float(level_width) - 40.0:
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


func _spawn_meteor(intense: bool = false) -> void:
	if not player:
		return
	var m := MeteoroidScene.instantiate()
	var modes := ["diag_left", "down", "diag_right"]
	var mode: String = modes[randi() % modes.size()]
	m.direction_mode = mode
	var base_spd := randf_range(208.0, 256.0)
	m.speed = base_spd * (speed_boost_after_10s if intense else 1.0)
	m.intense = intense
	var target_x := clampf(player.global_position.x + player.velocity.x * meteor_lead_factor + randf_range(-meteor_target_spread, meteor_target_spread), 40.0, float(level_width) - 40.0)
	# Match spawn_x to target_x along Meteoroid's 0.62 diagonal slope over dy = 358
	var diag_dx := 222.0
	var spawn_x := target_x + (diag_dx if mode == "diag_left" else (-diag_dx if mode == "diag_right" else 0.0))
	m.position = Vector2(spawn_x, -50.0)
	m.floor_y = 308.0
	add_child(m)


func _clear_meteors() -> void:
	for proj in get_tree().get_nodes_in_group("enemy_projectile"):
		proj.queue_free()


func _finish_encounter() -> void:
	_phase = BossPhase.FINISHED
	_clear_meteors()
	_timer_lbl.text = "SURVIVED! Enter the Sun Gate!"
	_timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45, 1.0))
	SoundFX.play_victory()
	GameState.boss_defeated.emit()
	GameState.show_message("You survived the boss's wrath! The Sun Gate is open!")

	var tw := create_tween().set_parallel()
	tw.tween_property(_boss_spr, "position:y", _boss_base_y + 150.0, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_boss_spr, "modulate:a", 0.0, 0.8)
	if _icicle_floor and is_instance_valid(_icicle_floor):
		_icicle_floor.set_deferred("monitoring", false)
		tw.tween_property(_icicle_floor, "scale:y", 0.0, 0.65).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_timer_lbl, "modulate:a", 0.0, 1.5).set_delay(2.5)
