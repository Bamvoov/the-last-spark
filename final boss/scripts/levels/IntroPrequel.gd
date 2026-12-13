extends Node2D

const TREE_TEX := preload("res://assets/sprites/props/great_light_tree.png")
const PIXEL_DISTORT_SHADER := preload("res://shaders/pixel_distort.gdshader")
const FLAME_TEX := preload("res://assets/sprites/player/idle_1.png")
const FONT := preload("res://assets/fonts/cormorant-garamond/CormorantGaramond.ttf")

const TREE_SCORE := preload("res://assets/audio/prequel/great_light_tree.ogg")
const SHATTER_SCORE := preload("res://assets/audio/prequel/seven_flames.ogg")
const INK_SOUND := preload("res://assets/audio/prequel/ink.ogg")

const HEARTBEAT := preload("res://assets/audio/prequel/heartbeat.ogg")
const FALLING_EMBER := preload("res://assets/audio/prequel/falling_ember.ogg")

var _accent := AudioStreamPlayer.new()
var _score := AudioStreamPlayer.new()
var _ink := AudioStreamPlayer.new()
var _letter_delay := 0.0
var _letter_interval := 0.034
var _ink_cooldown := 0.0
var _tree_spr: Sprite2D
var _tree_mat: ShaderMaterial
var _leaf_particles: CPUParticles2D
var _shadows: Array[Sprite2D] = []
var _black_cut: ColorRect
var _fade: ColorRect
var _dialogue_lbl: Label
var _camera: Camera2D
var _t: float = 0.0
var _shake_x: float = 0.0
var _skipping: bool = false


func _ready() -> void:
	add_child(_accent)
	add_child(_score)
	_score.stream = TREE_SCORE
	add_child(_ink)
	_ink.stream = INK_SOUND
	_ink.volume_db = -16.0
	_build_scene()
	_run_cutscene.call_deferred()


func _process(delta: float) -> void:
	if not _skipping:
		_type_story(delta)
	_t += delta
	if _tree_mat:
		_tree_mat.set_shader_parameter("time_sec", _t)
	if _shake_x > 0.0:
		_camera.offset.x = randf_range(-_shake_x, _shake_x)
	else:
		_camera.offset.x = 0.0
	_camera.offset.y = 0.0


func _start_line(line: String, delay := 0.0, interval := 0.034) -> void:
	_dialogue_lbl.text = line
	_dialogue_lbl.visible_characters = 0
	_letter_delay = delay
	_letter_interval = interval
	_ink_cooldown = 0.0


func _type_story(delta: float) -> void:
	var line := _dialogue_lbl.text
	if _dialogue_lbl.visible_characters < 0 or _dialogue_lbl.visible_characters >= line.length():
		return
	_ink_cooldown -= delta
	_letter_delay -= delta
	while _letter_delay <= 0.0 and _dialogue_lbl.visible_characters < line.length():
		var index := _dialogue_lbl.visible_characters
		var letter := line[index]
		_dialogue_lbl.visible_characters += 1
		_letter_delay += _letter_interval
		if letter in [",", "—"]:
			_letter_delay += 0.13
		elif letter in [".", "…"]:
			_letter_delay += 0.24
		elif letter != " " and _ink_cooldown <= 0.0:
			var word_start := index == 0 or line[index - 1] == " "
			_ink.volume_db = -15.0 if word_start else -21.0
			_ink.pitch_scale = randf_range(0.82, 1.06)
			_ink.play()
			_ink_cooldown = 0.085


func _unhandled_input(event: InputEvent) -> void:
	if _skipping:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		_skip_to_game()


