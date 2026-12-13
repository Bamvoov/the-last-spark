extends Node2D

const LENGTH := 2040.0
const DISTANT := preload("res://NightForest/Layers/1.png")
const LIMBS := preload("res://NightForest/Layers/2.png")
const TRUNKS := preload("res://NightForest/Layers/4.png")
const GRASS := preload("res://NightForest/Layers/6.png")
const RAYS := preload("res://NightForest/Layers/3.png")
const MIST := preload("res://NightForest/Layers/5.png")
const DARK := Color("060711")
const Storm := preload("res://scripts/levels/FrozenPassage.gd")

var player: CharacterBody2D
var storm: Storm
var _sky: Sprite2D
var _branches: Sprite2D
var _rays: Sprite2D
var _mist: Sprite2D
var _trunks: Sprite2D
var _grass: Sprite2D
var _ground := Node2D.new()
var _camera: Camera2D
var _veil := Node2D.new()
var _glow := VFXUtil.make_radial_texture(32)
var _cover := 0.0
var _elapsed := 0.0
var _progress := 0.0
var _next_creak := 0.0
var _creak := AudioStreamPlayer2D.new()


func _ready() -> void:
	_camera = player.get_node("Camera2D")
	z_index = -4
	# Put the first trunks on the ridge before the distant sky disappears.
	_sky = _add_layer(DISTANT, 1.2, -12, Color("51567b"))
	_branches = _add_layer(LIMBS, 1.41, -5, Color("7783a2"))
	_rays = _add_layer(RAYS, 1.45, -80, Color("eedcbe"))
	_mist = _add_layer(MIST, 1.6, -32, Color("a4a5cb"))
	_trunks = _add_layer(TRUNKS, 1.15, -5, Color("727990"))
	_grass = _add_layer(GRASS, 1.0, -25, Color("68728b"))
	add_child(_ground)
	_ground.draw.connect(_draw_trail)
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	layer.add_child(_veil)
	_veil.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_veil.draw.connect(_draw_mist)
	_creak.stream = preload("res://assets/audio/mountain/branches.wav")
	_creak.max_distance = 950
	add_child(_creak)


func _add_layer(texture: Texture2D, scale_factor: float, y: float, tint: Color) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	sprite.region_enabled = true
	sprite.region_rect = Rect2(0, 0, 4340, 360)
	sprite.scale = Vector2.ONE * scale_factor
	sprite.position.y = y
	sprite.modulate = Color(tint, 0.0)
	add_child(sprite)
	return sprite


func _process(delta: float) -> void:
	_elapsed += delta
	_progress = clampf((player.global_position.x - global_position.x) / LENGTH, 0.0, 1.0)
	storm.snow_factor = 0.3 * (1.0 - smoothstep(0.03, 0.58, _progress))
	storm.wind_factor = 0.65 * (1.0 - smoothstep(0.0, 0.47, _progress))
	var scroll := _camera.get_screen_center_position().x - global_position.x
	_sky.position.x = floorf(scroll * 0.86) - 850
	_branches.position.x = floorf(scroll * 0.62) - 1090
	_rays.position.x = floorf(scroll * 0.54) - 1250
	_mist.position.x = floorf(scroll * 0.44 + sin(_elapsed * 0.3) * 20) - 1000
	_trunks.position.x = floorf(scroll * 0.24) - 825
	_grass.position.x = -900
	var shade := smoothstep(0.48, 0.92, _progress)
	_sky.modulate.a = smoothstep(0.18, 0.46, _progress)
	_branches.modulate.a = smoothstep(0.11, 0.38, _progress)
	_rays.modulate.a = smoothstep(0.27, 0.48, _progress) * (0.58 - 0.41 * shade)
	_mist.modulate.a = smoothstep(0.22, 0.52, _progress) * 0.52
	_trunks.modulate.a = smoothstep(0.25, 0.48, _progress)
	_grass.modulate.a = smoothstep(0.15, 0.48, _progress)
	_ground.modulate.a = smoothstep(0.13, 0.46, _progress)
	_camera.position.x = 248.0 * smoothstep(0.74, 0.976, _progress)
	_creak.volume_db = linear_to_db(maxf(0.0001, 0.31 * smoothstep(0.25, 0.52, _progress)))
	if _progress > 0.29 and _elapsed >= _next_creak:
		_creak.position = Vector2(player.position.x - position.x + randf_range(-300, 300), 165)
		_creak.pitch_scale = randf_range(0.75, 1.1)
		_creak.play()
		_next_creak = _elapsed + randf_range(2.6, 4.8)
	_veil.queue_redraw()
	if _progress >= 1.0:
		_cover = minf(_cover + delta * 5.0, 1.0)
		if _cover >= 1.0:
			set_process(false)
			GameState.enter_night_forest(player)
	else:
		_cover = maxf(_cover - delta * 5.0, 0.0)


