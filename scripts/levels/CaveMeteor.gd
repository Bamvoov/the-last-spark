extends Node2D

const SKY_TOP := -1560.0

var _trail := Line2D.new()
var _embers := CPUParticles2D.new()


func _ready() -> void:
	z_index = -1
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded

	var far_rim := Polygon2D.new()
	far_rim.polygon = PackedVector2Array([
		Vector2(-500, -208), Vector2(-315, -175), Vector2(-236, -222),
		Vector2(-168, -179), Vector2(-114, -153), Vector2(-70, -82),
		Vector2(-105, 1), Vector2(-500, 1),
	])
	far_rim.vertex_colors = PackedColorArray([
		Color("#090e1d"), Color("#090e1d"), Color("#090e1d"),
		Color("#090e1d"), Color("#090e1d"), Color("#060810"), Color.BLACK, Color.BLACK,
	])
	far_rim.use_parent_material = true
	add_child(far_rim)

	var near_rim := Polygon2D.new()
	near_rim.polygon = PackedVector2Array([
		Vector2(102, 1), Vector2(124, -111), Vector2(159, -148),
		Vector2(185, -137), Vector2(246, -209), Vector2(322, -168),
		Vector2(570, -221), Vector2(570, 1),
	])
	near_rim.vertex_colors = PackedColorArray([
		Color.BLACK, Color("#04060d"), Color("#04060d"), Color("#04060d"),
		Color("#04060d"), Color("#04060d"), Color("#04060d"), Color.BLACK,
	])
	near_rim.use_parent_material = true
	add_child(near_rim)

	var lip := Line2D.new()
	lip.points = PackedVector2Array([Vector2(124, -110), Vector2(160, -148), Vector2(185, -137), Vector2(246, -209)])
	lip.width = 1.25
	lip.default_color = Color("#23283b")
	lip.use_parent_material = true
	add_child(lip)

	# Share the cave backdrop's layer so the player draws over the wake.
	_trail.width = 6.0
	_trail.antialiased = true
	_trail.use_parent_material = true
	var taper := Curve.new()
	taper.add_point(Vector2(0.0, 0.88))
	taper.add_point(Vector2(0.3, 0.47))
	taper.add_point(Vector2(1.0, 0.0))
	_trail.width_curve = taper
	var heat := Gradient.new()
	heat.colors = PackedColorArray([Color(1.0, 0.93, 0.62, 0.96), Color(1.0, 0.51, 0.15, 0.62), Color(0.96, 0.26, 0.08, 0.0)])
	heat.offsets = PackedFloat32Array([0.0, 0.33, 1.0])
	_trail.gradient = heat
	add_child(_trail)

	_embers.use_parent_material = true
	_embers.local_coords = false
	_embers.amount = 20
	_embers.lifetime = 0.38
	_embers.spread = 28.0
	_embers.gravity = Vector2(0, 80)
	_embers.initial_velocity_min = 28.0
	_embers.initial_velocity_max = 85.0
	_embers.scale_amount_min = 0.9
	_embers.scale_amount_max = 2.2
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1.0, 0.78, 0.4), Color(0.95, 0.32, 0.07, 0.0)])
	_embers.color_ramp = fade
	add_child(_embers)


func update_fall(at: Vector2, fall_velocity: Vector2, burning: bool) -> void:
	_trail.visible = burning
	_embers.emitting = burning
	if not burning:
		return
	var wake := -fall_velocity.normalized()
	var length := remap(clampf(fall_velocity.length(), 95.0, 520.0), 95.0, 520.0, 21.0, 64.0)
	# The fall frames sit below their pivot. Start inside their opaque core.
	var head := to_local(at) - wake * 4.0
	_trail.points = PackedVector2Array([head, head + wake * length * 0.42, head + wake * length])
	_embers.position = head + wake * 5.0
	_embers.direction = wake


func stop_burning() -> void:
	_trail.hide()
	_embers.emitting = false