func _build_scene() -> void:
	# 320x370 scaled 2x -> 640x740 with pixelated distortion shader
	_tree_spr = Sprite2D.new()
	_tree_spr.texture = TREE_TEX
	_tree_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tree_spr.centered = false
	_tree_spr.scale = Vector2(2.0, 2.0)
	_tree_mat = ShaderMaterial.new()
	_tree_mat.shader = PIXEL_DISTORT_SHADER
	_tree_mat.set_shader_parameter("pixel_size", 1.0)
	_tree_mat.set_shader_parameter("distortion", 0.0)
	_tree_spr.material = _tree_mat
	_tree_spr.z_index = 0
	add_child(_tree_spr)

	_camera = Camera2D.new()
	_camera.position = Vector2(320, 520)
	add_child(_camera)

	# Tiny 2x2 px gold leaf squares drifting downward
	var leaf_img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	leaf_img.fill(Color(1.0, 0.9, 0.35, 1.0))
	var leaf_tex := ImageTexture.create_from_image(leaf_img)

	_leaf_particles = CPUParticles2D.new()
	_leaf_particles.position = Vector2(320, 80)
	_leaf_particles.texture = leaf_tex
	_leaf_particles.amount = 24
	_leaf_particles.lifetime = 5.5
	_leaf_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_leaf_particles.emission_rect_extents = Vector2(300, 140)
	_leaf_particles.direction = Vector2(0.15, 1.0)
	_leaf_particles.spread = 20.0
	_leaf_particles.initial_velocity_min = 18.0
	_leaf_particles.initial_velocity_max = 38.0
	_leaf_particles.gravity = Vector2(0, 6)
	_leaf_particles.z_index = 1
	add_child(_leaf_particles)

	# Billowing dark mist / fog clouds creeping inward to engulf the whole tree
	var fog_tex := VFXUtil.make_radial_texture(128, Color(0.02, 0.02, 0.035, 0.96), Color(0.05, 0.03, 0.08, 0.0))
	var shadow_specs := [
		[Vector2(-240, 180), Vector2(4.2, 3.8)],  # Left fog bank
		[Vector2(880, 180), Vector2(4.2, 3.8)],   # Right fog bank
		[Vector2(320, 620), Vector2(5.2, 4.2)],   # Rising bottom mist
		[Vector2(320, -240), Vector2(4.8, 3.6)],  # Descending canopy fog
	]
	for spec in shadow_specs:
		var s := Sprite2D.new()
		s.texture = fog_tex
		s.position = spec[0]
		s.scale = spec[1]
		s.modulate.a = 0.0
		s.z_index = 2
		add_child(s)
		_shadows.append(s)

	# Solid #0a0a0e black background for Scene 3 scatter
	_black_cut = ColorRect.new()
	_black_cut.color = Color(0.039, 0.039, 0.055, 1.0) # #0a0a0e
	_black_cut.position = Vector2(-100, -100)
	_black_cut.size = Vector2(840, 940)
	_black_cut.visible = false
	_black_cut.z_index = 3
	add_child(_black_cut)

	# UI Layer: Dialogue Box + Skip Hint + Screen Flash/Fade
	var ui := CanvasLayer.new()
	ui.layer = 10
	add_child(ui)

	var dialogue_box := PanelContainer.new()
	dialogue_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dialogue_box.offset_left = 48
	dialogue_box.offset_right = -48
	dialogue_box.offset_top = -72
	dialogue_box.offset_bottom = -14
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.03, 0.06, 0.84)
	style.border_color = Color(0.92, 0.8, 0.42, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10)
	dialogue_box.add_theme_stylebox_override("panel", style)
	ui.add_child(dialogue_box)

	_dialogue_lbl = Label.new()
	_dialogue_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialogue_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dialogue_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_lbl.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_dialogue_lbl.add_theme_font_override("font", FONT)
	_dialogue_lbl.add_theme_font_size_override("font_size", 15)
	_dialogue_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82))
	dialogue_box.add_child(_dialogue_lbl)

	var skip_lbl := Label.new()
	skip_lbl.text = "Press SPACE to skip"
	skip_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip_lbl.offset_left = -160
	skip_lbl.offset_top = 10
	skip_lbl.offset_right = -12
	skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skip_lbl.add_theme_font_size_override("font_size", 10)
	skip_lbl.add_theme_color_override("font_color", Color(0.85, 0.82, 0.74, 0.65))
	ui.add_child(skip_lbl)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(_fade)


