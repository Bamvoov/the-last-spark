extends Area2D

signal struggle_updated(progress: float, flicker: float)
signal extracted

const OverlayScene := preload("res://sword animation/AbilityAcquireOverlay.tscn")
const TEX_PEDESTAL := preload("res://assets/sprites/props/light_sword_pedestal.png")
const TEX_STONE_ONLY := preload("res://assets/sprites/props/stone_mound.png")

enum PullState { IDLE, FAILED_ONCE, PULLING, EXTRACTED }

var state: PullState = PullState.IDLE
var pull_progress: float = 0.0
var _player: CharacterBody2D = null
var _t: float = 0.0
var _idle_since_pull: float = 0.0
var _spark_cd: float = 0.0
var _sword_lift: float = 0.0
var _sword_jitter: Vector2 = Vector2.ZERO
var _sword_tilt_offset: float = 0.0
var _fail_kick: float = 0.0
var _flicker_val: float = 1.0
var _prompt_glow_dim: bool = false

@onready var _sword_node: Node2D = $SwordVisual
@onready var _prompt_node: Node2D = $PromptE
@onready var _light: PointLight2D = $PointLight2D
@onready var _halo: Sprite2D = $GlowHalo


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_prompt_node.visible = false

	# Display light_sword_pedestal.png cleanly over the pedestal node
	var rock_vis := get_node_or_null("RockPedestal")
	if rock_vis:
		rock_vis.visible = false
	_sword_node.visible = false
	var sprite := Sprite2D.new()
	sprite.name = "PedestalSprite"
	sprite.texture = TEX_PEDESTAL
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = Vector2(0, -20)
	sprite.scale = Vector2(2.0, 2.0)
	add_child(sprite)

	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_sword_node.material = unshaded
	_prompt_node.material = unshaded
	_halo.material = unshaded
	_halo.texture = VFXUtil.make_radial_texture(96, Color(1.0, 0.88, 0.42, 0.65), Color(1.0, 0.58, 0.12, 0.0))
	_light.texture = VFXUtil.make_radial_texture(140, Color(1.0, 0.9, 0.55, 1.0), Color(1.0, 0.58, 0.12, 0.0))


func _process(delta: float) -> void:
	_t += delta
	if state == PullState.EXTRACTED:
		return

	if _fail_kick > 0.0:
		_fail_kick = maxf(0.0, _fail_kick - delta * 4.5)

	if _spark_cd > 0.0:
		_spark_cd -= delta

	var interacting := false
	if _player != null and is_instance_valid(_player):
		if Input.is_action_just_pressed("interact"):
			_handle_interact_press()
			interacting = true
		elif state != PullState.IDLE and Input.is_action_pressed("interact"):
			_handle_interact_hold(delta)
			interacting = true

	if state == PullState.PULLING:
		if not interacting:
			_idle_since_pull += delta
			if _idle_since_pull > 0.35:
				pull_progress = maxf(0.0, pull_progress - delta * 0.24)
				if pull_progress <= 0.01:
					_player.set_pull_locked(false)
					state = PullState.FAILED_ONCE
		else:
			_idle_since_pull = 0.0

	_update_visual_juice(delta)


func _handle_interact_press() -> void:
	if state == PullState.IDLE:
		# First attempt: try to pull, fail, and trigger glowing/dimming [E] cue
		state = PullState.FAILED_ONCE
		_prompt_glow_dim = true
		_fail_kick = 1.0
		_sword_lift = 3.0
		_player.pulse_pull_tug(0.7)
		_player.shake_camera(3.0)
		SoundFX.play_hit()
		VFXUtil.spawn_burst(get_parent(), global_position + Vector2(0, -10), Color(0.85, 0.8, 0.72), 8, 70.0)
		GameState.show_message("It won't budge yet... Keep pulling!")
		return

	state = PullState.PULLING
	_player.set_pull_locked(true)
	_idle_since_pull = 0.0
	pull_progress = minf(1.0, pull_progress + 0.24)
	_player.pulse_pull_tug(1.0)
	_player.shake_camera(3.2 + pull_progress * 4.5)
	SoundFX.play_hit()
	VFXUtil.spawn_burst(get_parent(), global_position + Vector2(0, -8), Color(1.0, 0.88, 0.42), 10, 95.0)
	if pull_progress >= 1.0:
		_complete_extraction()


func _handle_interact_hold(delta: float) -> void:
	state = PullState.PULLING
	_player.set_pull_locked(true)
	_idle_since_pull = 0.0
	pull_progress = minf(1.0, pull_progress + delta * 0.48)
	_player.shake_camera(2.4 + pull_progress * 4.6)
	if _spark_cd <= 0.0:
		_spark_cd = lerpf(0.18, 0.08, pull_progress)
		_player.pulse_pull_tug(0.6 + pull_progress * 0.5)
		SoundFX.play_hit()
		VFXUtil.spawn_burst(get_parent(), global_position + Vector2(0, -8), Color(1.0, 0.85, 0.35), 6, 80.0)
	if pull_progress >= 1.0:
		_complete_extraction()


