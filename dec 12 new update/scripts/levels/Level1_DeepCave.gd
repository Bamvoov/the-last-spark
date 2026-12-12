extends "res://scripts/levels/LevelBase.gd"

const TEX_GROUND := preload("res://DeepCave-CubeAssets/SingleTile/Ground-Base.png")
const TEX_UNDER := preload("res://DeepCave-CubeAssets/SingleTile/UnderGround-Base.png")
const TEX_WOOD := preload("res://DeepCave-CubeAssets/SingleTile/WoodPlatform-Base.png")


func _setup_parallax() -> void:
	var s := Vector2(1.0, 360.0 / 256.0)
	var m := Vector2(640.0, 0.0)
	add_parallax_layer("res://DeepCave-CubeAssets/Background/DeepCaveBG-Static.png", Vector2(0.0, 0.0), m, s)
	add_parallax_layer("res://DeepCave-CubeAssets/Background/DeepCaveBG-Base.png", Vector2(0.1, 0.0), m, s)
	add_parallax_layer("res://DeepCave-CubeAssets/Background/DeepCaveBG-Layer1.png", Vector2(0.22, 0.0), m, s)
	add_parallax_layer("res://DeepCave-CubeAssets/Background/DeepCaveBG-Layer2.png", Vector2(0.38, 0.0), m, s)
	add_parallax_layer("res://DeepCave-CubeAssets/Background/DeepCaveBG-Layer3.png", Vector2(0.55, 0.0), m, s)


func _build_level() -> void:
	level_index = 1
	level_width = 2150
	level_height = 360

	# Left boundary wall
	add_solid_block(-32, -160, 32, 560, TEX_UNDER, TEX_UNDER)
	# Right boundary wall
	add_solid_block(level_width, -160, 32, 560, TEX_UNDER, TEX_UNDER)

	# Starting cave ledge
	add_solid_block(0, 296, 360, 96, TEX_GROUND, TEX_UNDER)
	add_prop("res://DeepCave-CubeAssets/SingleTile/Sign-Direction.png", Vector2(120, 280))
	add_prop("res://DeepCave-CubeAssets/SingleTile/BigCrystal-Base.png", Vector2(56, 264), Color.WHITE, true, Color(0.85, 0.45, 1.0))

	# First jump + spike pit
	add_solid_block(360, 328, 120, 64, TEX_UNDER, TEX_UNDER)
	add_spikes(420, 328, 96)
	add_solid_block(480, 272, 220, 120, TEX_GROUND, TEX_UNDER)
	add_enemy("crawler", Vector2(590, 256), 70.0)

	# Upper secret-ish ledge for Sun Shard #1
	add_one_way_platform(520, 196, 128, TEX_WOOD)
	add_one_way_platform(660, 144, 112, TEX_WOOD)
	add_shard(Vector2(716, 112))
	add_prop("res://DeepCave-CubeAssets/SingleTile/Crystal-Base.png", Vector2(550, 180), Color.WHITE, true)

	# Mid cavern crossing with wisp + gap
	add_solid_block(760, 296, 240, 96, TEX_GROUND, TEX_UNDER)
	add_enemy("wisp", Vector2(880, 190))
	add_spikes(920, 296, 48)

	# Wooden bridge hurdles
	add_one_way_platform(1040, 250, 96, TEX_WOOD)
	add_one_way_platform(1180, 210, 96, TEX_WOOD)
	add_enemy("wisp", Vector2(1230, 130))

	# Second main cavern floor
	add_solid_block(1320, 280, 340, 112, TEX_GROUND, TEX_UNDER)
	add_enemy("crawler", Vector2(1460, 264), 95.0)
	add_prop("res://DeepCave-CubeAssets/SingleTile/Crystal-Base.png", Vector2(1370, 264), Color.WHITE, true)

	# High dash-jump hurdle for Sun Shard #2
	add_one_way_platform(1400, 184, 96, TEX_WOOD)
	add_solid_block(1560, 152, 120, 32, TEX_GROUND, TEX_UNDER)
	add_shard(Vector2(1620, 120))

	# Final climb to Sun Gate
	add_solid_block(1720, 312, 120, 80, TEX_UNDER, TEX_UNDER)
	add_spikes(1780, 312, 96)
	add_solid_block(1840, 248, 310, 144, TEX_GROUND, TEX_UNDER)
	add_enemy("crawler", Vector2(1930, 232), 60.0)
	add_prop("res://DeepCave-CubeAssets/SingleTile/BigCrystal-Base.png", Vector2(2090, 216), Color.WHITE, true, Color(1.0, 0.85, 0.35))

	add_exit(Vector2(2050, 216), false)
	spawn_player(Vector2(72, 260))
	player.set_sprite_scale(player.DEEP_CAVE_SPRITE_SCALE)
