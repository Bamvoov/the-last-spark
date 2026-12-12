extends Control

var _t: float = 0.0
var _started: bool = false

@onready var press_label: Label = $PressLabel
@onready var title_label: Label = $TitleLabel


func _ready() -> void:
	press_label.modulate.a = 0.0


func _process(delta: float) -> void:
	_t += delta
	if _t > 0.25:
		press_label.modulate.a = 0.45 + 0.5 * (0.5 + 0.5 * sin(_t * 3.2))
	title_label.modulate = Color(1.0, 0.94 + sin(_t * 2.0) * 0.04, 0.72 + sin(_t * 2.0) * 0.08, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if _started or _t < 0.25:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_begin()
	elif event is InputEventMouseButton and event.pressed:
		_begin()


func _begin() -> void:
	_started = true
	SoundFX.play_portal()
	GameState.start_new_game()
