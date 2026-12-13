extends CanvasLayer

signal escaped

const MountainSound := preload("res://scripts/levels/MountainSound.gd")
const BurialShader := preload("res://shaders/snow_burial.gdshader")
const LightBolt := preload("res://scenes/player/LightBolt.tscn")
const GOLD := Color("ffd169")

enum Stage { FALL, BURIED, READY, ESCAPE }

var player: CharacterBody2D
var boss: Node2D
var storm: Node2D
var hud: CanvasLayer
var arena_left: float
var ridge: Sprite2D
var ridge_scroll: float
var _far_snow := Node2D.new()
var _clouds: Array[Texture2D] = []
var _spill := Vector2.ZERO

var stage := Stage.FALL
var elapsed := 0.0
var _art := Node2D.new()
var _halo := VFXUtil.make_radial_texture(64, Color.WHITE, Color(1, 1, 1, 0))
var _burial := ShaderMaterial.new()
var _prompt := Label.new()
var _caught_at := -1.0
var _contact_x := 0.0
var _push_start := Vector2.ZERO
var _push_end := Vector2.ZERO
var _shard := Vector2.ZERO
var _shard_light := 0.0
var _recovering := false
var _tunnel := 0.0
var _flash := 0.0
var _cover := 1.0
var _shot_origin := Vector2.ZERO
var _pulse_time := 0.0
var _powder := PackedVector3Array()


func _ready() -> void:
	layer = 9
	# The foreground ridge masks this part of the slide.
	ridge.get_parent().add_child(_far_snow)
	ridge.get_parent().move_child(_far_snow, ridge.get_index())
	_far_snow.draw.connect(_draw_distant_snow)
	_far_snow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spill = Vector2(531.0 + (134.0 - ridge_scroll) * 0.51, 150.0)
	for i in 4:
		_clouds.append(_make_powder(i))
	var mask := ColorRect.new()
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_burial.shader = BurialShader
	mask.material = _burial
	mask.hide()
	add_child(mask)
	add_child(_art)
	add_child(_prompt)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_prompt.offset_top = -55.0
	_prompt.offset_bottom = -22.0
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 15)
	_prompt.add_theme_color_override("font_color", Color("ffe5ac"))
	_prompt.text = "Press Q to use Soul Beam"
	_prompt.modulate.a = 0.0
	_art.draw.connect(_draw_effects)
	var random := RandomNumberGenerator.new()
	random.seed = 278
	for i in 210:
		_powder.append(Vector3(random.randf(), random.randf(), random.randf()))

	var roll := create_tween()
	roll.tween_interval(2.0)
	roll.tween_callback(_sound.bind(MountainSound.FRACTURE, -9.0, 0.73))
	roll.tween_interval(2.0)
	roll.tween_callback(_sound.bind(MountainSound.STONE, -8.0, 0.81))
	roll.tween_interval(1.0)
	roll.tween_callback(_mountain_collapses)
	roll.tween_interval(5.0)
	roll.tween_callback(mask.show)
	roll.tween_callback(hud.hide)
	roll.tween_interval(3.0)
	roll.tween_callback(_bury_player)


func _sound(clip: AudioStream, volume: float, pitch: float) -> void:
	var voice := AudioStreamPlayer.new()
	voice.stream = clip
	voice.volume_db = volume
	voice.pitch_scale = pitch
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


