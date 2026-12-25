
extends Node

signal inventory_changed
signal inventory_updated
signal equipment_changed

const INVENTORY_SLOT_COUNT: int = 40

## Active slot count. SurvivalEquipSystem changes it with set_slot_count().
var slot_count: int = INVENTORY_SLOT_COUNT

@export var max_capacity: float = 100.0
@export var recipes: Array[RecipeResource] = []
@export var starting_items: Dictionary = {}

var inventory_slots: Array = []
var recipe_registry: Dictionary = {}
var total_weight: float = 0.0
var equipped_items: Dictionary = {}


## Attach or detach gear for a named slot and notify 3D character previews.
func set_equipped_item(slot: String, item: ItemResource) -> void:
	if slot.is_empty():
		return
	if item == null:
		equipped_items.erase(slot)
	else:
		equipped_items[slot] = item
	equipment_changed.emit()


func _ready() -> void:
	initialize_inventory()
	_initialize_recipes()

	for item_reference in starting_items:
		var item := _resolve_item(item_reference)
		if item != null:
			add_item(item, int(starting_items[item_reference]))


func initialize_inventory() -> void:
	inventory_slots.clear()

	for i in range(slot_count):
		inventory_slots.append({
			"item": null,
			"quantity": 0,
			"slot_index": i
		})

	update_total_weight()


## Resize the inventory (for example from an equipped backpack).
## Items are never lost: on a shrink, items from removed slots move to free slots.
func set_slot_count(new_count: int) -> void:
	new_count = maxi(new_count, 1)
	if new_count == inventory_slots.size():
		slot_count = new_count
		return

	if new_count > inventory_slots.size():
		for i in range(inventory_slots.size(), new_count):
			inventory_slots.append({
				"item": null,
				"quantity": 0,
				"slot_index": i
			})
		slot_count = new_count
		inventory_changed.emit()
		inventory_updated.emit()
		return

	var tail: Array = inventory_slots.slice(new_count, inventory_slots.size())
	inventory_slots.resize(new_count)
	for free_slot in inventory_slots:
		if free_slot["item"] != null:
			continue
		for old_slot in tail:
			if old_slot["item"] == null:
				continue
			free_slot["item"] = old_slot["item"]
			free_slot["quantity"] = old_slot["quantity"]
			old_slot["item"] = null
			old_slot["quantity"] = 0
			break
	# Keep leftover tail slots so that no item is lost.
	for old_slot in tail:
		if old_slot["item"] != null:
			inventory_slots.append(old_slot)
	for i in range(inventory_slots.size()):
		inventory_slots[i]["slot_index"] = i
	slot_count = inventory_slots.size()
	update_total_weight()
	inventory_changed.emit()
	inventory_updated.emit()


func _initialize_recipes() -> void:
	recipe_registry.clear()

	for recipe in recipes:
		if recipe != null and not recipe.recipe_id.is_empty():
			recipe_registry[recipe.recipe_id] = recipe


func register_recipe(recipe: RecipeResource) -> void:
	if recipe == null:
		return

	if recipe.recipe_id.is_empty():
		push_warning("Cannot register recipe without recipe_id.")
		return

	recipe_registry[recipe.recipe_id] = recipe


func _resolve_item(item_reference) -> ItemResource:
	if item_reference is ItemResource:
		return item_reference

	if item_reference is String:
		if ResourceLoader.exists(item_reference):
			return load(item_reference) as ItemResource

	return null


func add_item(item_data: ItemResource, quantity: int = 1) -> int:
	if item_data == null or quantity <= 0:
		return 0

	var remaining: int = quantity
	var added: int = 0

	var item_weight: float = maxf(item_data.weight, 0.0)

	if item_weight > 0.0:
		var available_weight: float = maxf(
			max_capacity - total_weight,
			0.0
		)

		var weight_limit: int = int(
			floor(available_weight / item_weight)
		)

		remaining = mini(remaining, weight_limit)

	if remaining <= 0:
		return 0

	# Fill existing stacks first.
	for slot in inventory_slots:
		if slot["item"] == item_data:
			var available: int = maxi(
				item_data.max_stack - slot["quantity"],
				0
			)

			var amount: int = mini(remaining, available)

			slot["quantity"] += amount
			added += amount
			remaining -= amount

			if remaining <= 0:
				break

	# Distribute remaining items into empty slots.
	for slot in inventory_slots:
		if remaining <= 0:
			break

		if slot["item"] == null:
			var amount: int = mini(
				remaining,
				item_data.max_stack
			)

			slot["item"] = item_data
			slot["quantity"] = amount

			added += amount
			remaining -= amount

	if added > 0:
		update_total_weight()
		inventory_changed.emit()
		inventory_updated.emit()
		equipment_changed.emit()

	return added


