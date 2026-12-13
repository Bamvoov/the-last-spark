extends Control

var charges: int = 3
var max_charges: int = 3
var recharge_progress: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(78, 4)


func set_magic(current_charges: int, max_c: int, progress: float) -> void:
	var c := clampi(current_charges, 0, maxi(1, max_c))
	var p := clampf(progress, 0.0, 1.0)
	if charges == c and max_charges == max_c and is_equal_approx(recharge_progress, p):
		return
	charges = c
	max_charges = maxi(1, max_c)
	recharge_progress = p
	queue_redraw()


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	if w <= 2 or h <= 1:
		return

	var gap := 3
	var bar_h := clampf(float(h), 2.0, 3.0)
	var bar_y := floorf((float(h) - bar_h) * 0.5)
	var seg_w := int((w - gap * (max_charges - 1)) / float(max_charges))

	for i in max_charges:
		var sx := float(i * (seg_w + gap))
		# Minimalist empty track line
		draw_rect(Rect2(sx, bar_y, float(seg_w), bar_h), Color(0.08, 0.08, 0.1, 0.65))

		if i < charges:
			# Crisp full white strike bar
			draw_rect(Rect2(sx, bar_y, float(seg_w), bar_h), Color(0.98, 0.98, 1.0, 0.96))
		elif i == charges and recharge_progress > 0.0:
			# Smooth recharging segment over 5 seconds
			var fill_w := float(seg_w) * recharge_progress
			if fill_w >= 1.0:
				draw_rect(Rect2(sx, bar_y, fill_w, bar_h), Color(0.75, 0.75, 0.8, 0.72))
				draw_rect(Rect2(sx + fill_w - 1.0, bar_y, 1.0, bar_h), Color(1.0, 1.0, 1.0, 0.95))
