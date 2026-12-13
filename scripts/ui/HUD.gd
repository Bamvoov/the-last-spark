extends CanvasLayer

@onready var hearts: Control = $MarginContainer/TopRow/LeftBox/Hearts
@onready var magic_bar: Control = $MarginContainer/TopRow/LeftBox/MagicBar
@onready var shard_label: Label = $MarginContainer/TopRow/LeftBox/ShardLabel
@onready var level_label: Label = $MarginContainer/TopRow/RightBox/LevelLabel
@onready var msg_label: Label = $MessageLabel
@onready var boss_box: VBoxContainer = $BossBox
@onready var boss_name_label: Label = $BossBox/BossName
@onready var boss_bar: ProgressBar = $BossBox/BossBar
@onready var pause_panel: PanelContainer = $PausePanel

var _hint := Label.new()
var _hint_tween: Tween
var _msg_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.visible = false
	boss_box.visible = false
	msg_label.modulate.a = 0.0

	hearts.draw.connect(_draw_hearts)
	GameState.stats_changed.connect(_refresh)
	GameState.magic_changed.connect(_on_magic_changed)
	GameState.shard_collected.connect(_on_shard_collected)
	GameState.boss_started.connect(_on_boss_started)
	GameState.boss_hp_changed.connect(_on_boss_hp_changed)
	GameState.boss_defeated.connect(_on_boss_defeated)
	GameState.message_shown.connect(_on_message)

	$PausePanel/VBox/ResumeBtn.pressed.connect(_toggle_pause)
	$PausePanel/VBox/RestartBtn.pressed.connect(func():
		get_tree().paused = false
		GameState.restart_current_level()
	)
	$PausePanel/VBox/MenuBtn.pressed.connect(func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
	)

	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.add_theme_color_override("font_color", Color("fff2c7"))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("0b0914ed")
	panel.border_color = Color("deb963ba")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(5)
	panel.set_content_margin_all(7)
	_hint.add_theme_stylebox_override("normal", panel)
	add_child(_hint)
	move_child(_hint, pause_panel.get_index())
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.grow_vertical = Control.GROW_DIRECTION_END
	_hint.offset_bottom = 56
	_hint.offset_top = 56
	_hint.hide()
	_refresh()


func show_hint(text: String) -> void:
	if _hint_tween:
		_hint_tween.kill()
	_hint.text = text
	_hint.reset_size()
	_hint.modulate.a = 0.0
	_hint.show()
	_hint_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_hint_tween.tween_property(_hint, "modulate:a", 1.0, 0.12)
	_hint_tween.tween_interval(1.88)
	_hint_tween.tween_property(_hint, "modulate:a", 0.0, 0.32)
	_hint_tween.tween_callback(_hint.hide)


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("pause"):
		_toggle_pause()

	if _msg_timer > 0.0:
		_msg_timer -= delta
		if _msg_timer < 0.6:
			msg_label.modulate.a = maxf(0.0, _msg_timer / 0.6)


func _toggle_pause() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	pause_panel.visible = paused


func _refresh() -> void:
	var is_intro := GameState.current_level_index == 0
	$MarginContainer.visible = not is_intro
	magic_bar.visible = not is_intro and GameState.has_soul_beam
	magic_bar.set_magic(GameState.magic_charges, GameState.magic_max_charges, GameState.magic_recharge_progress)
	$MarginContainer/TopRow/RightBox/ControlsHint.visible = GameState.current_level_index != 2
	$MarginContainer/TopRow/RightBox/ControlsHint.text = (
		"A/D Move | R Retry"
		if is_intro
		else ("A/D Move | W/Space Jump x2 | Shift Dash | J Slash | Q Beam | R Retry" if GameState.has_soul_beam else "A/D Move | W/Space Jump x2 | Shift Dash | J Slash | R Retry")
	)
	hearts.queue_redraw()
	shard_label.text = "SHARDS: %d" % GameState.total_shards
	level_label.text = GameState.LEVEL_NAMES[GameState.current_level_index]


# Each pixel row spans two mirrored halves, filled from the left.
const HEART_ROWS := [" ##  ## ", "########", "########", "########", " ###### ", "  ####  ", "   ##   "]

func _draw_hearts() -> void:
	for i in range(5):
		var fill := clampf(GameState.hp - i, 0.0, 1.0)
		for y in HEART_ROWS.size():
			for x in 8:
				if HEART_ROWS[y][x] == " ":
					continue
				var pos := Vector2(i * 20 + x * 2, y * 2)
				var color := Color("493d50")
				if x < fill * 8:
					color = Color("ffe576") if y < 4 else Color("ffaf36")
					if y == 1 and (x == 1 or x == 2 or x == 5):
						color = Color("fffbe1")
				hearts.draw_rect(Rect2(pos + Vector2(0, 2), Vector2(2, 2)), Color("170f21"))
				hearts.draw_rect(Rect2(pos, Vector2(2, 2)), color)


func _on_magic_changed(charges: int, max_c: int, progress: float) -> void:
	magic_bar.visible = GameState.current_level_index != 0 and GameState.has_soul_beam
	magic_bar.set_magic(charges, max_c, progress)


func _on_shard_collected(_lvl: int, _req: int, _tot: int) -> void:
	_refresh()


func _on_boss_started(bname: String, max_hp: int) -> void:
	boss_name_label.text = bname
	boss_bar.max_value = max_hp
	boss_bar.value = max_hp
	boss_box.visible = true


func animate_boss_reveal() -> void:
	boss_box.modulate.a = 0.0
	boss_bar.set_value_no_signal(0.0)
	var reveal := create_tween().set_parallel()
	reveal.tween_property(boss_box, "modulate:a", 1.0, 0.42)
	reveal.tween_property(boss_bar, "value", boss_bar.max_value, 0.95).set_trans(Tween.TRANS_SINE)


func _on_boss_hp_changed(hp: int, max_hp: int) -> void:
	boss_bar.max_value = max_hp
	boss_bar.value = hp


func _on_boss_defeated() -> void:
	boss_box.visible = false


func _on_message(text: String) -> void:
	msg_label.text = text
	msg_label.modulate.a = 1.0
	_msg_timer = 3.0
