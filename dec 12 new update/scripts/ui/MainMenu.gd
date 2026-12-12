extends Control

@onready var _title: Label = $Title
@onready var _prompt: Label = $StartPrompt

var _starting := false


func _ready() -> void:
	_title.modulate.a = 0.0
	_prompt.modulate.a = 0.0

	var reveal := create_tween().set_trans(Tween.TRANS_SINE)
	reveal.tween_property(_title, "modulate:a", 1.0, 0.95).set_ease(Tween.EASE_OUT)
	reveal.tween_property(_prompt, "modulate:a", 1.0, 0.55)
	var blink := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	blink.tween_interval(1.5)
	blink.tween_property(_prompt, "modulate:a", 0.2, 1.35)
	blink.tween_property(_prompt, "modulate:a", 1.0, 1.35)


func _input(event: InputEvent) -> void:
	if _starting or not event is InputEventKey or not event.pressed or event.echo:
		return
	_starting = true
	get_viewport().set_input_as_handled()
	GameState.start_new_game()
