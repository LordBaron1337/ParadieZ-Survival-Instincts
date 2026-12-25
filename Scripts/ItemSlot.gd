
extends Control

signal item_selected(slot)

@export var icon: Texture2D
@export var quantity: int = 0

var is_selected: bool = false

const NORMAL_STYLE = preload("res://Themes/InventoryTheme/SlotStyle.tres")
const SELECTED_STYLE = preload("res://Themes/InventoryTheme/SelectedSlotStyle.tres")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

	_update_visual_style()
	_update_icon()
	_update_quantity()

	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)

func set_icon(new_icon: Texture2D) -> void:
	icon = new_icon
	_update_icon()

func set_quantity(new_quantity: int) -> void:
	quantity = new_quantity
	_update_quantity()

func set_selected(selected: bool) -> void:
	is_selected = selected
	_update_visual_style()

func _update_visual_style() -> void:
	if is_selected:
		add_theme_stylebox_override("panel", SELECTED_STYLE)
	elif is_instance_valid(self):
		remove_theme_stylebox_override("panel")

func _update_icon() -> void:
	var icon_rect = get_node_or_null("Icon") as TextureRect

	if icon_rect:
		icon_rect.texture = icon

func _update_quantity() -> void:
	var quantity_label = get_node_or_null("Quantity") as Label

	if quantity_label:
		quantity_label.text = str(quantity) if quantity > 0 else ""

func _on_mouse_entered() -> void:
	if not is_selected:
		modulate = Color(1.0, 1.0, 1.0, 0.8)

func _on_mouse_exited() -> void:
	modulate = Color.WHITE

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			item_selected.emit(self)
			accept_event()
