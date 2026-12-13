extends StaticBody2D

signal opened

const Sound := preload("res://scripts/levels/MountainSound.gd")
var _seam := Node2D.new()
var _breaking := false
var _time := 0.0
var _spread := 0.0


func awaken() -> void:
	add_child(_seam)
	_seam.draw.connect(_draw_cracks)
	var material := CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_seam.material = material
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	_seam.queue_redraw()


func _draw_cracks() -> void:
	var light := 0.68 + sin(_time * 4.0) * 0.2 + _spread
	var seam := PackedVector2Array([Vector2(3, 505), Vector2(12, 491), Vector2(3, 481),
		Vector2(9, 468), Vector2(4, 451), Vector2(8, 444), Vector2(7, 420)])
	for i in range(1, seam.size()):
		var part := clampf(_time * 3.5 + _spread * 6.0 - i + 1.0, 0.0, 1.0)
		var a := seam[i - 1]
		var b := a.lerp(seam[i], part)
		_seam.draw_line(a, b, Color(1.0, 0.57, 0.06, 0.24 * light), 7.0)
		_seam.draw_line(a, b, Color(1.0, 0.9, 0.44, light), 1.7)
		if _spread > 0:
			_seam.draw_line(a, a + Vector2(12 if i % 2 else -6, -16) * _spread, Color("fff2ae"), 1.5)


func receive_soul_beam() -> void:
	if _breaking:
		return
	_breaking = true
	var foot := global_position + Vector2(6, 508)
	var level := get_parent().get_parent()
	Sound.play(level, Sound.FRACTURE, -6, foot.x, 0.8)
	var crack := create_tween()
	crack.tween_property(self, "_spread", 1.0, 0.44)
	await crack.finished
	Sound.play(level, Sound.STONE, -7, foot.x, 0.85)
	VFXUtil.spawn_burst(level, foot - Vector2(0, 60), Color("bdeaff"), 28, 165)
	for i in 13:
		var shard := Polygon2D.new()
		shard.polygon = PackedVector2Array([Vector2(-5, 6), Vector2(0, -16), Vector2(6, 2), Vector2(2, 9)])
		shard.color = Color("6592b9").lerp(Color("d5f4ff"), randf())
		shard.position = foot - Vector2(0, randf_range(10, 120))
		level.add_child(shard)
		var fall := shard.create_tween().set_parallel()
		var duration := randf_range(0.32, 0.68)
		fall.tween_property(shard, "position:y", foot.y, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_property(shard, "position:x", foot.x + randf_range(-76, 95), duration)
		fall.tween_property(shard, "rotation", randf_range(-4, 4), duration)
		fall.tween_property(shard, "modulate:a", 0.0, 0.24).set_delay(duration * 0.72)
		fall.chain().tween_callback(shard.queue_free)
	opened.emit()
	queue_free()
