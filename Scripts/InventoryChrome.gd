extends Control
## Subtle machined edge accents drawn over the main console.

const ACCENT := Color(0.33, 0.80, 0.74, 0.95)
const FAINT := Color(0.82, 0.88, 0.90, 0.20)

var _accent: Color = ACCENT


func set_accent(color: Color) -> void:
	_accent = color
	queue_redraw()


func _draw() -> void:
	var s := get_rect().size
	var pad := 2.0
	var length := 18.0

	for corner in [
		[Vector2(pad, pad), Vector2(1, 1)],
		[Vector2(s.x - pad, pad), Vector2(-1, 1)],
		[Vector2(s.x - pad, s.y - pad), Vector2(-1, -1)],
		[Vector2(pad, s.y - pad), Vector2(1, -1)],
	]:
		var p: Vector2 = corner[0]
		var d: Vector2 = corner[1]
		draw_line(p, p + Vector2(d.x * length, 0), FAINT, 1.0)
		draw_line(p, p + Vector2(0, d.y * length), FAINT, 1.0)

	# Accent tab on the top rail, mirrored faint tab on the bottom rail.
	draw_rect(Rect2(24.0, 0.0, 36.0, 2.0), _accent)
	draw_rect(Rect2(s.x - 60.0, s.y - 2.0, 36.0, 2.0), Color(_accent.r, _accent.g, _accent.b, 0.40))
