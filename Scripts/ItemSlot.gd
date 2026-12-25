extends Panel

signal item_selected(slot)
signal item_dropped(slot)

@export var icon: Texture2D
@export var quantity: int = 0

var slot_index: int = -1
var item_data: ItemResource = null
var is_selected: bool = false
var is_hovered: bool = false

const NORMAL_STYLE = preload("res://Themes/InventoryTheme/SlotStyle.tres")
const HOVER_STYLE = preload("res://Themes/InventoryTheme/HoverSlotStyle.tres")
const SELECTED_STYLE = preload("res://Themes/InventoryTheme/SelectedSlotStyle.tres")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_update_visual_style()
	_update_icon()
	_update_quantity()

	if not mouse_entered.is_connected(_on_mouse_entered):
		mouse_entered.connect(_on_mouse_entered)
	if not mouse_exited.is_connected(_on_mouse_exited):
		mouse_exited.connect(_on_mouse_exited)


func set_item(new_item: ItemResource, new_quantity: int) -> void:
	item_data = new_item
	quantity = new_quantity if new_item != null else 0
	icon = new_item.icon if new_item != null else null
	tooltip_text = (
		new_item.name + "\n" + new_item.description
		if new_item != null
		else ""
	)
	_update_icon()
	_update_quantity()


func clear() -> void:
	set_item(null, 0)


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
	elif is_hovered:
		add_theme_stylebox_override("panel", HOVER_STYLE)
	else:
		add_theme_stylebox_override("panel", NORMAL_STYLE)


func _update_icon() -> void:
	var icon_rect = get_node_or_null("Icon") as TextureRect
	if icon_rect:
		icon_rect.texture = icon
		icon_rect.visible = icon != null


func _update_quantity() -> void:
	var quantity_label = get_node_or_null("Quantity") as Label
	if quantity_label:
		quantity_label.text = str(quantity) if quantity > 1 else ""


func _on_mouse_entered() -> void:
	is_hovered = true
	_update_visual_style()


func _on_mouse_exited() -> void:
	is_hovered = false
	_update_visual_style()


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return

	if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		item_selected.emit(self)
		accept_event()
	elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		item_dropped.emit(self)
		accept_event()