func _mountain_collapses() -> void:
	_sound(MountainSound.STONE, -2.0, 0.58)
	_sound(MountainSound.RETREAT, -8.0, 0.72)
	var sink := create_tween().set_parallel()
	sink.tween_property(boss, "position:y", 310.0, 3.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	sink.tween_property(boss, "lids", 0.0, 1.8).set_delay(0.65)
	sink.tween_property(storm, "wind_factor", 0.0, 3.7)


func _catch_player() -> void:
	_caught_at = elapsed
	_contact_x = _front_x()
	player.set_cutscene_locked(true)
	player.is_dashing = false
	player.jump_buffer_timer = 0.0
	_push_start = player.position
	var target_x := clampf(_push_start.x - 36.0, arena_left + 36.0, arena_left + 108.0)
	_push_end = Vector2(minf(target_x, _push_start.x), 296.0)
	_sound(MountainSound.STRIKE, -8.0, 0.60)
	player.shake_camera(12.0)


func _bury_player() -> void:
	stage = Stage.BURIED
	player.buried_movement = true
	player.set_cutscene_locked(false)
	storm.snow_factor = 0.0
	_far_snow.queue_free()
	_shard = Vector2(_push_end.x + 150.0, 289.0)
	create_tween().tween_property(self, "_shard_light", 1.0, 1.7)
	_pulse_time = 0.0


func _process(delta: float) -> void:
	elapsed += delta
	if stage == Stage.FALL:
		if elapsed >= 4.0 and elapsed < 10.8:
			player.shake_camera(lerpf(0.9, 7.0, smoothstep(4.0, 8.0, elapsed)) * (1.0 - smoothstep(10.0, 10.8, elapsed)))
		_far_snow.queue_redraw()
		var edge := _front_x() - 53.0
		if _caught_at < 0.0 and elapsed >= 7.15 and edge <= _to_screen(player.position).x + 12:
			_catch_player()
		if _caught_at >= 0.0:
			var travel := clampf((_contact_x - _front_x()) / maxf(95, _contact_x - 165.0), 0, 1)
			player.position.x = lerpf(_push_start.x, _push_end.x, travel)
			player.position.y = lerpf(_push_start.y, _push_end.y, smoothstep(_caught_at, _caught_at + 0.48, elapsed))
	elif stage == Stage.BURIED or stage == Stage.READY:
		_pulse_time -= delta
		if _pulse_time <= 0:
			_sound(MountainSound.PULSE, -25.0, 0.72)
			_pulse_time = 2.65
		if stage == Stage.BURIED and not _recovering and absf(player.position.x - _shard.x) <= 12.0:
			_recover_shard()
		elif stage == Stage.READY and Input.is_action_just_pressed("soul_beam"):
			_escape()

	var size := get_viewport().get_visible_rect().size
	_burial.set_shader_parameter("size", size)
	_burial.set_shader_parameter("spark", _to_screen(player.position + Vector2(0, -12)))
	_burial.set_shader_parameter("shard", _to_screen(_shard))
	_burial.set_shader_parameter("shard_light", _shard_light)
	_burial.set_shader_parameter("darkness", _cover * smoothstep(10.0, 13.0, elapsed))
	_burial.set_shader_parameter("tunnel_x", _to_screen(_shot_origin).x)
	_burial.set_shader_parameter("tunnel_bottom", _to_screen(_shot_origin).y)
	_burial.set_shader_parameter("tunnel", _tunnel)
	_burial.set_shader_parameter("flash", _flash)
	_art.queue_redraw()


func _to_screen(world_position: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * world_position


func _recover_shard() -> void:
	if _recovering:
		return
	_recovering = true
	player.buried_movement = false
	player.set_cutscene_locked(true)
	GameState.has_soul_beam = true
	GameState.set_player_evolution(GameState.PlayerEvolution.HALO)
	GameState.restore_energy(GameState.max_energy)
	SoundFX.play_shard()

	var start_y := player.global_position.y
	var camera := player.get_node_or_null("Camera2D") as Camera2D

	# Put swirl & burst on a CanvasLayer above the snow burial shader so it is clearly visible
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 12
	add_child(fx_layer)

	var swirl := CPUParticles2D.new()
	swirl.position = _to_screen(player.global_position + Vector2(0, -10))
	swirl.amount = 28
	swirl.lifetime = 1.0
	swirl.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	swirl.emission_sphere_radius = 22.0
	swirl.gravity = Vector2(0, -55)
	swirl.scale_amount_min = 2.0
	swirl.scale_amount_max = 4.2
	swirl.color = GOLD
	fx_layer.add_child(swirl)

	var float_tw := create_tween().set_parallel()
	float_tw.tween_property(self, "_shard_light", 0.0, 0.55)
	float_tw.tween_property(self, "_cover", 0.45, 0.95).set_trans(Tween.TRANS_SINE)
	float_tw.tween_property(player, "global_position:y", start_y - 28.0, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	float_tw.tween_method(func(_v: float) -> void:
		if is_instance_valid(swirl) and is_instance_valid(player):
			swirl.position = _to_screen(player.global_position + Vector2(0, -10))
	, 0.0, 1.0, 0.95)
	if camera:
		float_tw.tween_property(camera, "zoom", Vector2(1.18, 1.18), 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await float_tw.finished
	if not is_instance_valid(self) or not is_instance_valid(player):
		return

	swirl.emitting = false
	SoundFX.play_victory()
	player.shake_camera(7.5)
	VFXUtil.spawn_burst(fx_layer, _to_screen(player.global_position + Vector2(0, -10)), Color(1.0, 0.95, 0.55), 40, 210.0)

	var flash_rect := ColorRect.new()
	flash_rect.color = Color(1.0, 0.96, 0.78, 0.0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx_layer.add_child(flash_rect)

	var flash_in := fx_layer.create_tween()
	flash_in.tween_property(flash_rect, "color:a", 0.92, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flash_in.tween_interval(0.14)
	await flash_in.finished
	if not is_instance_valid(self) or not is_instance_valid(player):
		return

	VFXUtil.spawn_burst(fx_layer, _to_screen(player.global_position + Vector2(0, -10)), Color(1.0, 0.92, 0.45), 28, 165.0)

	var settle_tw := create_tween().set_parallel()
	settle_tw.tween_property(flash_rect, "color:a", 0.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	settle_tw.tween_property(self, "_cover", 1.0, 0.75).set_trans(Tween.TRANS_SINE)
	settle_tw.tween_property(player, "global_position:y", start_y, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if camera:
		settle_tw.tween_property(camera, "zoom", Vector2.ONE, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	settle_tw.tween_property(_prompt, "modulate:a", 1.0, 0.65).set_delay(0.2)
	await settle_tw.finished
	if is_instance_valid(fx_layer):
		fx_layer.queue_free()
	if not is_instance_valid(self) or not is_instance_valid(player):
		return

	player.set_cutscene_locked(false)
	player.buried_movement = true
	stage = Stage.READY


func _escape() -> void:
	stage = Stage.ESCAPE
	player.buried_movement = false
	player.set_cutscene_locked(true)
	_prompt.hide()
	_shot_origin = player.position + Vector2(0, -18)
	var comet := LightBolt.instantiate()
	comet.velocity_dir = Vector2.UP
	comet.collision_mask = 0
	comet.collision_layer = 0
	comet.speed = 540.0
	comet.lifetime = 0.64
	comet.position = _to_screen(_shot_origin)
	_art.add_child(comet)
	_sound(MountainSound.RUSH, -6.0, 1.3)
	SoundFX.play_bolt()
	var escape := create_tween()
	escape.tween_property(self, "_tunnel", 1.0, 0.55).set_trans(Tween.TRANS_QUAD)
	escape.tween_callback(_break_open)
	escape.tween_property(player, "position:y", -65.0, 0.76).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	escape.tween_property(self, "_flash", 1.0, 0.3)
	escape.tween_callback(_surface)


func _surface() -> void:
	# Resume gravity above the same stretch of snow once the flash clears.
	player.position.x = clampf(player.position.x, arena_left + 48.0, arena_left + 420.0)
	player.position.y = 55.0
	boss.hide()
	storm.snow_factor = 0.3
	storm.wind_factor = 0.65
	var reveal := create_tween()
	reveal.tween_property(self, "_cover", 0.0, 0.42).set_trans(Tween.TRANS_SINE)
	await reveal.finished
	player.set_cutscene_locked(false)
	player.set_pull_locked(true)
	# Refresh floor contact after teleporting out of the buried passage.
	await get_tree().physics_frame
	await get_tree().physics_frame
	while not player.is_on_floor():
		await get_tree().physics_frame
	player.set_pull_locked(false)
	player.shake_camera(3.5)
	VFXUtil.spawn_burst(get_parent(), player.position, Color("d8eeff"), 24, 110.0)
	hud.show()
	escaped.emit()
	queue_free()


func _break_open() -> void:
	_sound(MountainSound.FRACTURE, -5.0, 1.13)
	player.shake_camera(10.0)
	var light := create_tween()
	light.tween_property(self, "_flash", 0.65, 0.11)
	light.tween_property(self, "_flash", 0.22, 0.52)


func _draw_effects() -> void:
	if stage == Stage.FALL:
		_draw_avalanche()
	if _shard_light > 0.01:
		var point := _to_screen(_shard)
		if stage == Stage.BURIED:
			var bob := Vector2(0.0, sin(elapsed * 2.8) * 2.0)
			var glint := PackedVector2Array([point + bob + Vector2(0, -10), point + bob + Vector2(8, 7), point + bob + Vector2(-7, 7)])
			_art.draw_colored_polygon(glint, Color(GOLD, _shard_light))
			_art.draw_line(glint[0], point + bob + Vector2(0, 7), Color(Color("fff2b0"), _shard_light), 2.0)
		else:
			for i in 14:
				var offset := Vector2.from_angle(i * 2.39 + elapsed * 3) * (5 + i)
				var mote := point.lerp(_to_screen(player.position + Vector2(0, -10)), 1.0 - _shard_light) + offset * _shard_light
				_art.draw_rect(Rect2(mote, Vector2.ONE * 2.0), Color(GOLD, _shard_light))


# Small, irregular, top-lit puffs are reused at different depths and scales.
func _make_powder(index: int) -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.seed = 105 + 73 * index
	noise.frequency = 0.075
	noise.fractal_octaves = 4
	var picture := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var uv := (Vector2(x, y) - Vector2(31.5, 31.5)) / 31.5
			var n := noise.get_noise_2d(x, y)
			var radius := uv.length() + 0.32 * n
			var alpha := 1.0 - smoothstep(0.52, 0.97, radius)
			alpha *= 1.0 - smoothstep(0.81, 1.0, uv.length())
			var light := clampf(0.56 - uv.y * 0.55 - uv.x * 0.21 + n * 0.54, 0.0, 1.0)
			var tint := Color("7390ae").lerp(Color("f4fdff"), snappedf(light, 0.12))
			picture.set_pixel(x, y, Color(tint, alpha))
	return ImageTexture.create_from_image(picture)


func _puff(canvas: Node2D, i: int, center: Vector2, radius: float, opacity: float) -> void:
	if radius < 1 or opacity <= 0:
		return
	var span := Vector2(radius * 1.18, radius)
	canvas.draw_texture_rect(_clouds[i % 4], Rect2((center - span).round(), span * 2), false, Color(1, 1, 1, opacity))


func _draw_distant_snow() -> void:
	if elapsed < 2.0 or elapsed > 8.0:
		return
	var advance := smoothstep(2.0, 5.2, elapsed)
	var opacity := smoothstep(2.0, 3.3, elapsed) * (1.0 - smoothstep(6.3, 8.0, elapsed))
	var lip := Vector2(460.0 + (134.0 - ridge_scroll) * 0.65, 120.0)
	for i in 48:
		var f := _powder[i]
		var roll := fposmod(f.x + elapsed * 0.44, 1.0)
		var point := lip + Vector2(81 - 97 * advance + 72 * (f.y - 0.5), -roll * 112 * advance)
		point -= player.camera.offset
		_puff(_far_snow, i, point, (14 + 38 * f.z) * advance, opacity * (1 - roll) * 0.88)


# Project the route through the right saddle, then flatten it along the floor.
func _channel(x: float) -> float:
	var u := clampf((_spill.x - x) / (_spill.x - 320.0), 0, 1)
	return _spill.y + 130.0 * u + 8.0 * sin(u * TAU) + 11.0 * smoothstep(0, 92, 320 - x)


func _front_x() -> float:
	var t := maxf(0, elapsed - 4.5)
	return _spill.x - 20.0 * t - 16.0 * t * t - 19.0 * pow(maxf(t - 2.5, 0.0), 2.0)


func _draw_avalanche() -> void:
	if elapsed < 4.5:
		return
	var front := _front_x()
	var cover := smoothstep(8.1, 10.15, elapsed)
	var volume := smoothstep(4.5, 8.3, elapsed)
	var fade := 1.0 - smoothstep(10.05, 12.9, elapsed)
	var shake: Vector2 = player.camera.offset
	var length := _spill.x - front
	var size := get_viewport().get_visible_rect().size
	# Powder spills across the lip before the main body fills the gully.
	var crest := _spill + Vector2(36, -109)
	for i in 54:
		var f := _powder[i]
		var arc := fposmod(f.x + elapsed * (0.48 + f.z * 0.26), 1.0)
		var flow := smoothstep(4.5, 5.4, elapsed)
		var point := crest.lerp(_spill, arc) + Vector2((f.y - 0.5) * 36, -sin(PI * arc) * 11)
		var opacity := flow * (1.0 - smoothstep(7.5, 9.5, elapsed))
		_puff(_art, i, point - shake, (10 + 18 * f.z) * (0.5 + volume), opacity * (0.16 + arc * 0.72))
	# Stagger rolling plumes. The lower layer compresses and sprays up as it hits the valley.
	for band in 3:
		for i in 52:
			var f := _powder[band * 52 + i]
			var phase := fposmod(f.x + elapsed * (0.12 + f.z * 0.08), 1.0)
			var x := front + length * phase
			var down := smoothstep(0.0, 238.0, _spill.x - x)
			var surge := smoothstep(6.8, 9.9, elapsed)
			var height := 12 + volume * 32 + down * 29 + surge * 90
			var radius := height * (0.35 + f.z * 0.56) * smoothstep(0, 0.45, elapsed - 4.5)
			var y := _channel(x) + (band - 1) * height * 0.32
			y -= height * (0.12 + f.y * 0.51) + cover * f.y * 185
			var swirl := Vector2.from_angle(elapsed * (2.4 + f.z) + i * 5.71)
			var point := Vector2(x, y) + swirl * radius * 0.36
			point.x += surge * phase * 185
			_puff(_art, i + band, point - shake, radius, fade * (0.56 + band * 0.17))
	# Fast granular spray and tumbling facets outrun the denser snow.
	for i in _powder.size():
		var f := _powder[i]
		var age := fposmod(f.y + elapsed * (0.52 + f.z * 0.47), 1.0)
		var x := front + length * f.x - age * (20 + 87 * volume)
		var y := _channel(x) - 4 * age * (1 - age) * (16 + f.z * volume * 145)
		y += (f.y - 0.5) * volume * 84
		var point := (Vector2(x, y) - shake).round()
		var alpha := fade * sin(age * PI) * smoothstep(4.5, 5.3, elapsed)
		if i % 11 == 0:
			_art.draw_set_transform(point, elapsed * (4 + 6 * f.z) + i, Vector2.ONE * (0.4 + f.z * volume))
			_art.draw_colored_polygon(PackedVector2Array([Vector2(-5, -3), Vector2(3, -5), Vector2(6, 2), Vector2(-2, 5)]), Color(0.28, 0.44, 0.61, alpha))
			_art.draw_line(Vector2(-5, -3), Vector2(3, -5), Color(0.89, 0.96, 1, alpha), 2)
			_art.draw_set_transform(Vector2.ZERO)
		else:
			_art.draw_rect(Rect2(point, Vector2.ONE * (1 + floorf(f.z * 3))), Color(0.95, 0.99, 1, alpha))
	if _caught_at >= 0.0:
		# The buried spark stays visible through the powder for the initial shove.
		var glow := _to_screen(player.position + Vector2(0, -12))
		var weight := 1.0 - smoothstep(8.42, 9.24, elapsed)
		_art.draw_texture_rect(_halo, Rect2(glow - Vector2.ONE * 37, Vector2.ONE * 74), false, Color(1, 0.68, 0.18, weight * 0.85))
		_art.draw_circle(glow, 7 * weight, Color(1, 0.94, 0.52, weight))
	_art.draw_rect(Rect2(Vector2.ZERO, size), Color(0.84, 0.91, 0.97, cover * fade))
