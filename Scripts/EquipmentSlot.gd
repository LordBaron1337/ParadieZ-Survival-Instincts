extends Panel
## One row in the inventory equipment panel. Shows the equipped item (icon, name,
## durability) or a clear empty placeholder. Accepts item drags and starts drags.

signal slot_selected(slot_key: String)
signal equip_drop_requested(payload: Dictionary, slot_key: String)

const ItemSlotScript := preload("res://Scripts/ItemSlot.gd")

const ACCENT := Color(0.33, 0.80, 0.74, 1.0)
const MUTED := Color(0.58, 0.65, 0.67, 1.0)
const TEXT := Color(0.90, 0.92, 0.90, 1.0)
const DURABILITY_COLORS := [
	Color(0.92, 0.42, 0.38, 1.0),
	Color(0.89, 0.65, 0.35, 1.0),
	Color(0.33, 0.80, 0.74, 1.0),
]

var slot_key: String = ""
var slot_label: String = ""
var item_data: ItemResource = null
var is_selected: bool = false
var is_hovered: bool = false
var rarity_tier: int = 0

var _rarity_bar: ColorRect
var _icon_frame: Panel
var _icon_frame_style: StyleBoxFlat
var _icon: TextureRect
var _empty_glyph: Label
var _slot_caption: Label
var _name_label: Label
var _durability_row: HBoxContainer
var _durability_track: ColorRect
var _durability_fill: ColorRect
var _durability_label: Label
var _normal_style: StyleBoxFlat
var _hover_style: StyleBoxFlat
var _selected_style: StyleBoxFlat


func _init() -> void:
	custom_minimum_size = Vector2(0, 52)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_styles()
	_build()
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


func setup(key: String, label: String) -> void:
	slot_key = key
	slot_label = label
	if _slot_caption != null:
		_slot_caption.text = label.to_upper()


func set_item(item) -> void:
	item_data = item if item is ItemResource else null
	rarity_tier = ItemSlotScript.rarity_for(item_data) if item_data != null else 0
	_update_content()
	_update_style()


func set_selected(selected: bool) -> void:
	is_selected = selected
	_update_style()


func _build_styles() -> void:
	_normal_style = StyleBoxFlat.new()
	_normal_style.bg_color = Color(0.075, 0.095, 0.11, 0.86)
	_normal_style.set_border_width_all(1)
	_normal_style.border_color = Color(0.72, 0.8, 0.84, 0.14)
	_normal_style.set_corner_radius_all(4)
	_normal_style.content_margin_left = 0.0
	_normal_style.content_margin_top = 0.0
	_normal_style.content_margin_right = 0.0
	_normal_style.content_margin_bottom = 0.0

	_hover_style = _normal_style.duplicate() as StyleBoxFlat
	_hover_style.bg_color = Color(0.095, 0.122, 0.14, 0.95)

	_selected_style = _normal_style.duplicate() as StyleBoxFlat
	_selected_style.bg_color = Color(0.085, 0.125, 0.14, 0.97)
	_selected_style.border_color = ACCENT
	_selected_style.shadow_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.22)
	_selected_style.shadow_size = 5


func _build() -> void:
	_rarity_bar = ColorRect.new()
	_rarity_bar.name = "RarityBar"
	_rarity_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rarity_bar.anchor_left = 0.0
	_rarity_bar.anchor_right = 0.0
	_rarity_bar.anchor_top = 0.0
	_rarity_bar.anchor_bottom = 1.0
	_rarity_bar.offset_left = 0.0
	_rarity_bar.offset_right = 3.0
	_rarity_bar.offset_top = 4.0
	_rarity_bar.offset_bottom = -4.0
	add_child(_rarity_bar)

	var row := HBoxContainer.new()
	row.name = "Row"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 9.0
	row.offset_right = -8.0
	row.offset_top = 5.0
	row.offset_bottom = -5.0
	row.add_theme_constant_override("separation", 8)
	add_child(row)

	_icon_frame = Panel.new()
	_icon_frame.name = "IconFrame"
	_icon_frame.custom_minimum_size = Vector2(36, 36)
	_icon_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon_frame_style = StyleBoxFlat.new()
	_icon_frame_style.bg_color = Color(0.035, 0.045, 0.055, 0.9)
	_icon_frame_style.set_border_width_all(1)
	_icon_frame_style.border_color = Color(0.72, 0.8, 0.84, 0.18)
	_icon_frame_style.set_corner_radius_all(3)
	_icon_frame.add_theme_stylebox_override("panel", _icon_frame_style)
	row.add_child(_icon_frame)

	_icon = TextureRect.new()
	_icon.name = "Icon"
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_icon.offset_left = 4.0
	_icon.offset_top = 4.0
	_icon.offset_right = -4.0
	_icon.offset_bottom = -4.0
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_frame.add_child(_icon)

	_empty_glyph = Label.new()
	_empty_glyph.name = "EmptyGlyph"
	_empty_glyph.text = "+"
	_empty_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_empty_glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_empty_glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_glyph.add_theme_font_size_override("font_size", 15)
	_empty_glyph.add_theme_color_override("font_color", Color(0.58, 0.65, 0.67, 0.6))
	_icon_frame.add_child(_empty_glyph)

	var text_col := VBoxContainer.new()
	text_col.name = "Text"
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_col.add_theme_constant_override("separation", 0)
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text_col)

	_slot_caption = Label.new()
	_slot_caption.name = "Caption"
	_slot_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_caption.add_theme_font_size_override("font_size", 9)
	_slot_caption.add_theme_color_override("font_color", MUTED)
	text_col.add_child(_slot_caption)

	_name_label = Label.new()
	_name_label.name = "ItemName"
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.clip_text = true
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_label.add_theme_font_size_override("font_size", 12)
	_name_label.add_theme_color_override("font_color", TEXT)
	text_col.add_child(_name_label)

	_durability_row = HBoxContainer.new()
	_durability_row.name = "DurabilityRow"
	_durability_row.add_theme_constant_override("separation", 5)
	_durability_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_child(_durability_row)

	_durability_track = ColorRect.new()
	_durability_track.name = "DurabilityTrack"
	_durability_track.custom_minimum_size = Vector2(0, 3)
	_durability_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_durability_track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_durability_track.color = Color(1.0, 1.0, 1.0, 0.12)
	_durability_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_durability_row.add_child(_durability_track)

	_durability_fill = ColorRect.new()
	_durability_fill.name = "DurabilityFill"
	_durability_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_durability_fill.anchor_left = 0.0
	_durability_fill.anchor_top = 0.0
	_durability_fill.anchor_right = 1.0
	_durability_fill.anchor_bottom = 1.0
	_durability_fill.offset_left = 0.0
	_durability_fill.offset_top = 0.0
	_durability_fill.offset_right = 0.0
	_durability_fill.offset_bottom = 0.0
	_durability_track.add_child(_durability_fill)

	_durability_label = Label.new()
	_durability_label.name = "DurabilityLabel"
	_durability_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_durability_label.add_theme_font_size_override("font_size", 9)
	_durability_label.add_theme_color_override("font_color", MUTED)
	_durability_row.add_child(_durability_label)


