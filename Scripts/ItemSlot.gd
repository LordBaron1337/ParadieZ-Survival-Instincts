extends Panel

signal item_selected(slot)
signal item_dropped(slot)
signal item_move_requested(from_index: int, to_index: int)
signal equipment_unequip_requested(slot_key: String, target_index: int)

@export var icon: Texture2D
@export var quantity: int = 0

var slot_index: int = -1
var item_data: ItemResource = null
var is_selected: bool = false
var is_hovered: bool = false
var rarity_tier: int = 0

const NORMAL_STYLE := preload("res://Themes/InventoryTheme/SlotStyle.tres")
const HOVER_STYLE := preload("res://Themes/InventoryTheme/HoverSlotStyle.tres")
const SELECTED_STYLE := preload("res://Themes/InventoryTheme/SelectedSlotStyle.tres")

const ACCENT := Color(0.33, 0.80, 0.74, 1.0)
const DURABILITY_COLORS := [
	Color(0.92, 0.42, 0.38, 1.0),
	Color(0.89, 0.65, 0.35, 1.0),
	Color(0.33, 0.80, 0.74, 1.0),
]
const RARITY_COLORS := [
	Color(0.62, 0.68, 0.70, 1.0),
	Color(0.45, 0.78, 0.56, 1.0),
	Color(0.42, 0.66, 0.92, 1.0),
	Color(0.72, 0.52, 0.92, 1.0),
	Color(0.93, 0.72, 0.34, 1.0),
]
const RARITY_NAMES := ["Common", "Uncommon", "Rare", "Epic", "Legendary"]

@onready var icon_rect: TextureRect = $Icon
@onready var shadow_rect: TextureRect = $IconShadow
@onready var quantity_plate: Panel = $QuantityPlate
@onready var quantity_label: Label = $QuantityPlate/Quantity
@onready var frame: Control = $Frame
@onready var rarity_bar: ColorRect = $RarityBar
@onready var durability_track: ColorRect = $DurabilityTrack
@onready var durability_fill: ColorRect = $DurabilityTrack/DurabilityFill

var _normal_style: StyleBoxFlat = null
var _hover_style: StyleBoxFlat = null
var _selected_style: StyleBoxFlat = null
var _icon_tween: Tween = null


## Rarity tier: 0 Common, 1 Uncommon, 2 Rare, 3 Epic, 4 Legendary.
static func rarity_for(item: ItemResource) -> int:
	if item == null or not (item is SurvivalItemResource):
		return 0

	var protection := float(item.get("protection"))
	var warmth := float(item.get("warmth"))
	var durability := int(item.get("durability"))
	var storage := int(item.get("storage_space"))

	match item.category:
		"Tool", "Weapon":
			if durability >= 200:
				return 2
			if durability >= 120:
				return 1
			return 0
		"Gear":
			if storage >= 64:
				return 4
			if storage >= 48:
				return 3
			if storage >= 32 or warmth >= 15.0:
				return 2
			if storage > 0:
				return 1
			return 0
		"Clothing", "Armor", "Equipment":
			if protection >= 15.0:
				return 3
			if warmth >= 12.0 or protection >= 3.0:
				return 2
			if protection >= 1.0 or warmth >= 5.0:
				return 1
			return 0
	return 0


static func rarity_color(tier: int) -> Color:
	return RARITY_COLORS[clampi(tier, 0, RARITY_COLORS.size() - 1)]


static func rarity_name(tier: int) -> String:
	return RARITY_NAMES[clampi(tier, 0, RARITY_NAMES.size() - 1)]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_styles()
	icon_rect.pivot_offset_ratio = Vector2(0.5, 0.5)
	shadow_rect.pivot_offset_ratio = Vector2(0.5, 0.5)
	_update_rarity()
	_update_visual_style()
	_update_icon()
	_update_quantity()
	_update_durability()

	if not mouse_entered.is_connected(_on_mouse_entered):
		mouse_entered.connect(_on_mouse_entered)
	if not mouse_exited.is_connected(_on_mouse_exited):
		mouse_exited.connect(_on_mouse_exited)


func set_item(new_item: ItemResource, new_quantity: int) -> void:
	item_data = new_item
	quantity = new_quantity if new_item != null else 0
	icon = new_item.icon if new_item != null else null
	rarity_tier = rarity_for(new_item)
	if new_item != null:
		tooltip_text = "%s\n%s  ·  %s\n%s" % [
			new_item.name,
			new_item.category,
			rarity_name(rarity_tier),
			new_item.description,
		]
	else:
		tooltip_text = ""
	_update_rarity()
	_update_visual_style()
	_update_icon()
	_update_quantity()
	_update_durability()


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


func _build_styles() -> void:
	_normal_style = NORMAL_STYLE.duplicate() as StyleBoxFlat
	_hover_style = HOVER_STYLE.duplicate() as StyleBoxFlat
	_selected_style = SELECTED_STYLE.duplicate() as StyleBoxFlat


