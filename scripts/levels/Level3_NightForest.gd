extends "res://scripts/levels/LevelBase.gd"

const TREE_TEX := preload("res://level3-tree.png")
const GREYSCALE_SHADER := preload("res://shaders/greyscale.gdshader")

var _bg_mat: ShaderMaterial
var _bg_mod: CanvasModulate


func _ready() -> void:
	super._ready()
	if player:
		player.set_camera_limits(0, 0, level_width, level_height)


func _setup_parallax() -> void:
	_bg_mat = ShaderMaterial.new()
	_bg_mat.shader = GREYSCALE_SHADER
	_bg_mat.set_shader_parameter("desaturation", 1.0)

	var pbg := ParallaxBackground.new()
	pbg.name = "ParallaxBackground"
	add_child(pbg)

	_bg_mod = CanvasModulate.new()
	_bg_mod.color = Color(0.28, 0.28, 0.34, 1.0)
	pbg.add_child(_bg_mod)

	var bg_layer := ParallaxLayer.new()
	bg_layer.motion_scale = Vector2(1.0, 1.0)
	bg_layer.motion_mirroring = Vector2.ZERO
	pbg.add_child(bg_layer)

	var bg_fill := ColorRect.new()
	bg_fill.color = Color(0.06, 0.06, 0.08, 1.0)
	bg_fill.position = Vector2(0, 0)
	bg_fill.size = Vector2(640, 360)
	bg_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_layer.add_child(bg_fill)

	# level3-tree.png is 2880x1440 -> fit cleanly to locked 640x360 frame
	var tree_spr := Sprite2D.new()
	tree_spr.texture = TREE_TEX
	tree_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tree_spr.centered = false
	tree_spr.scale = Vector2(640.0 / 2880.0, 360.0 / 1440.0)
	tree_spr.material = _bg_mat
	bg_layer.add_child(tree_spr)


func _build_level() -> void:
	level_index = 3
	level_width = 640
	level_height = 360

	# Boundary walls and ground aligned with the grass line in level3-tree.png (y = 308)
	add_solid_block(-32, -160, 32, 560, null, null)
	add_solid_block(level_width, -160, 32, 560, null, null)
	add_solid_block(0, 308, level_width, 64, null, null)

	# Final Sun Gate at the base of the Great Tree
	add_exit(Vector2(576, 276), false)

	spawn_player(Vector2(72, 296))
	player.set_sprite_scale(2.0)
	GameState.has_light_sword = true
	GameState.has_light_strike = true
	GameState.has_winter_form = true