func _update_content() -> void:
	var filled := item_data != null
	if filled:
		_icon.texture = item_data.icon
		_icon.visible = item_data.icon != null
		_empty_glyph.visible = item_data.icon == null
		_empty_glyph.text = "?"
		_name_label.text = item_data.name
		_name_label.add_theme_color_override("font_color", TEXT)
		tooltip_text = "%s\n%s  ·  %s" % [
			item_data.name,
			slot_label,
			ItemSlotScript.rarity_name(rarity_tier),
		]
	else:
		_icon.texture = null
		_icon.visible = false
		_empty_glyph.visible = true
		_empty_glyph.text = "+"
		_name_label.text = "Empty"
		_name_label.add_theme_color_override("font_color", Color(0.58, 0.65, 0.67, 0.62))
		tooltip_text = "%s slot — drag a compatible item here or select the slot." % slot_label

	var max_durability := 0
	if item_data is SurvivalItemResource:
		max_durability = maxi(int(item_data.get("durability")), 0)
	var show_durability := filled and max_durability > 0
	_durability_row.visible = filled
	_durability_track.visible = show_durability
	if show_durability:
		# No wear value is tracked yet, so the bar shows the full maximum.
		_durability_fill.color = DURABILITY_COLORS[2]
		_durability_label.text = "%d / %d" % [max_durability, max_durability]
	else:
		_durability_label.text = "No durability"


func _update_style() -> void:
	var filled := item_data != null
	var rarity := ItemSlotScript.rarity_color(rarity_tier)
	_normal_style.border_color = Color(rarity.r, rarity.g, rarity.b, 0.42 if filled else 0.14)
	_hover_style.border_color = Color(rarity.r, rarity.g, rarity.b, 0.90 if filled else 0.42)
	_icon_frame_style.border_color = Color(rarity.r, rarity.g, rarity.b, 0.55 if filled else 0.18)

	_rarity_bar.visible = filled
	_rarity_bar.color = Color(rarity.r, rarity.g, rarity.b, 0.95)

	if is_selected:
		add_theme_stylebox_override("panel", _selected_style)
	elif is_hovered:
		add_theme_stylebox_override("panel", _hover_style)
	else:
		add_theme_stylebox_override("panel", _normal_style)


func _on_mouse_entered() -> void:
	is_hovered = true
	_update_style()


func _on_mouse_exited() -> void:
	is_hovered = false
	_update_style()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		slot_selected.emit(slot_key)
		accept_event()


func _get_drag_data(_at_position: Vector2) -> Variant:
	if item_data == null:
		return null
	set_drag_preview(_build_drag_preview())
	return {"equipment_slot": true, "slot_key": slot_key}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	if bool(data.get("item_slot", false)):
		return true
	if bool(data.get("equipment_slot", false)):
		return String(data.get("slot_key", "")) != slot_key
	return false


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if not (data is Dictionary):
		return
	equip_drop_requested.emit(data, slot_key)


func _build_drag_preview() -> Control:
	var wrapper := Control.new()
	wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var card := Panel.new()
	card.size = Vector2(46, 46)
	card.position = Vector2(-23, -23)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	var rarity := ItemSlotScript.rarity_color(rarity_tier)
	style.bg_color = Color(0.075, 0.095, 0.11, 0.94)
	style.set_border_width_all(1)
	style.border_color = Color(rarity.r, rarity.g, rarity.b, 0.85)
	style.set_corner_radius_all(5)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 8
	card.add_theme_stylebox_override("panel", style)

	if item_data != null and item_data.icon != null:
		var texture_rect := TextureRect.new()
		texture_rect.texture = item_data.icon
		texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		texture_rect.offset_left = 7.0
		texture_rect.offset_top = 6.0
		texture_rect.offset_right = -7.0
		texture_rect.offset_bottom = -7.0
		texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(texture_rect)

	wrapper.add_child(card)
	return wrapper
