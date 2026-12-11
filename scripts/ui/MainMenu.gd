extends Control

var _t: float = 0.0


func _ready() -> void:
	$CenterBox/PlayBtn.pressed.connect(func(): GameState.start_new_game())
	$CenterBox/QuitBtn.pressed.connect(func(): get_tree().quit())


func _process(delta: float) -> void:
	_t += delta
	$GlowOrb.position = Vector2(320 + cos(_t * 1.1) * 14.0, 62 + sin(_t * 2.2) * 5.0)
	$GlowOrb.queue_redraw()
