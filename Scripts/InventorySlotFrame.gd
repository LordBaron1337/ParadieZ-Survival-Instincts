extends Control
## Subtle hardware details layered over a slot's StyleBox:
## a top bevel glint, empty-well registration mark, selection brackets and rarity ticks.

const ACCENT := Color(0.33, 0.80, 0.74, 0.98)
const LIGHT := Color(0.90, 0.94, 0.95, 0.85)
const EMBOSS := Color(0.82, 0.88, 0.90, 0.10)

var hovered: bool = false
var selected: bool = false
var occupied: bool = false
var rarity_color: Color = Color(0.62, 0.68, 0.70, 0.8)


func set_state(is_hovered: bool, is_selected: bool, is_occupied: bool) -> void:
	hovered = is_hovered
	selected = is_selected
	occupied = is_occupied
	queue_redraw()


func set_rarity_color(color: Color) -> void:
	rarity_color = color
	queue_redraw()


func _draw() -> void:
	var s := get_rect().size
	var pad := 3.0

	# Thin bevel glint along the top inner edge.
	draw_line(
		Vector2(pad + 2.0, 1.5),
		Vector2(s.x - pad - 2.0, 1.5),
		Color(1, 1, 1, 0.11 if hovered else 0.05),
		1.0
	)

	if not occupied:
		var mid := s * 0.5
		draw_line(mid + Vector2(-3, 0), mid + Vector2(3, 0), EMBOSS, 1.0)
		draw_line(mid + Vector2(0, -3), mid + Vector2(0, 3), EMBOSS, 1.0)
		return

	if selected:
		draw_rect(Rect2(Vector2(2, 2), s - Vector2(4, 4)), Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.18), false, 1.0)
		_draw_brackets(s, pad, 11.0, ACCENT, 2.0)
	elif hovered:
		_draw_brackets(s, pad, 8.0, LIGHT, 1.5)
	else:
		_draw_ticks(s, pad, 5.0, Color(rarity_color.r, rarity_color.g, rarity_color.b, 0.70))


func _draw_brackets(s: Vector2, pad: float, length: float, color: Color, width: float) -> void:
	var x0 := pad
	var y0 := pad
	var x1 := s.x - pad
	var y1 := s.y - pad

	# Top-left
	draw_line(Vector2(x0, y0 + length), Vector2(x0, y0), color, width)
	draw_line(Vector2(x0, y0), Vector2(x0 + length, y0), color, width)
	# Top-right
	draw_line(Vector2(x1 - length, y0), Vector2(x1, y0), color, width)
	draw_line(Vector2(x1, y0), Vector2(x1, y0 + length), color, width)
	# Bottom-right
	draw_line(Vector2(x1, y1 - length), Vector2(x1, y1), color, width)
	draw_line(Vector2(x1, y1), Vector2(x1 - length, y1), color, width)
	# Bottom-left
	draw_line(Vector2(x0 + length, y1), Vector2(x0, y1), color, width)
	draw_line(Vector2(x0, y1), Vector2(x0, y1 - length), color, width)


func _draw_ticks(s: Vector2, pad: float, length: float, color: Color) -> void:
	var x0 := pad
	var y0 := pad
	var x1 := s.x - pad
	var y1 := s.y - pad

	draw_line(Vector2(x0, y0), Vector2(x0 + length, y0), color, 1.0)
	draw_line(Vector2(x0, y0), Vector2(x0, y0 + length), color, 1.0)
	draw_line(Vector2(x1, y0), Vector2(x1 - length, y0), color, 1.0)
	draw_line(Vector2(x1, y0), Vector2(x1, y0 + length), color, 1.0)
	draw_line(Vector2(x1, y1), Vector2(x1 - length, y1), color, 1.0)
	draw_line(Vector2(x1, y1), Vector2(x1, y1 - length), color, 1.0)
	draw_line(Vector2(x0, y1), Vector2(x0 + length, y1), color, 1.0)
	draw_line(Vector2(x0, y1), Vector2(x0, y1 - length), color, 1.0)
