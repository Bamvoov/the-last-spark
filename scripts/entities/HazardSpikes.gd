extends Area2D

@export var width: float = 64.0
@export var damage: int = 1


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	var shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape and shape.shape is RectangleShape2D:
		var rect := shape.shape.duplicate() as RectangleShape2D
		rect.size = Vector2(width - 6.0, 12.0)
		shape.shape = rect
		shape.position = Vector2(0, -6.0)


func _draw() -> void:
	var step := 12.0
	var count := int(width / step)
	var start_x := -width * 0.5
	for i in count:
		var x0 := start_x + i * step
		var pts := PackedVector2Array([
			Vector2(x0, 0),
			Vector2(x0 + step * 0.5, -14),
			Vector2(x0 + step, 0),
		])
		draw_colored_polygon(pts, Color(0.28, 0.08, 0.35, 1.0))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2]]), Color(0.85, 0.25, 0.55, 0.9), 1.5)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage, Vector2(0, -240.0))