func _draw_trail() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 172
	_ground.draw_rect(Rect2(-160, 308, LENGTH + 900, 80), Color("090d19"))
	for i in 1500:
		var x := rng.randi_range(0, int(LENGTH) + 720)
		var depth := pow(rng.randf(), 3.5)
		var color := Color("43516c").lerp(Color("101321"), depth)
		_ground.draw_rect(Rect2(x, 307 + floorf(depth * 42), rng.randi_range(2, 9), 2), color)
	for i in 100:
		var foot := Vector2(rng.randf_range(260, LENGTH + 480), 308)
		var width := rng.randf_range(3, 19)
		var crest := foot + Vector2(width * 0.37, -width * 0.36)
		_ground.draw_colored_polygon(PackedVector2Array([foot, crest, crest + Vector2(width * 0.35, 1), foot + Vector2(width, 0)]), Color("131b2a"))
		_ground.draw_line(foot, crest, Color("394965"), 1.0)


func _draw_mist() -> void:
	var screen := Rect2(Vector2.ZERO, get_viewport_rect().size)
	var haze := smoothstep(0.22, 0.60, _progress) * (1.0 - 0.58 * smoothstep(0.7, 0.88, _progress))
	_veil.draw_rect(screen, Color(DARK, haze * 0.17 + smoothstep(0.52, 0.95, _progress) * 0.23))
	for i in 2:
		var origin := Vector2(player.position.x * (0.28 + 0.21 * i) + _elapsed * 15, _elapsed * 4)
		_veil.draw_texture_rect_region(storm.fog, screen, Rect2(origin, screen.size * (0.72 + i * 0.5)),
			Color(0.04, 0.045, 0.095, haze * 0.38), false, false)
	# A low ribbon of fog moves independently of the canopy.
	var bank := Rect2(-110 + 45 * sin(_elapsed * 0.34), 248, 860, 96)
	_veil.draw_texture_rect(MIST, bank, false, Color(0.58, 0.66, 0.93, haze * 0.43))
	var light := smoothstep(0.64, 0.84, _progress)
	for i in 19:
		var x := fposmod(i * 117.3 - player.position.x * 0.8 + sin(_elapsed + i) * 10, 640)
		var pos := Vector2(x, 175 + fposmod(i * 31, 120) + 7 * sin(i + _elapsed * 1.5))
		var alpha := light * (0.6 + 0.4 * sin(2.3 * i + _elapsed * 2))
		_veil.draw_texture_rect(_glow, Rect2(pos - Vector2.ONE * 7, Vector2.ONE * 14), false, Color(1, 0.6, 0.12, alpha * 0.27))
		_veil.draw_rect(Rect2(pos, Vector2.ONE * 2), Color(1, 0.92, 0.53, alpha))
	_veil.draw_rect(screen, Color(DARK, lerpf(0.48 * smoothstep(0.94, 1.0, _progress), 1.0, _cover)))
