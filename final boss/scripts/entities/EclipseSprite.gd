extends AnimatedSprite2D

const CLOAK := preload("res://assets/sprites/enemies/eclipse/cloaked.png")
const UNBOUND := preload("res://assets/sprites/enemies/eclipse/unbound.png")
const SHADER := preload("res://shaders/eclipse.gdshader")


func _init() -> void:
	var frames := SpriteFrames.new()
	for pose in [&"cloaked", &"unbound"]:
		frames.add_animation(pose)
		frames.set_animation_speed(pose, 6.0 if pose == &"cloaked" else 8.0)
		for i in 6:
			var cell := AtlasTexture.new()
			cell.atlas = CLOAK if pose == &"cloaked" else UNBOUND
			cell.region = Rect2(roundf(i % 3 * 2336.0 / 3) + 10, floori(i / 3.0) * 876 + 48, 758, 810)
			cell.filter_clip = true
			frames.add_frame(pose, cell)
	sprite_frames = frames
	var ink := ShaderMaterial.new()
	ink.shader = SHADER
	ink.set_shader_parameter("dissolve", 0.0)
	material = ink
	offset.y = -398
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	flip_h = true
	play(&"cloaked")
