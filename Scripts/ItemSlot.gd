extends Panel

signal item_selected(slot)
signal item_dropped(slot)

@export var icon: Texture2D
@export var quantity: int = 0

var slot_index: int = -1
var item_data: ItemResource = null
var is_selected: bool = false
var is_hovered: bool = false

const NORMAL_STYLE := preload("res://Themes/InventoryTheme/SlotStyle.tres")
const HOVER_STYLE := preload("res://Themes/InventoryTheme/HoverSlotStyle.tres")
const SELECTED_STYLE := preload("res://Themes/InventoryTheme/SelectedSlotStyle.tres")

@onready var icon_rect: TextureRect = $Icon
@onready var shadow_rect: TextureRect = $IconShadow
@onready var quantity_plate: Panel = $QuantityPlate
@onready var quantity_label: Label = $QuantityPlate/Quantity
@onready var frame: Control = $Frame

var _icon_tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	icon_rect.pivot_offset_ratio = Vector2(0.5, 0.5)
	shadow_rect.pivot_offset_ratio = Vector2(0.5, 0.5)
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
	frame.set_state(is_hovered, is_selected, item_data != null)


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

	frame.set_state(is_hovered, is_selected, item_data != null)


func _update_icon() -> void:
	if icon_rect == null:
		return
	icon_rect.texture = icon
	shadow_rect.texture = icon
	var visible_icon := icon != null
	icon_rect.visible = visible_icon
	shadow_rect.visible = visible_icon


func _update_quantity() -> void:
	if quantity_label == null:
		return
	var show_stack := quantity > 1
	quantity_plate.visible = show_stack
	quantity_label.text = str(quantity) if show_stack else ""


func _animate_icon(target_scale: float) -> void:
	if icon_rect == null or not is_instance_valid(icon_rect):
		return
	if _icon_tween != null and _icon_tween.is_running():
		_icon_tween.kill()
	_icon_tween = create_tween()
	_icon_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_icon_tween.tween_property(icon_rect, "scale", Vector2.ONE * target_scale, 0.12)
	_icon_tween.parallel().tween_property(shadow_rect, "scale", Vector2.ONE * target_scale, 0.12)


func _on_mouse_entered() -> void:
	is_hovered = true
	_update_visual_style()
	_animate_icon(1.07 if item_data != null else 1.0)


func _on_mouse_exited() -> void:
	is_hovered = false
	_update_visual_style()
	_animate_icon(1.0)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return

	if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		item_selected.emit(self)
		accept_event()
	elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		item_dropped.emit(self)
		accept_event()
