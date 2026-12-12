extends Area2D

const TEX_PEDESTAL := preload("res://assets/sprites/props/light_sword_pedestal.png")
const TEX_STONE_ONLY := preload("res://assets/sprites/props/stone_mound.png")

@onready var sprite: Sprite2D = $Sprite2D
@onready var point_light: PointLight2D = $PointLight2D
@onready var idle_particles: CPUParticles2D = $IdleParticles

var _claimed: bool = false
var _t: float = 0.0


func _ready() -> void:
	if GameState.has_light_sword:
		_claimed = true
		sprite.texture = TEX_STONE_ONLY
		point_light.energy = 0.0
		idle_particles.emitting = false
		monitoring = false
		return
	sprite.texture = TEX_PEDESTAL
	point_light.texture = VFXUtil.make_radial_texture(160, Color(1.0, 0.9, 0.35, 1.0), Color(1.0, 0.65, 0.05, 0.0))
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	if not _claimed:
		point_light.energy = 1.2 + sin(_t * 4.2) * 0.25


func _on_body_entered(body: Node2D) -> void:
	if _claimed or not body.is_in_group("player"):
		return
	_claimed = true
	set_deferred("monitoring", false)
	_play_claim_sequence(body)


func _play_claim_sequence(player: Node2D) -> void:
	GameState.has_light_sword = true
	if player.has_method("unlock_sword"):
		player.unlock_sword()
	if player.has_method("shake_camera"):
		player.shake_camera(5.5)

	SoundFX.play_shard()
	SoundFX.play_slash()
	sprite.texture = TEX_STONE_ONLY
	idle_particles.emitting = false

	# Fade out pedestal light
	var light_tw := create_tween()
	light_tw.tween_property(point_light, "energy", 0.0, 0.45)

	# Yellow glow particles burst
	var glow_burst := CPUParticles2D.new()
	glow_burst.global_position = global_position + Vector2(0, -10)
	glow_burst.texture = VFXUtil.make_radial_texture(32, Color(1.0, 0.98, 0.65, 1.0), Color(1.0, 0.8, 0.1, 0.0))
	glow_burst.emitting = true
	glow_burst.one_shot = true
	glow_burst.explosiveness = 0.92
	glow_burst.amount = 34
	glow_burst.lifetime = 0.85
	glow_burst.spread = 180.0
	glow_burst.initial_velocity_min = 45.0
	glow_burst.initial_velocity_max = 175.0
	glow_burst.gravity = Vector2(0, -35)
	glow_burst.scale_amount_min = 0.45
	glow_burst.scale_amount_max = 1.15
	glow_burst.color = Color(1.0, 0.9, 0.25, 0.95)
	get_parent().add_child(glow_burst)
	glow_burst.finished.connect(glow_burst.queue_free)

	VFXUtil.spawn_burst(get_parent(), global_position + Vector2(0, -10), Color(1.0, 0.92, 0.3), 24, 145.0)

	# Full-screen golden-white flash animation
	var flash_layer := CanvasLayer.new()
	flash_layer.layer = 10
	get_tree().current_scene.add_child(flash_layer)

	var flash_rect := ColorRect.new()
	flash_rect.color = Color(1.0, 0.95, 0.62, 0.92)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_layer.add_child(flash_rect)

	var tw := flash_layer.create_tween()
	tw.tween_property(flash_rect, "color:a", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.finished.connect(flash_layer.queue_free)

	GameState.show_message("Light Blade claimed! Press J or Left-Click to Slash!")
