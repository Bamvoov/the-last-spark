extends "res://scripts/levels/LevelBase.gd"


func _setup_parallax() -> void:
	var sy := 360.0 / 637.0
	var sx := 0.68
	add_parallax_layer("res://initial-cave.png", Vector2(0.35, 0.0), Vector2.ZERO, Vector2(sx, sy), Color(0.52, 0.52, 0.58, 1.0))


func _build_level() -> void:
	level_index = 0
	level_width = 800
	level_height = 360

	# Invisible boundary walls and cave floor aligned with initial-cave.png floor
	add_solid_block(-32, -240, 32, 640, null, null)
	add_solid_block(level_width, -240, 32, 640, null, null)
	add_solid_block(0, 304, level_width, 64, null, null)
	# Subtle rock step near the end so single jump is used naturally
	add_solid_block(480, 278, 110, 26, null, null)

	# Exit gate to Depth I (no shards needed on the intro fall)
	var ex := LevelExitScene.instantiate()
	ex.requires_boss = false
	ex.required_shards = 0
	ex.position = Vector2(720, 276)
	add_child(ex)

	# Spawn player high in the sky so they fall into the dimmed cave as a light blob
	spawn_player(Vector2(180, -90))
	player.blob_only_mode = true
	player.intro_falling = true
	player.set_camera_limits(0, -140, level_width, level_height)
