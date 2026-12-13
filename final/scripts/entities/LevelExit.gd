extends Area2D

@export var requires_boss: bool = false
@export var required_shards: int = -1
@export var invisible_portal: bool = false
@export var portal_height: float = 0.0

@export var vertical_portal: bool = false

var _transitioning := false
var _t: float = 0.0
var _boss_done: bool = false
var _cooldown_msg: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	GameState.boss_defeated.connect(func(): _boss_done = true)
	if portal_height > 0.0:
		var shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
		if shape:
			var rect := RectangleShape2D.new()
			rect.size = Vector2(48.0, portal_height)
			shape.shape = rect
	var light := get_node_or_null("PointLight2D") as PointLight2D
	if light:
		if invisible_portal:
			light.enabled = false
		elif light.texture == null:
			light.texture = VFXUtil.make_radial_texture(160, Color(1.0, 0.92, 0.55, 1.0), Color(1.0, 0.7, 0.2, 0.0))


func _process(delta: float) -> void:
	_t += delta
	if _cooldown_msg > 0.0:
		_cooldown_msg -= delta
	var unlocked := _is_unlocked()
	var light := get_node_or_null("PointLight2D") as PointLight2D
	if light:
		light.energy = (1.6 + sin(_t * 4.0) * 0.25) if unlocked else 0.35
	queue_redraw()


func _is_unlocked() -> bool:
	var req := GameState.SHARDS_PER_LEVEL if required_shards < 0 else required_shards
	if GameState.level_shards < req:
		return false
	if requires_boss and not _boss_done:
		return false
	return true


func _draw() -> void:
	if invisible_portal:
		return
	var unlocked := _is_unlocked()
	var ring_col := Color(1.0, 0.9, 0.4, 0.9) if unlocked else Color(0.45, 0.35, 0.55, 0.5)
	var core_col := Color(1.0, 0.98, 0.8, 0.75) if unlocked else Color(0.2, 0.15, 0.3, 0.35)
	if vertical_portal:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 2.15))
		draw_circle(Vector2.ZERO, 28.0, Color(ring_col, 0.12))
	draw_circle(Vector2.ZERO, 20.0, core_col)
	draw_arc(Vector2.ZERO, 22.0 + sin(_t * 4.0) * 2.0, 0.0, TAU, 28, ring_col, 3.0, true)
	if unlocked:
		draw_arc(Vector2.ZERO, 14.0, _t * 2.0, _t * 2.0 + PI * 1.4, 18, Color(1, 1, 0.9, 0.9), 2.5, true)


func _on_body_entered(body: Node2D) -> void:
	if _transitioning or not body.is_in_group("player"):
		return
	if _is_unlocked():
		_transitioning = true
		GameState.advance_level.call_deferred()
	elif _cooldown_msg <= 0.0:
		_cooldown_msg = 1.5
		if requires_boss and not _boss_done:
			GameState.show_message("Defeat the boss to open the Sun Gate!")
		else:
			GameState.show_message("Gather %d more Sun Shard(s) to open the Sun Gate!" % (GameState.SHARDS_PER_LEVEL - GameState.level_shards))
