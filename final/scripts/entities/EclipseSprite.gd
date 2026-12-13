extends AnimatedSprite2D

const SHADER := preload("res://shaders/eclipse.gdshader")


func _init() -> void:
	var ink := ShaderMaterial.new()
	ink.shader = SHADER
	ink.set_shader_parameter("dissolve", 0.0)
	material = ink
	offset.y = -398
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	flip_h = true
