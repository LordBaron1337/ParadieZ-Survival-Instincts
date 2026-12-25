extends ItemResource
class_name SurvivalItemResource
## Item data for SurvivalCharacter items.
## Adds survival stats and the equip mount on top of the base ItemResource fields.

## Equip slot name, e.g. "head", "torso", "back", "right_hand". Empty = not equippable.
@export var equip_slot: String = ""
@export var warmth: float = 0.0
@export var protection: float = 0.0
@export var durability: int = 100
## Extra or total inventory slots this item gives (see SurvivalEquipSystem).
@export var storage_space: int = 0
## Path to the 3D placeholder/final scene in res://SurvivalCharacter/.
@export var model_scene: String = ""