func _run_cutscene() -> void:
	# Scene 1: The Great Light Tree — pan upward from base of trunk to golden canopy
	_score.play()
	_start_line("Long ago, the Great Light Tree stood at the heart of the world.", 0.42)
	var s1 := create_tween().set_parallel()
	s1.tween_property(_fade, "color:a", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
	s1.tween_property(_camera, "position:y", 180.0, 6.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await get_tree().create_timer(3.4).timeout
	if _skipping:
		return
	_start_line("Its golden canopy bathed every forest and valley in endless warmth.", 0.12, 0.042)
	await s1.finished
	if _skipping:
		return
	await get_tree().create_timer(1.2).timeout
	if _skipping:
		return

	# Scene 2: Consumed by Darkness — billowing dark mist covers the whole tree, then BOOM
	_start_line("A cloaked figure raised its hand. Darkness poured from its flame.")
	_accent.stream = HEARTBEAT
	_accent.play()
	_shake_x = 1.5
	var stranger := preload("res://scripts/entities/EclipseSprite.gd").new()
	stranger.position = Vector2(710, 292)
	stranger.scale = Vector2.ONE * 0.23
	stranger.z_index = 3
	add_child(stranger)
	var s2 := create_tween().set_parallel()
	s2.tween_property(stranger, "position:x", 519.0, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	s2.tween_property(stranger, "modulate:a", 0.0, 0.8).set_delay(2.4)
	for shadow in _shadows:
		shadow.position = Vector2(479, 200)
		shadow.scale *= 0.04
		s2.tween_property(shadow, "scale", Vector2(5.2, 4.5), 2.4).set_delay(1.0)
	s2.tween_property(_shadows[0], "position", Vector2(180, 180), 2.3).set_delay(1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	s2.tween_property(_shadows[1], "position", Vector2(460, 180), 2.3).set_delay(1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	s2.tween_property(_shadows[2], "position", Vector2(320, 220), 2.3).set_delay(1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	s2.tween_property(_shadows[3], "position", Vector2(320, 120), 2.3).set_delay(1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for s in _shadows:
		s2.tween_property(s, "modulate:a", 1.0, 1.5).set_delay(1.0)
	s2.tween_property(_tree_spr, "modulate", Color(0.0, 0.0, 0.0, 0.0), 3.1).set_trans(Tween.TRANS_SINE)
	s2.tween_property(_tree_mat, "shader_parameter/pixel_size", 11.0, 3.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	s2.tween_property(_tree_mat, "shader_parameter/distortion", 0.045, 3.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	s2.tween_callback(_leaf_particles.set_emitting.bind(false)).set_delay(2.4)
	s2.tween_callback(_start_line.bind("The Great Light Tree died.", 0.0, 0.044)).set_delay(3.2)
	await s2.finished
	if _skipping:
		return
	_tree_spr.hide()
	_shake_x = 0.0
	await get_tree().create_timer(2.0).timeout
	if _skipping:
		return

	# Scene 3: BOOM — flash & 7 bright flame shards scatter
	_score.stream = SHATTER_SCORE
	_score.play()
	_start_line("The Great Light shattered into seven living flames.", 0.16, 0.041)
	_shake_x = 8.0
	_fade.color = Color(1, 1, 1, 1)
	await get_tree().create_timer(0.1).timeout
	if _skipping:
		return

	_black_cut.visible = true
	_leaf_particles.emitting = false
	_fade.color = Color(1, 1, 1, 0)
	_shake_x = 0.0
	_spawn_scatter_particles()
	await get_tree().create_timer(3.4).timeout
	if _skipping:
		return
	_start_line("Six scattered across the world. One last spark fell into the deep.")
	# Let the first sentence settle before the last spark's descending note.
	await get_tree().create_timer(1.33).timeout
	if _skipping:
		return
	_accent.stream = FALLING_EMBER
	_accent.play()
	await get_tree().create_timer(2.07).timeout
	if _skipping:
		return

	# Scene 4: Drop Into the Cave (0.4s crossfade into Level0_InitialCave)
	_skip_to_game()


func _spawn_scatter_particles() -> void:
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var glow_tex := VFXUtil.make_radial_texture(48, Color(1.0, 0.98, 0.78, 1.0), Color(1.0, 0.72, 0.12, 0.0))

	# 7 specific bright flame-shard particles scattering across the dark sky
	var dirs := [
		Vector2(-240, -120), Vector2(-165, -200), Vector2(0, -230),
		Vector2(175, -195), Vector2(245, -110), Vector2(155, 95),
		Vector2(-120, 210), # 7th spark falling toward the cave
	]
	for d in dirs:
		var shard := Node2D.new()
		shard.position = Vector2(320, 140)
		shard.z_index = 4
		add_child(shard)

		var halo := Sprite2D.new()
		halo.texture = glow_tex
		halo.material = unshaded
		halo.scale = Vector2(0.85, 0.85)
		shard.add_child(halo)

		var flame := Sprite2D.new()
		flame.texture = FLAME_TEX
		flame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		flame.material = unshaded
		flame.scale = Vector2(1.2, 1.2)
		shard.add_child(flame)

		var trail := CPUParticles2D.new()
		trail.amount = 10
		trail.lifetime = 0.55
		trail.local_coords = false
		trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		trail.emission_sphere_radius = 4.0
		trail.gravity = Vector2(0, 35)
		trail.scale_amount_min = 1.6
		trail.scale_amount_max = 3.2
		trail.color = Color(1.0, 0.88, 0.32, 0.95)
		trail.material = unshaded
		shard.add_child(trail)

		var tw := shard.create_tween().set_parallel()
		tw.tween_property(shard, "position", Vector2(320, 140) + d * 1.35, 3.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(shard, "modulate:a", 0.0, 1.4).set_delay(2.4)
		tw.finished.connect(shard.queue_free)


func _skip_to_game() -> void:
	if _skipping:
		return
	_skipping = true
	var tw := create_tween().set_parallel()
	_ink.stop()
	for voice in [_score, _accent]:
		tw.tween_property(voice, "volume_db", -60.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_fade, "color", Color(0, 0, 0, 1), 0.4).set_trans(Tween.TRANS_SINE)
	await tw.finished
	GameState.load_level(0)
