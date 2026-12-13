extends Node2D

# Anchor the three pieces of the original art at the bridge of the nose.
const ART = preload("res://assets/sprites/enemies/boss_level2/frame_0.png")
var rig := Node2D.new()
var left := Sprite2D.new()
var right := Sprite2D.new()
var face := Sprite2D.new()
var screen_shake := Vector2.ZERO
var hood_lean := 0.0
var meteor_pressure := 0.0
var lids := 0.0
var charge := 0.0
var rage := 0.0
var gaze := Vector2.ZERO
var focus := 0.0
var breath := 0.0
var _highlights := Node2D.new()
var glow := VFXUtil.make_radial_texture(64, Color.WHITE, Color(1, 1, 1, 0))


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scale = Vector2(2, 2)
	add_child(rig)
	_piece(left, 0, 62)
	_piece(right, 130, 62)
	_piece(face, 62, 68)
	left.position.y = 75
	right.position.y = 75
	face.modulate.a = 0
	rig.add_child(_highlights)
	_highlights.draw.connect(_draw_details.bind(_highlights))


func _piece(part: Sprite2D, x: int, width: int) -> void:
	part.texture = ART
	part.region_enabled = true
	part.region_rect = Rect2(x, 0, width, 144)
	part.centered = false
	part.offset = Vector2(x - 96, -75)
	rig.add_child(part)


func watch(target: Vector2, delta: float, time: float) -> void:
	rig.position = screen_shake / scale
	var aim := Vector2(clampf((target.x - position.x) / 200, -1, 1), clampf((target.y - 190) / 100, -1, 1))
	gaze = gaze.lerp(aim * focus, 1.0 - exp(-5.0 * delta))
	# Short holds at the top of each breath.
	face.position = Vector2(roundf(gaze.x * 3), roundf(breath * minf(1, 1.45 * sin(time * 1.65) + 0.3 * sin(time * 3.7))))
	var tint := Color.WHITE.lerp(Color(1.7, 0.45, 0.63), rage)
	left.modulate = tint
	right.modulate = tint
	face.modulate = Color(tint, face.modulate.a)
	left.position.x = roundf(charge * 3) - 19
	right.position.x = -left.position.x
	_highlights.queue_redraw()


func _draw_details(layer: Node2D) -> void:
	var hood_origin := face.position + Vector2(roundf(gaze.x * 4), roundf(hood_lean * 4))
	var hood_tint := Color("080914").lerp(Color("140a17"), rage)
	# Stepped contours and asymmetric folds keep the cloak in the sprite's pixel style.
	_hood_shape(layer, hood_origin, [Vector2(-55,31), Vector2(-48,8), Vector2(-43,-16), Vector2(-29,-33), Vector2(-17,-39), Vector2(5,-44), Vector2(22,-38), Vector2(39,-24), Vector2(47,-6), Vector2(53,14), Vector2(59,31), Vector2(45,26), Vector2(48,41), Vector2(25,30), Vector2(12,43), Vector2(-11,39), Vector2(-31,29), Vector2(-47,40), Vector2(-44,25)], hood_tint)
	_hood_shape(layer, hood_origin, [Vector2(-51,28), Vector2(-38,-16), Vector2(-25,-31), Vector2(4,-41), Vector2(-12,-26), Vector2(-22,-22), Vector2(-30,-6), Vector2(-34,19), Vector2(-37,26)], Color("19182c").lerp(Color("261326"), rage))
	_hood_shape(layer, hood_origin, [Vector2(6,-39), Vector2(25,-32), Vector2(38,-19), Vector2(47,9), Vector2(38,1), Vector2(28,-14), Vector2(19,-28)], Color("161123"))
	_hood_shape(layer, hood_origin, [Vector2(-28,20), Vector2(-29,5), Vector2(-21,-13), Vector2(-8,-23), Vector2(8,-24), Vector2(21,-16), Vector2(29,-2), Vector2(33,21), Vector2(14,31), Vector2(-7,33)], Color("030309"))
	var hue := Color("d86bff").lerp(Color("ff345b"), rage)
	for side in [-1, 1]:
		var hand := left if side < 0 else right
		var palm := hand.position + Vector2(side * 61, -27)
		if charge > 0:
			layer.draw_texture_rect(glow, Rect2(palm - Vector2.ONE * 23, Vector2.ONE * 46), false, Color(hue, charge * 0.76))
			for i in 10:
				var p := palm + Vector2.from_angle(i * 2.4 + charge * 2) * (1 + (1 - charge) * (10 + i))
				layer.draw_rect(Rect2(p.round(), Vector2.ONE * 2), Color(hue, charge))
		var eye_hue := hue.lerp(Color("ffc0e9"), meteor_pressure * 0.65)
		var eye := hood_origin + Vector2(0.5 + side * 9, 0.5)
		if lids <= 0.01:
			continue
		eye += (gaze * Vector2(2, 1)).round()
		layer.draw_texture_rect(glow, Rect2(eye - Vector2.ONE * 11, Vector2.ONE * 22), false, Color(eye_hue, lids * lerpf(0.48, 0.85, meteor_pressure)))
		for i in range(-4, 5):
			var h := lids * (2.0 if abs(i) < 3 else 1.0)
			var pos := eye + Vector2(i, -roundf(i * side * 0.32) - h)
			layer.draw_rect(Rect2(pos, Vector2(1, 2 * h)), Color(eye_hue, lids))
		layer.draw_rect(Rect2(eye - Vector2(1, lids), Vector2(2, 2 * lids)), Color(1, 0.94, 1, lids))


func _hood_shape(layer: Node2D, origin: Vector2, points: Array, tint: Color) -> void:
	if face.modulate.a <= 0:
		return
	var vertices := PackedVector2Array()
	for point: Vector2 in points:
		vertices.append((origin + point).round())
	layer.draw_colored_polygon(vertices, Color(tint, face.modulate.a))