func remove_item(item_data: ItemResource, quantity: int = 1) -> int:
	if item_data == null or quantity <= 0:
		return 0

	var remaining: int = quantity
	var removed: int = 0

	for slot in inventory_slots:
		if remaining <= 0:
			break

		if slot["item"] == item_data:
			var amount: int = mini(
				remaining,
				slot["quantity"]
			)

			slot["quantity"] -= amount
			remaining -= amount
			removed += amount

			if slot["quantity"] <= 0:
				slot["item"] = null
				slot["quantity"] = 0

	if removed > 0:
		update_total_weight()
		inventory_changed.emit()
		inventory_updated.emit()
		equipment_changed.emit()

	return removed


func get_item_slot(item: ItemResource) -> Dictionary:
	for slot in inventory_slots:
		if slot["item"] == item:
			return slot

	return {}


func get_item_quantity(item: ItemResource) -> int:
	var quantity: int = 0

	for slot in inventory_slots:
		if slot["item"] == item:
			quantity += slot["quantity"]

	return quantity


func _remove_from_slots(
	slots: Array,
	item: ItemResource,
	quantity: int
) -> bool:
	var remaining: int = quantity

	for slot in slots:
		if remaining <= 0:
			break

		if slot["item"] == item:
			var amount: int = mini(
				remaining,
				slot["quantity"]
			)

			slot["quantity"] -= amount
			remaining -= amount

			if slot["quantity"] <= 0:
				slot["item"] = null
				slot["quantity"] = 0

	return remaining == 0


func _insert_into_slots(
	slots: Array,
	item: ItemResource,
	quantity: int
) -> bool:
	if item == null or quantity <= 0:
		return false

	var remaining: int = quantity

	# Existing stacks.
	for slot in slots:
		if slot["item"] == item:
			var available: int = maxi(
				item.max_stack - slot["quantity"],
				0
			)

			var amount: int = mini(remaining, available)

			slot["quantity"] += amount
			remaining -= amount

			if remaining <= 0:
				return true

	# Empty slots.
	for slot in slots:
		if remaining <= 0:
			return true

		if slot["item"] == null:
			var amount: int = mini(
				remaining,
				item.max_stack
			)

			slot["item"] = item
			slot["quantity"] = amount
			remaining -= amount

	return remaining <= 0


func _calculate_weight(slots: Array) -> float:
	var calculated_weight: float = 0.0

	for slot in slots:
		var item = slot["item"]

		if item != null:
			calculated_weight += (
				item.weight * slot["quantity"]
			)

	return calculated_weight


