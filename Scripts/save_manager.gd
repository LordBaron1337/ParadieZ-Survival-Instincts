extends Node
## Saves and restores the single-player run (player, stats, inventory, time).
## Autoload registered in project.godot as "SaveManager".

signal game_saved
signal game_loaded

const SAVE_PATH := "user://save_game.json"
const SAVE_VERSION := 1

## Set by the main menu "Continue" button before the game scene loads.
var pending_load: bool = false


func _ready() -> void:
	get_tree().scene_changed.connect(_on_scene_changed)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func save_game() -> bool:
	var network := get_node_or_null("/root/NetworkManager")
	if network != null and network.get("online"):
		return false
	if not _is_game_scene():
		return false

	var data := _collect_data()
	if data.is_empty():
		return false

	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("SaveManager: could not open the save file for writing.")
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

	game_saved.emit()
	return true


func load_game() -> bool:
	if not has_save():
		return false
	if not _is_game_scene():
		pending_load = true
		return true
	if not _read_save_into_scene():
		return false
	game_loaded.emit()
	return true


func _on_scene_changed() -> void:
	if not pending_load:
		return
	pending_load = false
	_restore_after_ready.call_deferred()


func _restore_after_ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not _is_game_scene():
		return
	if not _read_save_into_scene():
		push_warning("SaveManager: could not restore the saved game.")
		return
	game_loaded.emit()


func _is_game_scene() -> bool:
	var scene := get_tree().current_scene
	if scene == null:
		return false
	return scene.get_node_or_null("Player") != null and scene.get_node_or_null("InventoryManager") != null


func _collect_data() -> Dictionary:
	var scene := get_tree().current_scene
	if scene == null:
		return {}

	var player := scene.get_node_or_null("Player") as Node3D
	if player == null:
		return {}

	var data: Dictionary = {
		"version": SAVE_VERSION,
		"player": {
			"position": [player.global_position.x, player.global_position.y, player.global_position.z],
			"yaw": player.rotation.y,
		},
		"stats": {},
		"inventory": [],
		"equipment": {},
		"time": {},
	}

	var pivot := player.get_node_or_null("CameraPivot") as Node3D
	if pivot != null:
		data["player"]["pitch"] = pivot.rotation_degrees.x

	var stats := player.get_node_or_null("PlayerStats")
	if stats != null:
		data["stats"] = {
			"health": float(stats.get("health")),
			"hunger": float(stats.get("hunger")),
			"thirst": float(stats.get("thirst")),
			"stamina": float(stats.get("stamina")),
		}

	var inv := scene.get_node_or_null("InventoryManager")
	if inv != null:
		var slots = inv.get("inventory_slots")
		if slots is Array:
			for i in range(slots.size()):
				var slot: Dictionary = slots[i]
				var item = slot.get("item", null)
				if item == null or not (item is Resource):
					continue
				var path: String = item.resource_path
				if path.is_empty():
					continue
				data["inventory"].append({
					"slot": i,
					"item": path,
					"quantity": int(slot.get("quantity", 0)),
				})
		var equipped = inv.get("equipped_items")
		if equipped is Dictionary:
			for key in equipped.keys():
				var equipped_item = equipped[key]
				if not (equipped_item is Resource):
					continue
				var equipped_path: String = equipped_item.resource_path
				if equipped_path.is_empty():
					continue
				data["equipment"][String(key)] = equipped_path

	var time_node := scene.find_child("TimeOfDay", true, false)
	if time_node != null:
		data["time"] = {
			"current_time": float(time_node.get("current_time")),
			"day": int(time_node.get("day")),
		}

	return data


