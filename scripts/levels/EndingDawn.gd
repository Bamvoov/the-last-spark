extends Node2D

const TEX_WINGED_0 := preload("res://assets/sprites/player_winged_halo/idle.png")
const TEX_WINGED_1 := preload("res://assets/sprites/player_winged_halo/move_1.png")

var _t: float = 0.0
var _spark_pos: Vector2 = Vector2(120, 250)
var _hero: AnimatedSprite2D


func _ready() -> void:
	SoundFX.play_victory()
	_build_sunset_parallax()
	_build_hero()
	_build_ui()


func _build_hero() -> void:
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
	_hero.play("fly")
	add_child(_hero)


func _build_sunset_parallax() -> void:
	var pbg := ParallaxBackground.new()
	add_child(pbg)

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
		pbg.add_child(pl)

		var spr := Sprite2D.new()
		spr.texture = load("res://ParallaxSunset/Sunset/" + String(item[0]))
		spr.centered = false
		spr.scale = Vector2(2.0, 2.0) # 320x180 -> 640x360
		pl.add_child(spr)


func _build_ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.offset_left = -220
	vbox.offset_right = 220
	vbox.offset_top = -90
	vbox.offset_bottom = 90
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	cl.add_child(vbox)

	var title := Label.new()
	title.text = "THE SUN IS RESTORED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1.0, 0.95, 0.7))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "The Last Spark ascended from the abyss,\nshattered the Umbral Eclipse, and returned light to the planet.\n\nSun Shards Recovered: %d / 6" % GameState.total_shards
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(1.0, 0.92, 0.82))
	vbox.add_child(sub)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	var play_btn := Button.new()
	play_btn.text = "Play Again"
	play_btn.pressed.connect(func(): GameState.start_new_game())
	btn_row.add_child(play_btn)

	var menu_btn := Button.new()
	menu_btn.text = "Main Menu"
	menu_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn"))
	btn_row.add_child(menu_btn)


func _process(delta: float) -> void:
	_t += delta
	_spark_pos = Vector2(
		lerpf(120.0, 320.0, minf(1.0, _t * 0.2)),
		lerpf(260.0, 115.0, minf(1.0, _t * 0.2)) + sin(_t * 3.0) * 6.0
	)
	if _hero:
		_hero.position = _spark_pos
	queue_redraw()


func _draw() -> void:
	draw_circle(_spark_pos, 26.0, Color(1.0, 0.85, 0.35, 0.28))
	draw_circle(_spark_pos, 14.0, Color(1.0, 0.96, 0.75, 0.36))
