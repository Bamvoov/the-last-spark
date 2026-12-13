extends Sprite2D

var _pulse_time := 0.0


func _ready() -> void:
	texture = VFXUtil.make_radial_texture(32, Color(1.0, 0.32, 0.28, 1.0), Color(0.9, 0.01, 0.025, 0.0))
	var glow_material := CanvasItemMaterial.new()
	glow_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	glow_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = glow_material
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func update_eyes(delta: float, offset: Vector2, facing_left: bool, intensity: float) -> void:
	_pulse_time += delta
	position = Vector2(-offset.x if facing_left else offset.x, offset.y)
	var strength := 0.92 + sin(_pulse_time * 3.5) * 0.08
	scale = Vector2.ONE * (0.43 + intensity * 0.13)
	modulate = Color(strength + intensity * 0.6, 0.52, 0.54, 0.85)
