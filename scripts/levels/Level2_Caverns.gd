extends "res://scripts/levels/LevelBase.gd"


func _make_atlas(rect: Rect2) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = load("res://caverns-files-web/caverns-files-web/layers/tiles.png")
	at.region = rect
	return at


func _setup_parallax() -> void:
	add_parallax_layer("res://caverns-files-web/caverns-files-web/layers/background.png", Vector2(0.08, 0.0), Vector2(384.0, 0.0), Vector2(2.0, 360.0 / 288.0))
	add_parallax_layer("res://caverns-files-web/caverns-files-web/layers/back-walls.png", Vector2(0.28, 0.0), Vector2(512.0, 0.0), Vector2(1.0, 360.0 / 288.0))


func _build_level() -> void:
	level_index = 2
	level_width = 2350
	level_height = 360

	var top_tex := _make_atlas(Rect2(128, 144, 64, 32))
	var fill_tex := _make_atlas(Rect2(192, 192, 64, 64))
	var wood_tex := load("res://DeepCave-CubeAssets/SingleTile/WoodPlatform-Base.png")

	add_solid_block(-32, -160, 32, 560, fill_tex, fill_tex)
	add_solid_block(level_width, -160, 32, 560, fill_tex, fill_tex)

	# Entrance plateau
	add_solid_block(0, 296, 300, 96, top_tex, fill_tex)
	add_prop("res://DeepCave-CubeAssets/SingleTile/Crystal-Base.png", Vector2(60, 280), Color(0.8, 0.7, 1.0), true, Color(0.65, 0.45, 1.0))

	# Ascending cavern pillars + spikes
	add_solid_block(340, 256, 130, 128, top_tex, fill_tex)
	add_solid_block(510, 216, 130, 168, top_tex, fill_tex)
	add_enemy("crawler", Vector2(575, 200), 45.0)

	# Spike valley + upper shard #1
	add_solid_block(640, 320, 220, 64, fill_tex, fill_tex)
	add_spikes(750, 320, 180)
	add_one_way_platform(690, 208, 96, wood_tex, Color(0.75, 0.65, 0.9))
	add_one_way_platform(820, 152, 96, wood_tex, Color(0.75, 0.65, 0.9))
	add_shard(Vector2(868, 120))
	add_enemy("wisp", Vector2(780, 110))

	# Mid cavern bridge
	add_solid_block(900, 264, 280, 128, top_tex, fill_tex)
	add_enemy("crawler", Vector2(1040, 248), 95.0)
	add_enemy("wisp", Vector2(1140, 170))

	# Dash chasm
	add_solid_block(1260, 248, 128, 140, top_tex, fill_tex)
	add_solid_block(1470, 224, 140, 160, top_tex, fill_tex)
	add_enemy("wisp", Vector2(1420, 145))

	# Vertical shaft for Shard #2
	add_solid_block(1660, 280, 240, 112, top_tex, fill_tex)
	add_spikes(1770, 280, 64)
	add_one_way_platform(1680, 196, 80, wood_tex, Color(0.75, 0.65, 0.9))
	add_one_way_platform(1790, 136, 96, wood_tex, Color(0.75, 0.65, 0.9))
	add_shard(Vector2(1838, 102))

	# Final stretch to Sun Gate
	add_solid_block(1940, 264, 410, 128, top_tex, fill_tex)
	add_enemy("crawler", Vector2(2040, 248), 70.0)
	add_enemy("wisp", Vector2(2150, 165))
	add_exit(Vector2(2260, 232), false)

	spawn_player(Vector2(64, 260))
	GameState.has_light_sword = true
