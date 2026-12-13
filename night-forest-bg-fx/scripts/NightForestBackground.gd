extends Node2D

@export var level_width: int = 1600
@export var level_height: int = 360
@export var ambient_color: Color = Color(0.28, 0.28, 0.34, 1.0)
@export var camera_pan_speed: float = 260.0

const TREE_TEX := preload("res://level3-tree.png")
const GREYSCALE_SHADER := preload("res://shaders/greyscale.gdshader")

var _bg_mat: ShaderMaterial
var _bg_mod: CanvasModulate
var _wind_layer: Node2D
var _cam: Camera2D
var _wind_t: float = 0.0
var _gusts: Array[Dictionary] = []
var _leaves: Array[Dictionary] = []


func _ready() -> void:
	var scene_mod := CanvasModulate.new()
	scene_mod.color = ambient_color
	add_child(scene_mod)

	_setup_parallax()
	_setup_wind_and_leaves()

	_cam = Camera2D.new()
	_cam.position = Vector2(320.0, 180.0)
	_cam.limit_left = 0
	_cam.limit_top = 0
	_cam.limit_right = level_width
	_cam.limit_bottom = level_height
	add_child(_cam)
	_cam.make_current()


func _process(delta: float) -> void:
	if _cam:
		var dir := Input.get_axis("ui_left", "ui_right")
		if Input.is_key_pressed(KEY_A):
			dir -= 1.0
		if Input.is_key_pressed(KEY_D):
			dir += 1.0
		dir = clampf(dir, -1.0, 1.0)
		_cam.position.x = clampf(_cam.position.x + dir * camera_pan_speed * delta, 320.0, float(level_width) - 320.0)

	_wind_t += delta
	if _wind_layer:
		for g in _gusts:
			g.progress += delta * float(g.speed)
			if g.progress > 1.35:
				g.progress = -0.35
				g.y = randf_range(55.0, 265.0)
				g.x = randf_range(60.0, float(level_width) - 240.0)
		for l in _leaves:
			var swirl := sin(_wind_t * float(l.freq) + float(l.phase))
			l.pos.x += (float(l.vx) + swirl * 24.0) * delta
			l.pos.y += (float(l.vy) + cos(_wind_t * float(l.freq) * 1.4 + float(l.phase)) * 26.0) * delta
			l.rot += float(l.spin) * delta
			if l.pos.x > float(level_width) + 30.0:
				l.pos.x = -20.0
				l.pos.y = randf_range(40.0, 290.0)
			elif l.pos.y > 306.0:
				l.pos.y = randf_range(20.0, 140.0)
				l.pos.x = fposmod(float(l.pos.x) - 120.0, float(level_width))
		_wind_layer.queue_redraw()


func _setup_parallax() -> void:
	_bg_mat = ShaderMaterial.new()
	_bg_mat.shader = GREYSCALE_SHADER
	_bg_mat.set_shader_parameter("desaturation", 1.0)

	var pbg := ParallaxBackground.new()
	pbg.name = "ParallaxBackground"
	add_child(pbg)

	_bg_mod = CanvasModulate.new()
	_bg_mod.color = ambient_color
	pbg.add_child(_bg_mod)

	var bg_layer := ParallaxLayer.new()
	bg_layer.motion_scale = Vector2(1.0, 1.0)
	bg_layer.motion_mirroring = Vector2.ZERO
	pbg.add_child(bg_layer)

	var bg_fill := ColorRect.new()
	bg_fill.color = Color(0.06, 0.06, 0.08, 1.0)
	bg_fill.position = Vector2(0, 0)
	bg_fill.size = Vector2(float(level_width), float(level_height))
	bg_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_layer.add_child(bg_fill)

	# Forest approach segments (left 1920x1440 of level3-tree.png = 480px wide at 0.25x)
	var forest_positions := [0.0, 480.0, 960.0]
	for i in forest_positions.size():
		var seg := Sprite2D.new()
		seg.texture = TREE_TEX
		seg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		seg.centered = false
		seg.region_enabled = true
		seg.region_rect = Rect2(0, 0, 1920, 1440)
		seg.position = Vector2(forest_positions[i], 0.0)
		seg.scale = Vector2(0.25, 0.25)
		seg.flip_h = (i % 2 == 1)
		seg.material = _bg_mat
		bg_layer.add_child(seg)

	var tree_end := Sprite2D.new()
	tree_end.texture = TREE_TEX
	tree_end.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tree_end.centered = false
	tree_end.region_enabled = true
	tree_end.region_rect = Rect2(1920, 0, 960, 1440)
	tree_end.position = Vector2(1360.0, 0.0)
	tree_end.scale = Vector2(0.25, 0.25)
	tree_end.material = _bg_mat
	bg_layer.add_child(tree_end)


func _setup_wind_and_leaves() -> void:
	_wind_layer = Node2D.new()
	_wind_layer.name = "WindAndLeaves"
	_wind_layer.z_index = 2
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_wind_layer.material = unshaded
	_wind_layer.draw.connect(_draw_wind_and_leaves)
	add_child(_wind_layer)

	for i in 7:
		_gusts.append({
			"x": 90.0 + float(i) * 210.0,
			"y": randf_range(65.0, 250.0),
			"span": randf_range(160.0, 240.0),
			"loop_r": randf_range(14.0, 22.0),
			"loops": 2.0,
			"progress": randf_range(-0.2, 1.1),
			"speed": randf_range(0.32, 0.48),
		})

	for i in 48:
		_leaves.append({
			"pos": Vector2(randf_range(0.0, float(level_width)), randf_range(30.0, 295.0)),
			"vx": randf_range(52.0, 105.0),
			"vy": randf_range(10.0, 26.0),
			"freq": randf_range(2.2, 4.2),
			"phase": randf_range(0.0, TAU),
			"rot": randf_range(0.0, TAU),
			"spin": randf_range(-4.5, 4.5),
			"size": randf_range(2.2, 3.8),
			"shade": randf_range(0.55, 0.85),
		})


func _draw_wind_and_leaves() -> void:
	for g in _gusts:
		var prog: float = g.progress
		var head := clampf(prog, 0.0, 1.0)
		var tail := clampf(prog - 0.36, 0.0, 1.0)
		if head - tail <= 0.02:
			continue
		var steps := 26
		var prev := Vector2.ZERO
		for s in steps + 1:
			var u := lerpf(tail, head, float(s) / float(steps))
			var ang := u * float(g.loops) * TAU
			var px: float = float(g.x) + u * float(g.span) - float(g.loop_r) * sin(ang)
			var py: float = float(g.y) - float(g.loop_r) * (1.0 - cos(ang)) * 0.85 - sin(u * PI) * 14.0
			var pt := Vector2(px, py)
			if s > 0:
				var t_norm := float(s) / float(steps)
				var alpha := sin(t_norm * PI) * 0.34
				_wind_layer.draw_line(prev, pt, Color(0.84, 0.86, 0.92, alpha), 1.4, true)
			prev = pt

	for l in _leaves:
		var p: Vector2 = l.pos
		var sz: float = l.size
		var r: float = l.rot
		var c: float = l.shade
		var col := Color(c, c, c + 0.05, 0.82)
		var fwd := Vector2(cos(r), sin(r)) * sz
		var side := Vector2(-sin(r), cos(r)) * (sz * 0.48)
		_wind_layer.draw_colored_polygon(PackedVector2Array([
			p + fwd,
			p + side,
			p - fwd,
			p - side,
		]), col)
