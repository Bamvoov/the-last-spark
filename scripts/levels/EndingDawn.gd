extends Node2D

const TREE_TEX := preload("res://assets/sprites/props/great_light_tree.png")
const FLAME_TEX := preload("res://assets/sprites/player/idle_1.png")
const TEX_WINGED_0 := preload("res://assets/sprites/player_winged_halo/idle.png")
const TEX_WINGED_1 := preload("res://assets/sprites/player_winged_halo/move_1.png")
const FONT := preload("res://assets/fonts/cormorant-garamond/CormorantGaramond.ttf")

const GREAT_TREE_SCORE := preload("res://assets/audio/prequel/great_light_tree.ogg")
const INK_SOUND := preload("res://assets/audio/prequel/ink.ogg")

var _score := AudioStreamPlayer.new()
var _ink := AudioStreamPlayer.new()
var _letter_delay := 0.0
var _letter_interval := 0.034
var _ink_cooldown := 0.0

var _camera: Camera2D
var _tree_layer: Node2D
var _tree_spr: Sprite2D
var _leaf_particles: CPUParticles2D
var _merge_fx: Node2D

var _sunset_pbg: ParallaxBackground
var _hero: AnimatedSprite2D
var _hero_glow: Node2D

var _dialogue_box: PanelContainer
var _dialogue_lbl: Label
var _skip_lbl: Label
var _end_panel: Control
var _fade: ColorRect

var _t := 0.0
var _merge_t := 0.0
var _dawn_t := 0.0
var _in_dawn := false
var _cutscene_done := false
var _panning_dawn := false
var _spark_pos := Vector2(120.0, 250.0)
var _glow_tex := VFXUtil.make_radial_texture(64, Color(1.0, 0.95, 0.72, 1.0), Color(1.0, 0.7, 0.14, 0.0))


func _ready() -> void:
	add_child(_score)
	if GREAT_TREE_SCORE is AudioStreamOggVorbis:
		var looping := GREAT_TREE_SCORE.duplicate() as AudioStreamOggVorbis
		looping.loop = true
		_score.stream = looping
	else:
		_score.stream = GREAT_TREE_SCORE
	_score.volume_db = -6.0

	add_child(_ink)
	_ink.stream = INK_SOUND
	_ink.volume_db = -16.0

	_build_tree_scene()
	_build_sunset_parallax()
	_build_ui()
	_run_cutscene.call_deferred()


func _exit_tree() -> void:
	if _score:
		_score.stop()
		_score.stream = null
	if _ink:
		_ink.stop()
		_ink.stream = null


func _process(delta: float) -> void:
	_t += delta
	if not _cutscene_done:
		_type_story(delta)

	if not _in_dawn:
		_merge_t += delta
		if _merge_fx:
			_merge_fx.queue_redraw()
	else:
		_dawn_t += delta
		if _panning_dawn:
			_camera.position.x += 26.0 * delta
		_spark_pos = Vector2(
			lerpf(120.0, 320.0, minf(1.0, _dawn_t * 0.22)),
			lerpf(255.0, 118.0, minf(1.0, _dawn_t * 0.22)) + sin(_dawn_t * 2.8) * 5.0
		)
		var screen_origin := _camera.position - Vector2(320.0, 180.0)
		var world_spark := screen_origin + _spark_pos
		if _hero:
			_hero.position = world_spark
		if _hero_glow:
			_hero_glow.position = world_spark
			_hero_glow.queue_redraw()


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
	if _cutscene_done:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		_skip_to_end_card()


