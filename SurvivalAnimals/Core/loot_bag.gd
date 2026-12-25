extends Node3D
class_name AnimalLootBag
## A dropped animal resource. Shows the item icon, bobs, and flies into the
## player inventory when the player walks close.

const ITEM_DIR := "res://SurvivalAnimals/Resources/%s.tres"
const ICON_DIR := "res://SurvivalAnimals/Resources/Icons/%s.png"
const PICKUP_RADIUS := 2.2

@export var item_id := ""
@export var amount := 1

var _sprite: Sprite3D
var _t := 0.0
var _picked := false


func _ready() -> void:
	add_to_group("loot_bags")
	_sprite = Sprite3D.new()
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.shaded = false
	_sprite.pixel_size = 0.006
	_sprite.no_depth_test = false
	if ResourceLoader.exists(ICON_DIR % item_id):
		_sprite.texture = load(ICON_DIR % item_id)
	add_child(_sprite)
	_t = randf() * TAU
	scale = Vector3.ONE * 0.9


func _process(delta: float) -> void:
	_t += delta
	position.y = sin(_t * 2.4) * 0.06 + 0.35
	if _sprite != null:
		_sprite.rotation.y += delta * 0.8
	if _picked:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	if global_position.distance_to(player.global_position) > PICKUP_RADIUS:
		return
	var manager := _find_inventory(player)
	if manager == null:
		return
	if _give(manager):
		_picked = true
		queue_free()


func _give(manager: Node) -> bool:
	var path := ITEM_DIR % item_id
	if not ResourceLoader.exists(path):
		push_warning("loot bag: missing item " + path)
		return false
	var item: Resource = load(path)
	if item == null:
		return false
	var added: int = int(manager.call("add_item", item, amount))
	return added > 0


func _find_inventory(player: Node) -> Node:
	var tree := get_tree()
	var m := tree.get_first_node_in_group("inventory_manager") as Node
	if m != null:
		return m
	if player != null and player.get_parent() != null:
		m = player.get_parent().get_node_or_null("InventoryManager")
		if m != null:
			return m
	var scene := tree.current_scene
	if scene != null:
		m = scene.find_child("InventoryManager", true, false)
	return m
