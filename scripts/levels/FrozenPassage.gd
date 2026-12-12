extends Node2D

var player: CharacterBody2D
var continuous_storm := false
var ground_y := 308.0
var weather := Node2D.new()
var cavern: Node2D
var wind_factor := 1.0
var snow_factor := 1.0
var blast := 0.0
var wind := AudioStreamPlayer.new()
var hail := AudioStreamPlayer.new()
var fog := NoiseTexture2D.new()
var flakes := PackedVector3Array()
var drift := Vector2.ZERO
var strength := 0.0
var mist := 0.0
var elapsed := 0.0


func _ready() -> void:
	if not continuous_storm:
		# Bring the next cave's silhouettes in behind the player during the whiteout.
		cavern = Node2D.new()
		cavern.z_index = -1
		add_child(cavern)
		for texture in [preload("res://Final environment stage 2.png"),
				preload("res://assets/sprites/props/stage2_mountains_fg.png")]:
			var layer := Sprite2D.new()
			layer.texture = texture
			layer.centered = false
			layer.position = Vector2(2650, -52)
			layer.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			layer.region_enabled = true
			layer.region_rect = Rect2(0, 0, 850, texture.get_height())
			layer.scale.y = 360.0 / texture.get_height()
			cavern.add_child(layer)

	var overlay := CanvasLayer.new()
	overlay.layer = 1
	add_child(overlay)
	overlay.add_child(weather)
	weather.draw.connect(_draw_weather)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.018
	fog.noise = noise
	fog.color_ramp = Gradient.new()
	fog.color_ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE])
	fog.seamless = true
	weather.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var rng := RandomNumberGenerator.new()
	rng.seed = 714
	for i in 540:
		flakes.append(Vector3(rng.randf(), rng.randf(), rng.randf()))
	for sound in [wind, hail]:
		add_child(sound)
		sound.stream = _storm_loop(sound == hail)
		sound.volume_db = -80
		sound.play()


func _physics_process(delta: float) -> void:
	if continuous_storm:
		strength = 0.55 * snow_factor
		mist = 0.28 * snow_factor
		if player:
			player.headwind_scale = 1.0
	else:
		var x := player.global_position.x
		# Storm ramps up after the gate (x=2200), hits peak at x=2950, and stays high for ~12 tiles until exit (x=3400).
		strength = smoothstep(2450.0, 2950.0, x)
		mist = smoothstep(2220.0, 2750.0, x)
		player.headwind_scale = 1.0 - 0.05 * mist - 0.55 * strength
		cavern.modulate = Color(0.52, 0.51, 0.72, smoothstep(2850.0, 3320.0, x))
	elapsed += delta
	var gust := 0.85 + 0.15 * sin(elapsed * 5.0)
	if not continuous_storm and strength > 0.78:
		player.shake_camera((strength - 0.78) * 4.0 * gust)
	drift += Vector2((22 + 465 * strength * gust) * wind_factor, 45 + 170 * strength) * delta
	wind.volume_db = linear_to_db(maxf(0.0001, (0.09 * mist + strength * (0.35 if continuous_storm else 0.68)) * gust * wind_factor))
	wind.pitch_scale = 0.72 + strength * 0.35
	hail.volume_db = linear_to_db(maxf(0.0001, (0.18 if continuous_storm else 0.42) * smoothstep(0.55, 1.0, strength)))
	weather.queue_redraw()


func _draw_weather() -> void:
	if mist <= 0.0:
		return
	var size := get_viewport_rect().size
	var screen := Rect2(Vector2.ZERO, size)
	weather.draw_rect(screen, Color(0.48, 0.65, 0.83, mist * 0.18 + strength * 0.21))
	for speed in [0.25, 0.56]:
		var uv := Rect2(Vector2(drift.x * speed, elapsed * 7), size * Vector2(speed + 0.5, 1.65))
		weather.draw_texture_rect_region(fog, screen, uv, Color(0.84, 0.94, 1, mist * 0.24), false, false)
	var ground := (get_canvas_transform() * Vector2(0, ground_y)).y
	for i in int(flakes.size() * strength):
		var f := flakes[i]
		var depth := 0.45 + f.z
		var x := fposmod(f.x * size.x - drift.x * depth + sin(elapsed * 2 + i) * 7, size.x)
		x += (x - size.x * 0.5) * blast * depth
		var y := fposmod(f.y * size.y + drift.y * depth, size.y)
		if i % 8 == 0 and wind_factor > 0.2:
			y = ground - 3 - 18 * absf(sin(elapsed * 3 + i))
		var streak := strength * strength * depth
		weather.draw_line(Vector2(x, y), Vector2(x + 9 * streak * wind_factor, y - 1 - 3 * streak),
			Color(0.91, 0.97, 1, 0.25 + f.z * 0.6), 1.0 if f.z < 0.72 else 2.0)


# Filtered air and short ice impacts loop independently, mixed by distance.
func _storm_loop(ice: bool) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23 if ice else 45
	var stream := AudioStreamWAV.new()
	stream.mix_rate = 22050
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = stream.mix_rate * 5
	var data := PackedByteArray()
	data.resize(stream.loop_end * 2)
	var low := 0.0
	var rumble := 0.0
	var impact := 0.0
	for i in stream.loop_end:
		var noise := rng.randf_range(-1, 1)
		low += (noise - low) * 0.12
		rumble += (low - rumble) * 0.025
		if ice and rng.randf() < 0.003:
			impact = rng.randf_range(0.15, 0.85)
		impact *= 0.975
		var sample := noise * impact if ice else low * 0.65 + rumble * 2.2
		var fade := minf(1, mini(i, stream.loop_end - i) / 100.0)
		data.encode_s16(i * 2, int(clampf(sample, -1, 1) * fade * 32000))
	stream.data = data
	return stream