func craft(recipe: RecipeResource) -> bool:
	if recipe == null:
		push_warning("Crafting failed: Invalid recipe.")
		return false

	if recipe.ingredients.is_empty():
		push_warning("Crafting failed: Recipe has no ingredients.")
		return false

	if recipe.result_item == null or recipe.result_quantity <= 0:
		push_warning("Crafting failed: Invalid result item.")
		return false

	# Create temporary inventory.
	var temp_slots: Array = inventory_slots.duplicate(true)

	# Validate and consume all ingredients in temporary inventory.
	for item_reference in recipe.ingredients:
		var required: int = int(
			recipe.ingredients[item_reference]
		)

		var ingredient: ItemResource = _resolve_item(
			item_reference
		)

		if ingredient == null:
			push_warning(
				"Crafting failed: Ingredient could not be loaded: "
				+ str(item_reference)
			)
			return false

		if required <= 0:
			push_warning("Crafting failed: Invalid ingredient quantity.")
			return false

		if not _remove_from_slots(
			temp_slots,
			ingredient,
			required
		):
			push_warning(
				"Crafting failed: Insufficient ingredient: "
				+ ingredient.name
			)
			return false

	# Insert result into temporary inventory.
	if not _insert_into_slots(
		temp_slots,
		recipe.result_item,
		recipe.result_quantity
	):
		push_warning("Crafting failed: Not enough inventory space.")
		return false

	# Check resulting weight.
	var resulting_weight: float = _calculate_weight(temp_slots)

	if resulting_weight > max_capacity:
		push_warning("Crafting failed: Weight capacity exceeded.")
		return false

	# Commit only after every check succeeds.
	inventory_slots = temp_slots
	total_weight = resulting_weight

	inventory_changed.emit()
	inventory_updated.emit()
	equipment_changed.emit()

	print("Crafting successful: ", recipe.display_name)

	return true


func update_total_weight() -> void:
	total_weight = _calculate_weight(inventory_slots)


## Move or swap the contents of two slots. Stacks merge up to max_stack.
func move_item(from_index: int, to_index: int) -> bool:
	if from_index == to_index:
		return false
	if from_index < 0 or to_index < 0:
		return false
	if from_index >= inventory_slots.size() or to_index >= inventory_slots.size():
		return false

	var source: Dictionary = inventory_slots[from_index]
	var target: Dictionary = inventory_slots[to_index]
	var source_item = source["item"]
	if source_item == null or not (source_item is ItemResource):
		return false

	var source_qty: int = int(source["quantity"])
	if target["item"] == source_item:
		var room: int = maxi(int(source_item.max_stack) - int(target["quantity"]), 0)
		if room <= 0:
			return false
		var moved: int = mini(room, source_qty)
		target["quantity"] = int(target["quantity"]) + moved
		source["quantity"] = source_qty - moved
		if int(source["quantity"]) <= 0:
			source["item"] = null
			source["quantity"] = 0
	elif target["item"] == null:
		target["item"] = source_item
		target["quantity"] = source_qty
		source["item"] = null
		source["quantity"] = 0
	else:
		var target_item = target["item"]
		var target_qty: int = int(target["quantity"])
		target["item"] = source_item
		target["quantity"] = source_qty
		source["item"] = target_item
		source["quantity"] = target_qty

	update_total_weight()
	inventory_changed.emit()
	inventory_updated.emit()
	return true


## Reorder owned items. mode: name_az, name_za, weight, category, stack.
func sort_inventory(mode: String) -> void:
	var used: Array = []
	var empty: Array = []
	for slot in inventory_slots:
		var item = slot.get("item", null)
		if item != null and int(slot.get("quantity", 0)) > 0:
			used.append(slot)
		else:
			slot["item"] = null
			slot["quantity"] = 0
			empty.append(slot)

	if used.size() > 1:
		used.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return _slot_sorts_before(a, b, mode)
		)

	var merged: Array = used + empty
	for i in range(merged.size()):
		merged[i]["slot_index"] = i
	inventory_slots = merged

	update_total_weight()
	inventory_changed.emit()
	inventory_updated.emit()


func _slot_sorts_before(a: Dictionary, b: Dictionary, mode: String) -> bool:
	var item_a = a["item"]
	var item_b = b["item"]
	if not (item_a is ItemResource) or not (item_b is ItemResource):
		return false
	match mode:
		"name_za":
			return item_a.name.to_lower() > item_b.name.to_lower()
		"weight":
			return (item_a.weight * int(a["quantity"])) > (item_b.weight * int(b["quantity"]))
		"category":
			if item_a.category != item_b.category:
				return item_a.category.to_lower() < item_b.category.to_lower()
			return item_a.name.to_lower() < item_b.name.to_lower()
		"stack":
			if int(a["quantity"]) != int(b["quantity"]):
				return int(a["quantity"]) > int(b["quantity"])
			return item_a.name.to_lower() < item_b.name.to_lower()
		_:
			return item_a.name.to_lower() < item_b.name.to_lower()