func _build_tree_scene() -> void:
	_camera = Camera2D.new()
	_camera.position = Vector2(320.0, 520.0)
	add_child(_camera)

	_tree_layer = Node2D.new()
	add_child(_tree_layer)

	_tree_spr = Sprite2D.new()
	_tree_spr.texture = TREE_TEX
	_tree_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tree_spr.centered = false
	_tree_spr.scale = Vector2(2.0, 2.0)
	_tree_spr.modulate = Color(0.62, 0.70, 0.64, 1.0)
	_tree_layer.add_child(_tree_spr)

	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	_merge_fx = Node2D.new()
	_merge_fx.material = unshaded
	_merge_fx.z_index = 2
	_merge_fx.draw.connect(_draw_tree_merge)
	_tree_layer.add_child(_merge_fx)

	# 2x2 golden & green leaves drifting down from the restored canopy (mirrors IntroPrequel).
	var leaf_img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	leaf_img.fill(Color.WHITE)
	var leaf_tex := ImageTexture.create_from_image(leaf_img)

	_leaf_particles = CPUParticles2D.new()
	_leaf_particles.position = Vector2(320.0, 80.0)
	_leaf_particles.texture = leaf_tex
	_leaf_particles.emitting = false
	_leaf_particles.amount = 36
	_leaf_particles.lifetime = 5.5
	_leaf_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_leaf_particles.emission_rect_extents = Vector2(300.0, 140.0)
	_leaf_particles.direction = Vector2(0.15, 1.0)
	_leaf_particles.spread = 24.0
	_leaf_particles.initial_velocity_min = 18.0
	_leaf_particles.initial_velocity_max = 38.0
	_leaf_particles.gravity = Vector2(0.0, 6.0)
	_leaf_particles.z_index = 3
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.92, 0.35, 1.0), Color(0.55, 0.92, 0.42, 0.9), Color(0.35, 0.85, 0.35, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	_leaf_particles.color_ramp = grad
	_tree_layer.add_child(_leaf_particles)


func _build_sunset_parallax() -> void:
	_sunset_pbg = ParallaxBackground.new()
	_sunset_pbg.visible = false
	add_child(_sunset_pbg)

	var layers := [
		["Background.png", 0.0],
		["1.png", 0.06],
		["2.png", 0.12],
		["3.png", 0.2],
		["4.png", 0.3],
		["5.png", 0.42],
		["6.png", 0.55],
		["7.png", 0.7],
		["8.png", 0.85],
		["Foreground.png", 1.0],
	]
	for item in layers:
		var pl := ParallaxLayer.new()
		pl.motion_scale = Vector2(float(item[1]), 0.0)
		pl.motion_mirroring = Vector2(640.0, 0.0)
		_sunset_pbg.add_child(pl)

		var spr := Sprite2D.new()
		spr.texture = load("res://ParallaxSunset/Sunset/" + String(item[0]))
		spr.centered = false
		spr.scale = Vector2(2.0, 2.0) # 320x180 -> 640x360
		pl.add_child(spr)

	_hero_glow = Node2D.new()
	_hero_glow.visible = false
	_hero_glow.z_index = 4
	_hero_glow.draw.connect(_draw_hero_glow)
	add_child(_hero_glow)

	var sf := SpriteFrames.new()
	sf.add_animation("fly")
	sf.set_animation_speed("fly", 6.0)
	sf.set_animation_loop("fly", true)
	sf.add_frame("fly", TEX_WINGED_0)
	sf.add_frame("fly", TEX_WINGED_1)

	_hero = AnimatedSprite2D.new()
	_hero.sprite_frames = sf
	_hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hero.scale = Vector2(2.0, 2.0)
	_hero.position = _spark_pos
	_hero.z_index = 5
	_hero.visible = false
	_hero.play("fly")
	add_child(_hero)


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	ui.layer = 10
	add_child(ui)

	_dialogue_box = PanelContainer.new()
	_dialogue_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dialogue_box.offset_left = 48
	_dialogue_box.offset_right = -48
	_dialogue_box.offset_top = -72
	_dialogue_box.offset_bottom = -14
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.03, 0.06, 0.84)
	style.border_color = Color(0.92, 0.8, 0.42, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10)
	_dialogue_box.add_theme_stylebox_override("panel", style)
	ui.add_child(_dialogue_box)

	_dialogue_lbl = Label.new()
	_dialogue_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialogue_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dialogue_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_lbl.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_dialogue_lbl.add_theme_font_override("font", FONT)
	_dialogue_lbl.add_theme_font_size_override("font_size", 15)
	_dialogue_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82))
	_dialogue_box.add_child(_dialogue_lbl)

	_skip_lbl = Label.new()
	_skip_lbl.text = "Press SPACE to skip"
	_skip_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_skip_lbl.offset_left = -160
	_skip_lbl.offset_top = 10
	_skip_lbl.offset_right = -12
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_lbl.add_theme_font_size_override("font_size", 10)
	_skip_lbl.add_theme_color_override("font_color", Color(0.85, 0.82, 0.74, 0.65))
	ui.add_child(_skip_lbl)

	_end_panel = Control.new()
	_end_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_panel.visible = false
	_end_panel.modulate.a = 0.0
	ui.add_child(_end_panel)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.offset_left = -240
	vbox.offset_right = 240
	vbox.offset_top = -95
	vbox.offset_bottom = 95
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	_end_panel.add_child(vbox)

	var title := Label.new()
	title.text = "THE SUN IS RESTORED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", FONT)
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(1.0, 0.95, 0.7))
	title.add_theme_constant_override("outline_size", 3)
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.04, 0.85))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "The Last Spark ascended from the abyss,\ndefeated Kirmada, and returned light to the planet.\n\nSun Shards Recovered: %d / 6" % GameState.total_shards
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", FONT)
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color(1.0, 0.94, 0.84))
	sub.add_theme_constant_override("outline_size", 2)
	sub.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.06, 0.8))
	vbox.add_child(sub)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_row)

	var play_btn := Button.new()
	play_btn.text = "Play Again"
	play_btn.pressed.connect(func(): GameState.start_new_game())
	btn_row.add_child(play_btn)

	var menu_btn := Button.new()
	menu_btn.text = "Main Menu"
	menu_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn"))
	btn_row.add_child(menu_btn)

	_fade = ColorRect.new()
	_fade.color = Color(1.0, 0.98, 0.9, 1.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(_fade)


func _draw_tree_merge() -> void:
	var t := _merge_t
	var tree_heart := Vector2(320.0, 315.0)
	var rise := smoothstep(0.5, 2.5, t)
	var merge_u := smoothstep(2.3, 3.05, t)
	var blob_pos := Vector2(320.0, lerpf(620.0, tree_heart.y, rise))
	var glow_color := Color(1.0, 0.82, 0.30)

	if t < 3.15:
		var fade_out := 1.0 - smoothstep(2.9, 3.15, t)
		var orbit_r := lerpf(58.0, 0.0, merge_u)
		for i in 6:
			var ang := TAU * float(i) / 6.0 + t * 2.4 + merge_u * 4.0
			var p := blob_pos + Vector2.from_angle(ang) * orbit_r
			_merge_fx.draw_texture_rect(_glow_tex, Rect2(p - Vector2.ONE * 16.0, Vector2.ONE * 32.0), false, Color(glow_color, 0.72 * fade_out))
			_merge_fx.draw_texture_rect(FLAME_TEX, Rect2(p - Vector2(6, 6), Vector2(12, 12)), false, Color(1.0, 0.94, 0.65, fade_out))
		var core_r := lerpf(26.0, 54.0, merge_u) * fade_out
		_merge_fx.draw_texture_rect(_glow_tex, Rect2(blob_pos - Vector2.ONE * core_r, Vector2.ONE * core_r * 2.0), false, Color(1.0, 0.92, 0.55, 0.85 * fade_out))
		_merge_fx.draw_texture_rect(FLAME_TEX, Rect2(blob_pos - Vector2(10, 10), Vector2(20, 20)), false, Color(1.0, 0.98, 0.82, fade_out))

	if t >= 2.95:
		var pulse_u := smoothstep(2.95, 4.4, t)
		var ring_r := 360.0 * pulse_u
		_merge_fx.draw_arc(tree_heart, ring_r, 0.0, TAU, 72, Color(1.0, 0.96, 0.72, (1.0 - pulse_u) * 0.75), 3.0)
		_merge_fx.draw_texture_rect(_glow_tex, Rect2(tree_heart - Vector2.ONE * (80.0 + pulse_u * 60.0), Vector2.ONE * (160.0 + pulse_u * 120.0)), false, Color(1.0, 0.92, 0.55, 0.35 * (1.0 - pulse_u * 0.4)))


func _draw_hero_glow() -> void:
	_hero_glow.draw_circle(Vector2.ZERO, 26.0, Color(1.0, 0.85, 0.35, 0.28))
	_hero_glow.draw_circle(Vector2.ZERO, 14.0, Color(1.0, 0.96, 0.75, 0.36))


func _run_cutscene() -> void:
	# Scene 1: The seven flames unite and merge into the Great Light Tree as the camera pans up.
	_score.play()
	_start_line("At last, the seven flames returned to the heart of the Great Light Tree.", 0.35)
	var s1 := create_tween().set_parallel()
	s1.tween_property(_fade, "color:a", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	s1.tween_property(_camera, "position:y", 180.0, 7.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	await get_tree().create_timer(2.95).timeout
	if _cutscene_done:
		return
	SoundFX.play_shard()
	_leaf_particles.emitting = true
	var tree_lit := create_tween()
	tree_lit.tween_property(_tree_spr, "modulate", Color.WHITE, 1.4).set_trans(Tween.TRANS_SINE)

	await get_tree().create_timer(0.95).timeout
	if _cutscene_done:
		return
	_start_line("Greenery swept across the valleys, and the shadows faded into morning light.", 0.1, 0.04)

	await s1.finished
	if _cutscene_done:
		return
	await get_tree().create_timer(1.2).timeout
	if _cutscene_done:
		return

	# Scene 2: Crossfade into the Dawn Horizon with the soaring Winged Spark.
	var fade_mid := create_tween()
	fade_mid.tween_property(_fade, "color:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	await fade_mid.finished
	if _cutscene_done:
		return

	_switch_to_dawn_world()
	_start_line("The sun rose once more over a living world—and the Last Spark rested in the dawn.", 0.2, 0.038)
	SoundFX.play_victory()

	var fade_in_dawn := create_tween()
	fade_in_dawn.tween_property(_fade, "color:a", 0.0, 0.85).set_trans(Tween.TRANS_SINE)
	await fade_in_dawn.finished
	if _cutscene_done:
		return

	await get_tree().create_timer(4.6).timeout
	if _cutscene_done:
		return

	# Scene 3: Reveal "THE SUN IS RESTORED" card over the live dawn sky.
	_reveal_end_card()


func _switch_to_dawn_world() -> void:
	_in_dawn = true
	_panning_dawn = true
	_dawn_t = 0.0
	_tree_layer.visible = false
	_sunset_pbg.visible = true
	_hero.visible = true
	_hero_glow.visible = true
	_camera.position = Vector2(320.0, 180.0)


func _reveal_end_card() -> void:
	if _cutscene_done:
		return
	_cutscene_done = true
	_ink.stop()
	_end_panel.visible = true
	var tw := create_tween().set_parallel()
	tw.tween_property(_dialogue_box, "modulate:a", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_skip_lbl, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_end_panel, "modulate:a", 1.0, 0.9).set_delay(0.25).set_trans(Tween.TRANS_SINE)
	await tw.finished
	_dialogue_box.visible = false
	_skip_lbl.visible = false


func _skip_to_end_card() -> void:
	if _cutscene_done:
		return
	_switch_to_dawn_world()
	_dawn_t = 5.0
	_fade.color.a = 0.0
	_dialogue_box.visible = false
	_skip_lbl.visible = false
	_end_panel.visible = true
	_end_panel.modulate.a = 1.0
	SoundFX.play_victory()
	_cutscene_done = true
	_ink.stop()
