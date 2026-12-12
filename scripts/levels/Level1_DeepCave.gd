extends "res://scripts/levels/LevelBase.gd"

const LightSwordPickupScene := preload("res://scenes/entities/LightSwordPickup.tscn")
const GREYSCALE_SHADER := preload("res://shaders/greyscale.gdshader")


func _setup_parallax() -> void:
	# 2880x1440 scaled by 0.25 -> 720x360 (exact aspect ratio, seamless 720px mirror)
	add_parallax_layer("res://Forest scene stage 1 final.png", Vector2(0.35, 0.0), Vector2(720.0, 0.0), Vector2(0.25, 0.25))
	var pbg := get_node_or_null("ParallaxBackground")
	if pbg:
		var bg_mod := CanvasModulate.new()
		bg_mod.color = Color(0.08, 0.08, 0.11, 1.0)
		pbg.add_child(bg_mod)
		for layer in pbg.get_children():
			for child in layer.get_children():
				if child is Sprite2D:
					var mat := ShaderMaterial.new()
					mat.shader = GREYSCALE_SHADER
					child.material = mat


func _build_level() -> void:
	level_index = 1
	level_width = 1800
	level_height = 360

	# Boundary walls and solid ground aligned with the grass turf in Forest scene stage 1 final.png
	add_solid_block(-32, -160, 32, 560, null, null)
	add_solid_block(level_width, -160, 32, 560, null, null)
	add_solid_block(0, 308, level_width, 64, null, null)

	# Light Sword stuck in stone a few tiles right of spawn
	var sword := LightSwordPickupScene.instantiate()
	sword.position = Vector2(200, 308)
	add_child(sword)

	# Enemies and 2 Sun Shards along the forest floor (no spikes)
	add_enemy("crawler", Vector2(460, 296), 80.0)
	add_shard(Vector2(660, 274))

	add_enemy("wisp", Vector2(960, 225))
	add_enemy("crawler", Vector2(1140, 296), 85.0)
	add_shard(Vector2(1320, 274))

	add_exit(Vector2(1680, 278), false)

	spawn_player(Vector2(72, 296))
	player.set_sprite_scale(2.0)
	player.sword_locked = not GameState.has_light_sword
