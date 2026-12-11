extends Node2D

@export var level_index: int = 0
@export var level_width: int = 2200
@export var level_height: int = 360
@export var ambient_color: Color = Color(0.32, 0.28, 0.42, 1.0)

const PlayerScene := preload("res://scenes/player/Player.tscn")
const SunShardScene := preload("res://scenes/entities/SunShard.tscn")
const LevelExitScene := preload("res://scenes/entities/LevelExit.tscn")
const HazardSpikesScene := preload("res://scenes/entities/HazardSpikes.tscn")
const ShadowEnemyScene := preload("res://scenes/entities/ShadowEnemy.tscn")
const HUDScene := preload("res://scenes/ui/HUD.tscn")

var player: CharacterBody2D
var world_node: Node2D


func _ready() -> void:
	GameState.current_level_index = level_index
	_setup_lighting()
	_setup_parallax()

	world_node = Node2D.new()
	world_node.name = "WorldGeometry"
	add_child(world_node)

	_build_level()

	# Spawn HUD
	var hud := HUDScene.instantiate()
	add_child(hud)

	if player:
		player.set_camera_limits(0, -120, level_width, level_height)

	if level_index != 0:
		GameState.show_message(GameState.LEVEL_NAMES[level_index])


func _setup_lighting() -> void:
	var mod := CanvasModulate.new()
	mod.color = ambient_color
	add_child(mod)


func _setup_parallax() -> void:
	pass


func _build_level() -> void:
	pass


func add_parallax_layer(tex_path: String, motion_scale: Vector2, mirror_size: Vector2, scale_vec: Vector2 = Vector2.ONE, modulate_col: Color = Color.WHITE) -> void:
	var pbg := get_node_or_null("ParallaxBackground") as ParallaxBackground
	if pbg == null:
		pbg = ParallaxBackground.new()
		pbg.name = "ParallaxBackground"
		add_child(pbg)

	var layer := ParallaxLayer.new()
	layer.motion_scale = motion_scale
	layer.motion_mirroring = mirror_size
	pbg.add_child(layer)

	var spr := Sprite2D.new()
	spr.texture = load(tex_path)
	spr.centered = false
	spr.scale = scale_vec
	spr.modulate = modulate_col
	layer.add_child(spr)


func spawn_player(pos: Vector2) -> void:
	player = PlayerScene.instantiate()
	player.global_position = pos
	add_child(player)


func add_solid_block(x: float, y: float, w: float, h: float, top_tex: Texture2D, fill_tex: Texture2D, tint: Color = Color.WHITE) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector2(x, y)
	world_node.add_child(body)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(w, h)
	shape.shape = rect
	shape.position = Vector2(w * 0.5, h * 0.5)
	body.add_child(shape)

	if fill_tex and h > 32.0:
		var fill_rect := TextureRect.new()
		fill_rect.texture = fill_tex
		fill_rect.stretch_mode = TextureRect.STRETCH_TILE
		fill_rect.position = Vector2(0, 32)
		fill_rect.size = Vector2(w, h - 32)
		fill_rect.modulate = tint
		body.add_child(fill_rect)

	if top_tex:
		var top_rect := TextureRect.new()
		top_rect.texture = top_tex
		top_rect.stretch_mode = TextureRect.STRETCH_TILE
		top_rect.position = Vector2.ZERO
		top_rect.size = Vector2(w, minf(32.0, h))
		top_rect.modulate = tint
		body.add_child(top_rect)

	return body


func add_one_way_platform(x: float, y: float, w: float, tex: Texture2D, tint: Color = Color.WHITE) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector2(x, y)
	world_node.add_child(body)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(w, 12.0)
	shape.shape = rect
	shape.position = Vector2(w * 0.5, 6.0)
	shape.one_way_collision = true
	body.add_child(shape)

	if tex:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.stretch_mode = TextureRect.STRETCH_TILE
		tr.size = Vector2(w, 16.0)
		tr.modulate = tint
		body.add_child(tr)


func add_prop(tex_path: String, pos: Vector2, tint: Color = Color.WHITE, with_light: bool = false, light_col: Color = Color(0.85, 0.45, 1.0)) -> void:
	var spr := Sprite2D.new()
	spr.texture = load(tex_path)
	spr.position = pos
	spr.modulate = tint
	world_node.add_child(spr)
	if with_light:
		var l := PointLight2D.new()
		l.texture = VFXUtil.make_radial_texture(96, Color(light_col.r, light_col.g, light_col.b, 0.9), Color(light_col.r, light_col.g, light_col.b, 0.0))
		l.energy = 0.85
		spr.add_child(l)


func add_spikes(x: float, y: float, w: float) -> void:
	var s := HazardSpikesScene.instantiate()
	s.width = w
	s.position = Vector2(x, y)
	world_node.add_child(s)


func add_shard(pos: Vector2) -> void:
	var shard := SunShardScene.instantiate()
	shard.position = pos
	add_child(shard)


func add_enemy(enemy_type: String, pos: Vector2, patrol_range: float = 90.0) -> void:
	var e := ShadowEnemyScene.instantiate()
	e.enemy_type = enemy_type
	e.patrol_range = patrol_range
	e.position = pos
	add_child(e)


func add_exit(pos: Vector2, requires_boss: bool = false) -> void:
	var ex := LevelExitScene.instantiate()
	ex.requires_boss = requires_boss
	ex.position = pos
	add_child(ex)
