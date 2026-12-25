extends Control
## Crisp hardware details layered over a slot's StyleBox:
## a top bevel glint, empty-well registration mark, and corner brackets.

const BRASS := Color(0.86, 0.71, 0.49, 0.45)
const CORAL := Color(1.0, 0.369, 0.478, 0.98)
const EMBOSS := Color(0.72, 0.62, 0.78, 0.07)

var hovered: bool = false
var selected: bool = false
var occupied: bool = false


func set_state(is_hovered: bool, is_selected: bool, is_occupied: bool) -> void:
	hovered = is_hovered
	selected = is_selected
	occupied = is_occupied
	queue_redraw()


func _draw() -> void:
	var rect := get_rect()
	var s := rect.size
	var pad := 4.0

	# Bevel glint along the top inner edge.
	draw_line(Vector2(pad, 2.0), Vector2(s.x - pad, 2.0), BRASS if hovered else Color(0.86, 0.71, 0.49, 0.16), 1.0)

	if not occupied:
		# Quiet registration mark so empty wells still read as machined slots.
		var mid := s * 0.5
		draw_line(mid + Vector2(-3, 0), mid + Vector2(3, 0), EMBOSS, 1.0)
		draw_line(mid + Vector2(0, -3), mid + Vector2(0, 3), EMBOSS, 1.0)

	if selected:
		_draw_brackets(s, pad, 12.0, CORAL, 2.0)
	elif hovered:
		_draw_brackets(s, pad, 8.0, Color(0.86, 0.71, 0.49, 0.75), 1.5)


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
