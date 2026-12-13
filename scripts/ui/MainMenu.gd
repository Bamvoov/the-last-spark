extends Control

@onready var _title: Label = $Title
@onready var _prompt: Label = $StartPrompt

var _starting := false
var _music: AudioStreamPlayer


func _ready() -> void:
	_setup_menu_music()
	_title.modulate.a = 0.0
	_prompt.modulate.a = 0.0

	var reveal := create_tween().set_trans(Tween.TRANS_SINE)
	reveal.tween_property(_title, "modulate:a", 1.0, 0.95).set_ease(Tween.EASE_OUT)
	reveal.tween_property(_prompt, "modulate:a", 1.0, 0.55)
	var blink := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	blink.tween_interval(1.5)
	blink.tween_property(_prompt, "modulate:a", 0.2, 1.35)
	blink.tween_property(_prompt, "modulate:a", 1.0, 1.35)

	_build_level_hop_bar()


func _setup_menu_music() -> void:
	var music_stream := load("res://assets/audio/menu_theme.mp3") as AudioStreamMP3
	if not music_stream:
		return
	music_stream.loop = true
	_music = AudioStreamPlayer.new()
	_music.stream = music_stream
	_music.volume_db = -18.0
	add_child(_music)
	_music.play()
	create_tween().tween_property(_music, "volume_db", -4.0, 0.8).set_trans(Tween.TRANS_SINE)


func _exit_tree() -> void:
	if _music:
		_music.stop()
		_music.stream = null


func _build_level_hop_bar() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bar.offset_left = -460
	bar.offset_top = 10
	bar.offset_right = -10
	bar.offset_bottom = 34
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_theme_constant_override("separation", 4)
	add_child(bar)

	var entries := [
		["1: Prequel", -1],
		["2: Lv0 Cave", 0],
		["3: Lv1 Forest", 1],
		["4: Lv2 Mountains", 2],
		["5: Lv3 Boss", 3],
		["6: Dawn", 4],
	]
	for entry in entries:
		var btn := Button.new()
		btn.text = entry[0]
		btn.add_theme_font_size_override("font_size", 9)
		btn.focus_mode = Control.FOCUS_NONE
		var target_idx: int = entry[1]
		btn.pressed.connect(func(): _hop_to(target_idx))
		bar.add_child(btn)


func _hop_to(idx: int) -> void:
	if _starting:
		return
	_starting = true
	if idx < 0:
		GameState.start_new_game()
	else:
		GameState.has_light_sword = idx >= 2
		GameState.has_light_strike = idx >= 2
		GameState.has_winter_form = idx >= 2
		GameState.player_evolution = (
			GameState.PlayerEvolution.WINGED_HALO if idx >= 4
			else (GameState.PlayerEvolution.HALO if idx == 3 else GameState.PlayerEvolution.BASE)
		)
		GameState.load_level(idx)


func _input(event: InputEvent) -> void:
	if _starting or not event is InputEventKey or not event.pressed or event.echo:
		return
	var hop_keys := {
		KEY_1: -1, KEY_2: 0, KEY_3: 1,
		KEY_4: 2, KEY_5: 3, KEY_6: 4,
	}
	if hop_keys.has(event.keycode):
		get_viewport().set_input_as_handled()
		_hop_to(hop_keys[event.keycode])
		return
	_starting = true
	get_viewport().set_input_as_handled()
	GameState.start_new_game()
