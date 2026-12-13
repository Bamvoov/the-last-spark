class_name VFXUtil
extends RefCounted


static func make_radial_texture(size: int = 128, inner: Color = Color(1, 1, 1, 1), outer: Color = Color(1, 1, 1, 0)) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([inner, Color(inner.r, inner.g, inner.b, inner.a * 0.45), outer])
	grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var tex := GradientTexture2D.new()
	tex.width = size
	tex.height = size
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	return tex


static func spawn_burst(parent: Node, pos: Vector2, color: Color, count: int = 14, speed: float = 110.0) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = count
	p.lifetime = 0.42
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 120)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.5
	p.color = color
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	return p
