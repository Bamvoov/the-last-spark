extends "res://scripts/levels/LevelBase.gd"

const TREE_TEX := preload("res://level3-tree.png")
const Boss := preload("res://scenes/entities/BossUmbralEclipse.tscn")
const Finale := preload("res://scripts/levels/TreeFinale.gd")
const Sound := preload("res://scripts/levels/MountainSound.gd")
const SCREEN_SIZE := Vector2(640, 360)
const CLEARING := 1280
const ROOT := Vector2(CLEARING + 504, 299)
const ROOT_TOUCH_RADIUS := 18.0
var _bg_mat := ShaderMaterial.new()
var _boss: CharacterBody2D
var _discovered := false
var _time := 0.0
var _dread := 0.0
var _light := VFXUtil.make_radial_texture(32)


func _ready() -> void:
	super._ready()
	if player:
		player.set_camera_limits(0, 0, level_width, level_height)
	if not GameState.forest_arrival.is_empty():
		_arrive(GameState.forest_arrival)
		GameState.forest_arrival = {}


func _arrive(motion: Dictionary) -> void:
	player.position.y = motion.height
	player.velocity = motion.velocity
	player.facing = motion.facing
	player.air_jumps_left = motion.air_jumps
	player.can_air_dash = motion.air_dash
	player.dash_cd_timer = motion.dash_cd
	var curtain := CanvasLayer.new()
	curtain.layer = 2
	add_child(curtain)
	var fog := ColorRect.new()
	fog.color = Color("060711")
	fog.size = Vector2(640, 360)
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.add_child(fog)
	var title: Label = $HUD.msg_label
	title.text = "DEPTH III — THE NIGHT FOREST"
	title.modulate.a = 0.0
	var reveal := create_tween()
	reveal.tween_property(fog, "modulate:a", 0.0, 0.48)
	reveal.tween_callback(curtain.queue_free)
	reveal.tween_property(title, "modulate:a", 1.0, 0.86)


func _setup_parallax() -> void:
	var forest := Sprite2D.new()
	forest.texture = TREE_TEX
	forest.centered = false
	forest.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	forest.scale = Vector2(CLEARING + SCREEN_SIZE.x, SCREEN_SIZE.y) / TREE_TEX.get_size()
	_bg_mat.shader = preload("res://shaders/light_tree.gdshader")
	_bg_mat.set_shader_parameter("clearing_x", float(CLEARING))
	_bg_mat.set_shader_parameter("heartbeat", 0.0)
	forest.material = _bg_mat
	forest.z_index = -4
	add_child(forest)


func _build_level() -> void:
	level_index = 3
	level_width = CLEARING + 640
	level_height = 360
	add_solid_block(-32, -160, 32, 560, null, null)
	add_solid_block(level_width, -160, 32, 560, null, null)
	add_solid_block(0, 308, level_width, 64, null, null)
	spawn_player(Vector2(72, 296))
	player.set_sprite_scale(2.0)
	GameState.has_light_sword = true
	GameState.has_light_strike = true
	GameState.has_winter_form = true
	GameState.has_soul_beam = true
	GameState.max_hp = 10
	GameState.hp = 10
	for x in [466, 1064]:
		var shard := SunShardScene.instantiate()
		shard.position = Vector2(x, 278)
		shard.attract = true
		add_child(shard)


func _process(delta: float) -> void:
	_time += delta
	_bg_mat.set_shader_parameter("mist_time", _time)
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if not _discovered and player.position.distance_squared_to(ROOT) <= ROOT_TOUCH_RADIUS * ROOT_TOUCH_RADIUS:
		_discovered = true
		_discover()


func _draw() -> void:
	for i in 41:
		var point := Vector2(42 + i * 44 + sin(i + _time) * 9, 190 + fposmod(i * 71, 100) + cos(i + _time) * 7)
		var color := Color("ffe191").lerp(Color("ba52ff"), smoothstep(CLEARING - 450, CLEARING + 68, point.x))
		color.a = (0.6 + sin(_time * 2 + i) * 0.32) * (1.0 - _dread * 0.88)
		draw_texture_rect(_light, Rect2(point - Vector2.ONE * 9, Vector2.ONE * 18), false, color)
		draw_rect(Rect2(point, Vector2.ONE * 2), color)


func _discover() -> void:
	var camera := player.camera as Camera2D
	var start := camera.get_screen_center_position().x - SCREEN_SIZE.x * 0.5
	player.set_cutscene_locked(true)
	player.is_dashing = false
	player.dash_timer = 0.0
	player.facing = -1
	add_solid_block(CLEARING - 32, -160, 32, 560, null, null)
	var rumble := Sound.play(self, Sound.BELOW, -29, CLEARING + 8, 0.72)
	var warning := create_tween().set_parallel()
	warning.tween_method(_settle, start, float(CLEARING), 0.88).set_trans(Tween.TRANS_SINE)
	# The cutscene lock suspends gravity, so finish an interrupted jump on the floor.
	warning.tween_property(player, "position:y", 299.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	warning.tween_property(rumble, "volume_db", -9.0, 1.55)
	warning.tween_method(_build_dread, 0.0, 1.0, 1.6)
	await warning.finished
	_boss = Boss.instantiate()
	_boss.player = player
	_boss.left = CLEARING
	_boss.entrance_stop_x = CLEARING + SCREEN_SIZE.x * 0.25
	_boss.last_stand.connect(_last_stand, CONNECT_ONE_SHOT)
	_boss.entrance_finished.connect(_start_duel, CONNECT_ONE_SHOT)
	add_child(_boss)


func _build_dread(amount: float) -> void:
	_set_dread(amount)
	player.shake_camera(amount * (1.5 + 0.7 * sin(_time * 13.0)))


func _set_dread(amount: float) -> void:
	_dread = amount
	_bg_mat.set_shader_parameter("dread", amount)


func _start_duel() -> void:
	player.slash_reach_multiplier = 1.4
	player.set_cutscene_locked(false)
	create_tween().tween_method(_set_dread, _dread, 0.0, 1.15)


func _settle(left: float) -> void:
	player.set_camera_limits(roundi(left), 0, level_width, 360)


func _last_stand() -> void:
	player.slash_reach_multiplier = 1.0
	var finale := Finale.new()
	finale.position.x = CLEARING
	add_child(finale)
	finale.begin(player, _boss, _bg_mat, $HUD)
