extends Node

signal stats_changed
signal magic_changed(current_charges: int, max_charges: int, progress: float)
signal evolution_changed(new_evolution: int)
signal shard_collected(level_shards: int, required_shards: int, total_shards: int)
signal boss_started(boss_name: String, max_hp: int)
signal boss_hp_changed(hp: int, max_hp: int)
signal boss_defeated
signal message_shown(text: String)

const SHARDS_PER_LEVEL := 2
const TOTAL_LEVELS := 3
const MAX_MAGIC_CHARGES := 3
const MAGIC_RECHARGE_TIME := 5.0

const LEVEL_PATHS := [
	"res://scenes/levels/Level0_InitialCave.tscn",
	"res://scenes/levels/Level1_DeepCave.tscn",
	"res://scenes/levels/Level2_Caverns.tscn",
	"res://scenes/levels/Level3_NightForest.tscn",
	"res://scenes/levels/Ending_Dawn.tscn",
]

const LEVEL_NAMES := [
	"The Fall: Shattered Sky",
	"Depth I: The Deep Cave",
	"Depth II: The Sunken Caverns",
	"Depth III: The Night Forest",
	"Surface: Dawn Restored",
]

var current_level_index: int = 0
var level_shards: int = 0
var total_shards: int = 0

var max_hp: int = 5
var hp: int = 5
var max_energy: float = 100.0
var energy: float = 100.0
var magic_charges: int = MAX_MAGIC_CHARGES
var magic_max_charges: int = MAX_MAGIC_CHARGES
var magic_recharge_progress: float = 0.0

enum PlayerEvolution { BASE, HALO, WINGED_HALO }

var player_evolution: PlayerEvolution = PlayerEvolution.BASE
var has_soul_beam := false
var has_light_sword: bool = false
var has_light_strike: bool = false
var has_winter_form: bool = false
var boss_active: bool = false


func start_new_game() -> void:
	player_evolution = PlayerEvolution.BASE
	has_soul_beam = false
	current_level_index = 0
	level_shards = 0
	total_shards = 0
	max_hp = 5
	hp = max_hp
	energy = max_energy
	magic_charges = magic_max_charges
	magic_recharge_progress = 0.0
	has_light_sword = false
	has_light_strike = false
	has_winter_form = false
	boss_active = false
	get_tree().change_scene_to_file("res://scenes/levels/Intro_Prequel.tscn")


func load_level(index: int) -> void:
	current_level_index = clampi(index, 0, LEVEL_PATHS.size() - 1)
	level_shards = 0
	if current_level_index <= 2:
		has_soul_beam = false
	hp = max_hp
	energy = max_energy
	magic_charges = magic_max_charges
	magic_recharge_progress = 0.0
	has_light_sword = false
	has_light_strike = false
	has_winter_form = false
	boss_active = false
	get_tree().change_scene_to_file(LEVEL_PATHS[current_level_index])


func restart_current_level() -> void:
	# Subtract shards collected in this level attempt so total stays accurate
	total_shards = maxi(0, total_shards - level_shards)
	if current_level_index <= 2:
		player_evolution = PlayerEvolution.BASE
	elif current_level_index == 3:
		player_evolution = PlayerEvolution.HALO
	load_level(current_level_index)


func set_player_evolution(evo: PlayerEvolution) -> void:
	if player_evolution == evo:
		return
	player_evolution = evo
	evolution_changed.emit(int(evo))
	stats_changed.emit()


func collect_shard() -> void:
	level_shards += 1
	total_shards += 1
	hp = mini(max_hp, hp + 1)
	energy = max_energy
	SoundFX.play_shard()
	shard_collected.emit(level_shards, SHARDS_PER_LEVEL, total_shards)
	stats_changed.emit()
	if level_shards >= SHARDS_PER_LEVEL:
		show_message("All Sun Shards gathered! Ascend through the Sun Gate.")
	else:
		show_message("Sun Shard recovered (%d/%d)" % [level_shards, SHARDS_PER_LEVEL])


func can_exit_level() -> bool:
	return level_shards >= SHARDS_PER_LEVEL


func advance_level() -> void:
	if current_level_index + 1 < LEVEL_PATHS.size():
		SoundFX.play_portal()
		load_level(current_level_index + 1)


func damage_player(amount: int) -> void:
	hp = maxi(0, hp - amount)
	stats_changed.emit()


func heal_player(amount: int) -> void:
	hp = mini(max_hp, hp + amount)
	stats_changed.emit()


func use_energy(amount: float) -> bool:
	if energy >= amount:
		energy -= amount
		stats_changed.emit()
		return true
	return false


func update_magic_state(charges: int, max_c: int, progress: float) -> void:
	magic_charges = charges
	magic_max_charges = max_c
	magic_recharge_progress = progress
	magic_changed.emit(magic_charges, magic_max_charges, magic_recharge_progress)


func restore_energy(amount: float) -> void:
	energy = minf(max_energy, energy + amount)
	stats_changed.emit()


func show_message(text: String) -> void:
	message_shown.emit(text)