func _read_save_into_scene() -> bool:
	var parsed: Variant = _read_json()
	if not (parsed is Dictionary):
		return false
	var data: Dictionary = parsed

	var scene := get_tree().current_scene
	if scene == null:
		return false
	var player := scene.get_node_or_null("Player") as Node3D
	if player == null:
		return false

	var player_data: Dictionary = data.get("player", {})
	var pos_value = player_data.get("position", null)
	if pos_value is Array and pos_value.size() >= 3:
		player.global_position = Vector3(float(pos_value[0]), float(pos_value[1]), float(pos_value[2]))
	player.rotation.y = float(player_data.get("yaw", 0.0))

	var pivot := player.get_node_or_null("CameraPivot") as Node3D
	if pivot != null and player_data.has("pitch"):
		pivot.rotation_degrees.x = clampf(float(player_data.get("pitch", 0.0)), -60.0, 30.0)

	var stats := player.get_node_or_null("PlayerStats")
	var stats_data: Dictionary = data.get("stats", {})
	if stats != null and not stats_data.is_empty():
		var max_health: float = float(stats.get("max_health"))
		var max_hunger: float = float(stats.get("max_hunger"))
		var max_thirst: float = float(stats.get("max_thirst"))
		var max_stamina: float = float(stats.get("max_stamina"))
		stats.set("is_dead", false)
		stats.set("health", clampf(float(stats_data.get("health", max_health)), 1.0, max_health))
		stats.set("hunger", clampf(float(stats_data.get("hunger", max_hunger)), 0.0, max_hunger))
		stats.set("thirst", clampf(float(stats_data.get("thirst", max_thirst)), 0.0, max_thirst))
		stats.set("stamina", clampf(float(stats_data.get("stamina", max_stamina)), 0.0, max_stamina))
		if stats.has_method("emit_all"):
			stats.call("emit_all")

	var inv := scene.get_node_or_null("InventoryManager")
	if inv != null:
		# Restore equipment first so backpack storage expands the inventory before items are placed.
		_restore_equipment(inv, data.get("equipment", {}))
		_restore_inventory(inv, data.get("inventory", []))

	var time_node := scene.find_child("TimeOfDay", true, false)
	var time_data: Dictionary = data.get("time", {})
	if time_node != null and not time_data.is_empty():
		if time_data.has("current_time"):
			time_node.set("current_time", float(time_data["current_time"]))
		if time_data.has("day"):
			time_node.set("day", int(time_data["day"]))

	return true


func _restore_inventory(inv: Node, entries: Variant) -> void:
	var slots = inv.get("inventory_slots")
	if not (slots is Array) or slots.is_empty():
		return

	for slot in slots:
		slot["item"] = null
		slot["quantity"] = 0

	if entries is Array:
		for entry in entries:
			if not (entry is Dictionary):
				continue
			var index := int(entry.get("slot", -1))
			if index < 0 or index >= slots.size():
				continue
			var path := str(entry.get("item", ""))
			if path.is_empty() or not ResourceLoader.exists(path):
				push_warning("SaveManager: unknown item in the save file: " + path)
				continue
			var item := load(path) as ItemResource
			if item == null:
				continue
			slots[index]["item"] = item
			slots[index]["quantity"] = maxi(int(entry.get("quantity", 0)), 0)

	inv.set("inventory_slots", slots)
	if inv.has_method("update_total_weight"):
		inv.call("update_total_weight")
	for signal_name in ["inventory_changed", "inventory_updated", "equipment_changed"]:
		if inv.has_signal(signal_name):
			inv.emit_signal(signal_name)


func _restore_equipment(inv: Node, entries: Variant) -> void:
	if not inv.has_method("set_equipped_item"):
		return

	var equipped = inv.get("equipped_items")
	if equipped is Dictionary:
		for key in equipped.keys().duplicate():
			inv.call("set_equipped_item", String(key), null)

	if not (entries is Dictionary):
		return
	for key in entries.keys():
		var path := str(entries[key])
		if path.is_empty() or not ResourceLoader.exists(path):
			push_warning("SaveManager: unknown equipment item in the save file: " + path)
			continue
		var item := load(path) as ItemResource
		if item == null:
			continue
		inv.call("set_equipped_item", String(key), item)


func _read_json() -> Variant:
	if not has_save():
		return null
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return null
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_warning("SaveManager: save file is corrupt.")
		return null
	if int(parsed.get("version", 0)) > SAVE_VERSION:
		push_warning("SaveManager: save file is from a newer build.")
		return null
	return parsed