func _update_visual_juice(_delta: float) -> void:
	var target_lift := pull_progress * 11.0 + _fail_kick * 3.0
	_sword_lift = lerpf(_sword_lift, target_lift, 0.35)

	var shake_mag := pull_progress * 2.6 + _fail_kick * 1.8
	_sword_jitter = Vector2(
		sin(_t * 54.0) * shake_mag,
		cos(_t * 62.0) * shake_mag * 0.5
	)
	_sword_tilt_offset = sin(_t * 42.0) * (pull_progress * 0.14 + _fail_kick * 0.08)

	var ped_spr := get_node_or_null("PedestalSprite") as Sprite2D
	if ped_spr:
		ped_spr.position = _sword_jitter * 0.6
		ped_spr.position.y -= 20.0 + _sword_lift * 0.25
		ped_spr.rotation = _sword_tilt_offset * 0.5
	else:
		_sword_node.position = Vector2(0, -_sword_lift) + _sword_jitter
		_sword_node.rotation = _sword_tilt_offset
		_sword_node.queue_redraw()

	# Flicker ramps up during active pulling
	if state == PullState.PULLING and pull_progress > 0.12:
		var pulse_flicker := sin(_t * (26.0 + pull_progress * 32.0)) * 0.5 + 0.5
		var jitter_flicker := 0.45 + 0.65 * pulse_flicker
		if int(_t * 28.0) % 5 == 0:
			jitter_flicker *= 0.48
		_flicker_val = lerpf(1.0, jitter_flicker, clampf(pull_progress * 1.1, 0.0, 1.0))
	else:
		_flicker_val = lerpf(_flicker_val, 1.0, 0.25)

	_light.energy = (1.1 + sin(_t * 4.0) * 0.15 + pull_progress * 0.8) * _flicker_val
	_halo.modulate.a = (0.72 + sin(_t * 3.6) * 0.12 + pull_progress * 0.25) * _flicker_val
	_halo.scale = Vector2.ONE * (1.0 + pull_progress * 0.35)
	struggle_updated.emit(pull_progress, _flicker_val)

	# [E] prompt glow & dim cue
	_prompt_node.visible = _player != null and state != PullState.EXTRACTED
	if _prompt_node.visible:
		_prompt_node.position = Vector2(0, -48.0 + sin(_t * 3.8) * 2.2)
		if _prompt_glow_dim:
			var wave := 0.5 + 0.5 * sin(_t * 7.5)
			_prompt_node.modulate = Color(1.0, lerpf(0.72, 0.98, wave), lerpf(0.32, 0.72, wave), lerpf(0.28, 1.0, wave))
			_prompt_node.scale = Vector2.ONE * lerpf(0.92, 1.14, wave)
		else:
			_prompt_node.modulate = Color(1.0, 0.96, 0.82, 0.9)
			_prompt_node.scale = Vector2.ONE
		_prompt_node.queue_redraw()


func _complete_extraction() -> void:
	state = PullState.EXTRACTED
	_prompt_node.visible = false

	# Display light_sword_pedestal.png cleanly over the pedestal node
	var rock_vis := get_node_or_null("RockPedestal")
	if rock_vis:
		rock_vis.visible = false
	_sword_node.visible = false
	var sprite := Sprite2D.new()
	sprite.name = "PedestalSprite"
	sprite.texture = TEX_PEDESTAL
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = Vector2(0, -20)
	sprite.scale = Vector2(2.0, 2.0)
	add_child(sprite)
	_flicker_val = 1.0
	struggle_updated.emit(1.0, 1.0)

	if _player and is_instance_valid(_player):
		_player.set_pull_locked(false)
		_player.shake_camera(9.0)
		_player.transform_from_blob()

	SoundFX.play_shard()
	SoundFX.play_victory()
	GameState.has_light_strike = true
	VFXUtil.spawn_burst(get_parent(), global_position + Vector2(0, -18), Color(1.0, 0.94, 0.5), 32, 180.0)

	var ped_spr := get_node_or_null("PedestalSprite") as Sprite2D
	if ped_spr:
		ped_spr.texture = TEX_STONE_ONLY
		ped_spr.position = Vector2(0, -20)
		ped_spr.rotation = 0.0
	var lift := create_tween().set_parallel()
	lift.tween_property(_sword_node, "position:y", -44.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	lift.tween_property(_sword_node, "modulate:a", 0.0, 0.32)
	lift.tween_property(_halo, "modulate:a", 0.0, 0.28)
	lift.tween_property(_light, "energy", 0.0, 0.28)
	await lift.finished

	extracted.emit()
	var overlay := OverlayScene.instantiate()
	get_tree().current_scene.add_child(overlay)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player = body as CharacterBody2D


func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		if _player and state == PullState.PULLING:
			_player.set_pull_locked(false)
		_player = null
