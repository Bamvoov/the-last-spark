extends CanvasLayer

signal dismissed

var _t: float = 0.0
var _armed: bool = false
var _closing: bool = false

@onready var _root_ctrl: Control = $Root
@onready var _icon_node: Node2D = $Root/CenterVBox/IconHolder/SwordEmblem
@onready var _continue_lbl: Label = $Root/CenterVBox/ContinueLabel


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_root_ctrl.modulate.a = 0.0
	_continue_lbl.modulate.a = 0.0

	var fade_in := create_tween()
	fade_in.tween_property(_root_ctrl, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE)
	fade_in.tween_interval(0.45)
	fade_in.tween_callback(func(): _armed = true)


func _process(delta: float) -> void:
	_t += delta
	_icon_node.position.y = 28.0 + sin(_t * 2.4) * 3.0
	_icon_node.queue_redraw()
	if _armed and not _closing:
		_continue_lbl.modulate.a = 0.55 + 0.35 * sin(_t * 3.5)
		if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("attack_short"):
			_close()


func _close() -> void:
	_closing = true
	SoundFX.play_portal()
	var fade_out := create_tween()
	fade_out.tween_property(_root_ctrl, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_SINE)
	await fade_out.finished
	get_tree().paused = false
	dismissed.emit()
	queue_free()
