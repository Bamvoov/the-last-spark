extends "res://scripts/levels/LevelBase.gd"

const TEX_GROUND := preload("res://DeepCave-CubeAssets/SingleTile/Ground-Base.png")
const TEX_UNDER := preload("res://DeepCave-CubeAssets/SingleTile/UnderGround-Base.png")
const TEX_WOOD := preload("res://DeepCave-CubeAssets/SingleTile/WoodPlatform-Base.png")
const BossScene := preload("res://scenes/entities/BossUmbralEclipse.tscn")


func _setup_parallax() -> void:
	var s := Vector2(640.0 / 620.0, 1.0)
	var m := Vector2(640.0, 0.0)
	add_parallax_layer("res://NightForest/Layers/1.png", Vector2(0.05, 0.0), m, s)
	add_parallax_layer("res://NightForest/Layers/2.png", Vector2(0.12, 0.0), m, s)
	add_parallax_layer("res://NightForest/Layers/3.png", Vector2(0.22, 0.0), m, s)
	add_parallax_layer("res://NightForest/Layers/4.png", Vector2(0.34, 0.0), m, s)
	add_parallax_layer("res://NightForest/Layers/5.png", Vector2(0.48, 0.0), m, s)
	add_parallax_layer("res://NightForest/Layers/6.png", Vector2(0.62, 0.0), m, s)


func _build_level() -> void:
	level_index = 3
	level_width = 2400
	level_height = 360

	var forest_tint := Color(0.62, 0.84, 0.96, 1.0)
	var wood_tint := Color(0.7, 0.85, 0.9, 1.0)

	add_solid_block(-32, -160, 32, 560, TEX_UNDER, TEX_UNDER, forest_tint)
	add_solid_block(level_width, -160, 32, 560, TEX_UNDER, TEX_UNDER, forest_tint)

	# Forest approach
	add_solid_block(0, 296, 340, 96, TEX_GROUND, TEX_UNDER, forest_tint)
	add_prop("res://DeepCave-CubeAssets/SingleTile/Sign-Direction.png", Vector2(110, 280), forest_tint)

	# Gauntlet 1 + Shard #1
	add_solid_block(390, 256, 160, 128, TEX_GROUND, TEX_UNDER, forest_tint)
	add_enemy("crawler", Vector2(470, 240), 55.0)
	add_one_way_platform(580, 192, 96, TEX_WOOD, wood_tint)
	add_shard(Vector2(628, 158))

	add_solid_block(700, 288, 260, 104, TEX_GROUND, TEX_UNDER, forest_tint)
	add_spikes(810, 288, 72)
	add_enemy("wisp", Vector2(830, 170))

	# Gauntlet 2 + Shard #2
	add_one_way_platform(1010, 232, 96, TEX_WOOD, wood_tint)
	add_one_way_platform(1160, 184, 96, TEX_WOOD, wood_tint)
	add_enemy("wisp", Vector2(1120, 110))

	add_solid_block(1300, 272, 260, 112, TEX_GROUND, TEX_UNDER, forest_tint)
	add_enemy("crawler", Vector2(1430, 256), 85.0)
	add_one_way_platform(1380, 168, 96, TEX_WOOD, wood_tint)
	add_shard(Vector2(1428, 134))

	# Bridge into Boss Arena
	add_solid_block(1610, 288, 790, 104, TEX_GROUND, TEX_UNDER, forest_tint)
	add_one_way_platform(1820, 212, 96, TEX_WOOD, wood_tint)
	add_one_way_platform(2080, 212, 96, TEX_WOOD, wood_tint)
	add_prop("res://DeepCave-CubeAssets/SingleTile/BigCrystal-Base.png", Vector2(1740, 256), forest_tint, true, Color(0.7, 0.4, 1.0))

	# Final Boss: Umbral Eclipse
	var boss := BossScene.instantiate()
	boss.position = Vector2(2150, 180)
	boss.arena_left_x = 1750.0
	boss.arena_right_x = 2320.0
	boss.arena_floor_y = 288.0
	add_child(boss)

	# Final Sun Gate (requires 2 shards + boss defeated)
	add_exit(Vector2(2320, 256), true)

	spawn_player(Vector2(64, 260))
	GameState.has_light_sword = true