func _update_rarity() -> void:
	var color: Color = rarity_color(rarity_tier)
	if rarity_bar != null:
		rarity_bar.visible = item_data != null
		rarity_bar.color = Color(color.r, color.g, color.b, 0.95)
	if frame != null:
		frame.set_rarity_color(color)


func _update_visual_style() -> void:
	if _normal_style == null:
		return

	var rarity := rarity_color(rarity_tier)
	_normal_style.border_color = Color(rarity.r, rarity.g, rarity.b, 0.30 if item_data != null else 0.14)
	_hover_style.border_color = Color(rarity.r, rarity.g, rarity.b, 0.90 if item_data != null else 0.45)
	_selected_style.border_color = ACCENT
	_selected_style.shadow_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.22)

	if is_selected:
		add_theme_stylebox_override("panel", _selected_style)
	elif is_hovered:
		add_theme_stylebox_override("panel", _hover_style)
	else:
		add_theme_stylebox_override("panel", _normal_style)

	if frame != null:
		frame.set_state(is_hovered, is_selected, item_data != null)


func _update_icon() -> void:
	if icon_rect == null:
		return
	icon_rect.texture = icon
	shadow_rect.texture = icon
	var has_icon := icon != null
	icon_rect.visible = has_icon
	shadow_rect.visible = has_icon


func _update_quantity() -> void:
	if quantity_label == null:
		return
	var show_stack := quantity > 1
	quantity_plate.visible = show_stack
	quantity_label.text = str(quantity) if show_stack else ""


func _update_durability() -> void:
	if durability_track == null:
		return

	var max_durability := 0
	var current_durability := 0
	if item_data is SurvivalItemResource:
		max_durability = maxi(int(item_data.get("durability")), 0)
		current_durability = max_durability

	var show_bar := max_durability > 0 and current_durability > 0
	durability_track.visible = show_bar
	if not show_bar:
		return

	var ratio := clampf(float(current_durability) / float(max_durability), 0.0, 1.0)
	durability_fill.anchor_left = 0.0
	durability_fill.anchor_right = ratio
	durability_fill.offset_left = 0.0
	durability_fill.offset_right = 0.0
	durability_fill.offset_top = 0.0
	durability_fill.offset_bottom = 0.0

	var color_index := 2
	if ratio <= 0.25:
		color_index = 0
	elif ratio <= 0.5:
		color_index = 1
	durability_fill.color = DURABILITY_COLORS[color_index]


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
	_animate_icon(1.06 if item_data != null else 1.0)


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


func _get_drag_data(_at_position: Vector2) -> Variant:
	if item_data == null:
		return null
	set_drag_preview(_build_drag_preview())
	return {"item_slot": true, "source_index": slot_index}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	if bool(data.get("equipment_slot", false)):
		return not String(data.get("slot_key", "")).is_empty()
	if not bool(data.get("item_slot", false)):
		return false
	var source_index := int(data.get("source_index", -1))
	return source_index >= 0 and source_index != slot_index


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if not (data is Dictionary):
		return
	if bool(data.get("equipment_slot", false)):
		var slot_key := String(data.get("slot_key", ""))
		if not slot_key.is_empty():
			equipment_unequip_requested.emit(slot_key, slot_index)
		return
	if not bool(data.get("item_slot", false)):
		return
	var source_index := int(data.get("source_index", -1))
	if source_index < 0 or source_index == slot_index:
		return
	item_move_requested.emit(source_index, slot_index)


func _build_drag_preview() -> Control:
	var wrapper := Control.new()
	wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var card := Panel.new()
	card.size = Vector2(46, 46)
	card.position = Vector2(-23, -23)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	var rarity := rarity_color(rarity_tier)
	style.bg_color = Color(0.075, 0.095, 0.11, 0.94)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = Color(rarity.r, rarity.g, rarity.b, 0.85)
	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 5
	style.corner_radius_bottom_right = 5
	style.corner_radius_bottom_left = 5
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 8
	card.add_theme_stylebox_override("panel", style)

	if icon != null:
		var texture_rect := TextureRect.new()
		texture_rect.texture = icon
		texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		texture_rect.offset_left = 7.0
		texture_rect.offset_top = 6.0
		texture_rect.offset_right = -7.0
		texture_rect.offset_bottom = -7.0
		texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(texture_rect)

	if quantity > 1:
		var quantity_text := Label.new()
		quantity_text.text = str(quantity)
		quantity_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		quantity_text.add_theme_font_size_override("font_size", 11)
		quantity_text.add_theme_color_override("font_color", Color(0.93, 0.95, 0.94, 1.0))
		quantity_text.add_theme_color_override("font_outline_color", Color(0.02, 0.025, 0.03, 0.9))
		quantity_text.add_theme_constant_override("outline_size", 3)
		quantity_text.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		quantity_text.offset_left = -24.0
		quantity_text.offset_top = -18.0
		quantity_text.offset_right = -3.0
		quantity_text.offset_bottom = -1.0
		quantity_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		card.add_child(quantity_text)

	wrapper.add_child(card)
	return wrapper
