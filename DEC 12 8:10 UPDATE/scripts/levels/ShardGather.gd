extends Node2D

const MOTE_COUNT := 56
const GOLD := Color(1.0, 0.76, 0.26)
var elapsed := 0.0


func _ready() -> void:
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded
	z_index = 3


func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()


func _draw() -> void:
	# Stagger the paths so the outer sparks arrive just before the reveal.
	for i in MOTE_COUNT:
		var delay := 0.22 + float(i % 14) * 0.073
		var travel := 1.05 + float(i % 5) * 0.11
		var t := (elapsed - delay) / travel
		if t <= 0.0 or t >= 1.0:
			continue
		var angle := i * 2.39996 + t * t * 3.6
		var radius := (50.0 + (i * 31) % 68) * (1.0 - t * t)
		var pos := Vector2.from_angle(angle) * radius
		pos.y *= 0.46
		var alpha := smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.9, 1.0, t))
		var tint := GOLD.lerp(Color.WHITE, t)
		draw_circle(pos, 3.0, Color(GOLD, alpha * 0.13))
		draw_rect(Rect2(pos.round(), Vector2.ONE * (1 + i % 2)), Color(tint, alpha))

	var bloom := smoothstep(1.5, 2.7, elapsed) * (1.0 - smoothstep(2.8, 3.35, elapsed))
	if bloom > 0.0:
		for i in range(16, 0, -1):
			draw_circle(Vector2.ZERO, (14.0 + i * 1.6) * bloom, Color(GOLD, 0.085 * bloom))
		draw_circle(Vector2.ZERO, 21.0 * bloom, Color(1.0, 0.97, 0.82, bloom))
