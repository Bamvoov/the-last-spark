extends Node2D

const Sound := preload("res://scripts/levels/MountainSound.gd")
const HEART := preload("res://assets/audio/prequel/heartbeat.ogg")
const SONG := preload("res://assets/audio/prequel/seven_flames.ogg")
const GOLD := Color("ffb326")
const WHITE := Color("fffad1")
const ROOT := Vector2(540, 299)
const WOUND := Vector2(572, 244)
const STRIKE := 8.8
const IMPACT := 9.06

var _actor: CharacterBody2D
var _enemy: CharacterBody2D
var _tree: ShaderMaterial
var _bg_mod: CanvasModulate
var _hud: CanvasLayer
var _start: Vector2
var _enemy_start: Vector2
var _count: int
var _time := 0.0
var _glow := VFXUtil.make_radial_texture(96)
var _impact_position: Vector2
var _song := AudioStreamPlayer.new()


func begin(actor: CharacterBody2D, enemy: CharacterBody2D, tree: ShaderMaterial, bg_mod: CanvasModulate, hud: CanvasLayer) -> void:
	_actor = actor
	_enemy = enemy
	_tree = tree
	_bg_mod = bg_mod
	_hud = hud
	_count = maxi(1, GameState.total_shards)
	_start = actor.position
	_enemy_start = enemy.position
	actor.set_cutscene_locked(true)
	actor.invuln_timer = 0.0
	actor.is_dashing = false
	actor.facing = -1
	if enemy and enemy.get("sprite"):
		enemy.sprite.flip_h = false
	z_index = 8
	var unlit := CanvasItemMaterial.new()
	unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unlit
	add_child(_song)
	Sound.play(self, Sound.STRIKE, -3, ROOT.x, 0.69)
	actor.shake_camera(9.0)


func _process(delta: float) -> void:
	var previous := _time
	_time += delta
	var t := _time
	if t < 0.85:
		var u := minf(t / 0.8, 1.0)
		_actor.position = _start.lerp(global_position + ROOT, u) - Vector2(0, 65.0 * sin(PI * u))
		_actor.visuals.rotation = -1.35 * smoothstep(0.0, 0.75, u)
		if is_instance_valid(_enemy):
			_enemy.position = _enemy_start.lerp(global_position + Vector2(115, 308), smoothstep(0.0, 0.8, t))
	if previous < 0.8 and t >= 0.8:
		_actor.position = global_position + ROOT
		_actor.shake_camera(5.0)
		VFXUtil.spawn_burst(self, ROOT, Color("9c7959"), 24, 96.0)
		if _hud:
			_hud.get_node("MarginContainer").hide()
			_hud.boss_box.hide()
		_song.stream = HEART
		_song.play()
	if previous < 1.68 and t >= 1.68:
		_actor.collapse_to_spark()
		Sound.play(self, Sound.FRACTURE, -5, ROOT.x, 1.29)
		VFXUtil.spawn_burst(self, ROOT, WHITE, 32, 170.0).material = material
	if t >= 0.85 and t < IMPACT and is_instance_valid(_enemy):
		var advance := smoothstep(2.65, 7.45, t)
		_enemy.position.x = global_position.x + lerpf(115.0, 324.0, advance)
		_enemy.position.y = 308.0
		_enemy.play_pursuit(t > 2.65 and t < 7.45)
	if previous < 4.35 and t >= 4.35:
		_song.stream = SONG
		_song.volume_db = -5.0
		_song.play()
		_actor.play_cave_pose(&"idle")
	if t > 4.35:
		_actor.position.y = ROOT.y - 92.0 * smoothstep(5.5, 8.46, t) * (1.0 - smoothstep(10.4, 12.1, t))
		var life_val := 0.26 * smoothstep(4.8, 8.8, t) + 0.74 * smoothstep(9.2, 12.3, t)
		if _tree:
			_tree.set_shader_parameter("heartbeat", smoothstep(4.35, 5.25, t) * (0.72 + sin(t * 5.0) * 0.25))
			_tree.set_shader_parameter("tree_life", life_val)
		if _bg_mod:
			_bg_mod.color = Color(0.28, 0.28, 0.34, 1.0).lerp(Color(0.95, 0.90, 0.85, 1.0), life_val)
	if previous < STRIKE and t >= STRIKE:
		_actor.shake_camera(11.0)
		Sound.play(self, Sound.RUSH, -2, ROOT.x, 0.76)
	if previous < IMPACT and t >= IMPACT and is_instance_valid(_enemy):
		_impact_position = _enemy.position
		_enemy.play_collapse(GOLD)
		_actor.shake_camera(15.0)
		Sound.play(self, Sound.STONE, -3, 270.0, 0.69)
		var embers := VFXUtil.spawn_burst(self, Vector2(310, 202), GOLD, 94, 285.0)
		embers.material = material
		embers.gravity = Vector2(-94, -32)
	if t >= IMPACT and is_instance_valid(_enemy):
		_enemy.position.x = _impact_position.x - 34.0 * smoothstep(IMPACT, IMPACT + 0.35, t)
		_enemy.set_dissolve(smoothstep(IMPACT + 0.68, 10.23, t))
		if t >= 10.24:
			_enemy.queue_free()
			GameState.boss_active = false
			GameState.set_player_evolution(GameState.PlayerEvolution.WINGED_HALO)
			GameState.boss_defeated.emit()
	if t >= 13.8:
		set_process(false)
		GameState.advance_level.call_deferred()
	queue_redraw()


