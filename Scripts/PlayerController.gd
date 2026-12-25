extends Node

func _input(event):
    if event is InputEventKey and event.pressed:
        if event.key == KEY_TAB:
            get_node("../InventoryRoot").call("toggle_inventory")
        elif event.key == KEY_ESCAPE:
            get_node("../InventoryRoot").call("toggle_inventory")