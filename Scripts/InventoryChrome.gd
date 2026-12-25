extends Control
## Machined corner hardware drawn over the field-case console.

const BRASS := Color(0.86, 0.71, 0.49, 0.9)
const BRASS_FAINT := Color(0.86, 0.71, 0.49, 0.28)
const CORAL := Color(1.0, 0.369, 0.478, 0.95)


func _draw() -> void:
	var s := get_rect().size
	var pad := 3.0
	var len := 22.0
	var x1 := s.x - pad
	var y1 := s.y - pad

	for corner in [
		[Vector2(pad, pad), Vector2(1, 1)],
		[Vector2(x1, pad), Vector2(-1, 1)],
		[Vector2(x1, y1), Vector2(-1, -1)],
		[Vector2(pad, y1), Vector2(1, -1)],
	]:
		var p: Vector2 = corner[0]
		var d: Vector2 = corner[1]
		draw_line(p, p + Vector2(d.x * len, 0), BRASS, 2.0)
		draw_line(p, p + Vector2(0, d.y * len), BRASS, 2.0)
		var inner := p + Vector2(d.x * 5.0, d.y * 5.0)
		draw_line(inner, inner + Vector2(d.x * (len - 8.0), 0), BRASS_FAINT, 1.0)

	# Single coral signal bar on the top-left rail.
	draw_rect(Rect2(26.0, 4.0, 18.0, 3.0), CORAL)