func _halo(at: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(_glow, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


func _draw() -> void:
	var t := _time
	var center := _actor.position - global_position
	if t < 1.68:
		return
	var rise := smoothstep(4.35, 6.5, t)
	var charge := smoothstep(6.3, STRIKE, t)
	var release := smoothstep(STRIKE, 9.35, t)
	var after := 1.0 - smoothstep(9.1, 10.6, t)
	var orbit := Vector2(ROOT.x, lerpf(272.0, 207.0, rise))
	var radius := (50.0 + rise * 41.0 - charge * 39.0) * (1.0 - release)
	if t < 9.35:
		_halo(center, 45.0 + charge * 105.0, Color(GOLD, 0.45 + charge * 0.44))
		for i in _count:
			var angle := TAU * i / float(_count) + rise * 1.9 + charge * TAU
			var radial := Vector2.from_angle(angle)
			var scattered := ROOT + Vector2(radial.x * 76.0, -6.0 - absf(radial.y) * 21.0)
			var burst := smoothstep(1.68, 2.25, t)
			var point := ROOT.lerp(scattered, burst) - Vector2(0.0, 72.0 * sin(burst * PI))
			point = point.lerp(orbit + radial * radius, smoothstep(2.4, 4.9, t))
			if t > 4.35:
				_filament(WOUND, point, i, rise * (1.0 - release))
				if charge > 0.0:
					_filament(point, center, i, charge * (1.0 - release))
			_halo(point, 19.0 + rise * 12.0, Color(GOLD, 0.7))
			var axis := Vector2.from_angle(angle + t * 2.0)
			var across := axis.orthogonal()
			for side in [-1, 1]:
				var split: Vector2 = point + axis * side * (1.0 + 3.0 * (1.0 - rise))
				draw_colored_polygon(PackedVector2Array([split - across * 4.0, split + axis * side * 9.0, split + across * 4.0]), WHITE if side == 1 else GOLD)
	if t > 6.2 and t < STRIKE:
		draw_arc(center, 112.0 - 88.0 * charge, 0.0, TAU, 80, Color(WHITE, charge), 1.6)
		_halo(center, 78.0 * charge, WHITE)
	if t >= STRIKE and t < 10.6:
		var end := center - Vector2(555.0 * smoothstep(STRIKE, 9.24, t), 0.0)
		var width := (28.0 + 69.0 * smoothstep(STRIKE, 9.3, t)) * after
		draw_line(center, end, Color(1.0, 0.53, 0.06, 0.34), width * 1.6)
		draw_line(center, end, GOLD, width)
		draw_line(center, end, WHITE, width * 0.65)
		for i in 24:
			var trail := center.lerp(end, fposmod(t * 2.8 + i * 0.13, 1.0))
			trail.y += sin(i * 7.7) * width * 0.8
			draw_line(trail, trail + Vector2(46.0, 0.0), Color(WHITE, after), 2.0)
		_halo(center, 160.0 * after, WHITE)
		if t >= IMPACT:
			var wave := smoothstep(IMPACT, 10.24, t)
			draw_arc(Vector2(324.0, 207.0), 320.0 * wave, 0.0, TAU, 96, Color(WHITE, 1.0 - wave), 5.0)
			draw_rect(Rect2(-40, -40, 720, 440), Color(WHITE, 0.62 * (1.0 - smoothstep(IMPACT, 9.42, t))))
	if t > 12.65:
		draw_rect(Rect2(-40, -40, 720, 440), Color(WHITE, smoothstep(12.65, 13.75, t)))


func _filament(start: Vector2, end: Vector2, index: int, strength: float) -> void:
	var arc := PackedVector2Array()
	for j in 21:
		var u := j / 20.0
		var bend := sin(PI * u) * (18.0 + 12.0 * sin(index + _time * 4.0))
		arc.append(start.lerp(end, u) - Vector2(0.0, bend))
	draw_polyline(arc, Color(GOLD, 0.45 * strength), 1.5, true)
	var spark := arc[int(fposmod(_time * 1.35 + index * 0.28, 1.0) * 20.0)]
	_halo(spark, 11.0, Color(WHITE, strength))
