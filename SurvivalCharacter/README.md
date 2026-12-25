# SurvivalCharacter

New original player character (working name: Mara, stranded wilderness survivor) with its own
clothing, gear, tools, item data, icons and recipes. The character is adapted to the existing
player rig and animations. No existing animation, animation library or animation setting was changed.

## Folders

| Folder | Content |
| --- | --- |
| `Character/` | `survival_character.tscn` - inherited scene of the player rig with the new material. Placeholder mesh. |
| `Clothing/` | 13 placeholder item scenes. |
| `Gear/` | 8 placeholder item scenes. |
| `Tools/` | 9 placeholder tool and weapon scenes. |
| `Materials/` | `survival_character_pbr.tres` and simple PBR prop materials. |
| `Textures/` | Empty placeholder folder (see `Textures/README.md`). |
| `Icons/` | `icon_<item>.png`, 512x512 PNG, transparent background. Placeholder drawings. |
| `ItemData/` | `survival_item.gd` (class `SurvivalItemResource`) and one `.tres` per item. |
| `ItemData/Recipes/` | One crafting recipe `.tres` per craftable item. |
| `_tools/` | `generate_placeholder_assets.py` - rebuilds all placeholders. |
| `ASSET_PROMPTS.md` | Generator prompt for every missing 3D model and icon. |

## How it is wired

- `Entities/Player/player.tscn` instances `Character/survival_character.tscn` at the same node
  name `hiker_rigged` and keeps the paths `hiker_rigged/Armature/Skeleton3D` and
  `hiker_rigged/AnimationPlayer`. Bone names, rest pose, roll, scale and the baked animation
  library stay the same, so all existing animations play unchanged.
- `SurvivalEquip` node in `player.tscn` (`equip_system.gd`) shows equipped items on the skeleton
  and sets the inventory slot count.
- `Scripts/InventoryCharacterPreview.gd` uses the new scene and material for the inventory preview.

## Equip system

`SurvivalEquipSystem` (node `SurvivalEquip` under `Player`):

```gdscript
var equip := player.get_node("SurvivalEquip")
equip.equip_item(item)        # uses item.equip_slot, calls InventoryManager.set_equipped_item
equip.unequip_slot("head")
```

Each item scene stores its mount in metadata: `attach_bones` (comma-separated bone names),
`attach_offset` (metres) and `attach_rotation_deg`. The system reads
`InventoryManager.equipped_items`, so any call to `set_equipped_item(slot, item)` updates the 3D
item too.

## Inventory slots from backpacks

`InventoryManager.set_slot_count(n)` is called by the equip system:

- no backpack: 20 slots (base)
- Small Backpack: 32 slots
- Medium Backpack: 48 slots
- Large Backpack: 64 slots
- plus `storage_space` of other equipped items (Cargo Pants +4, Tool Pouch +4)

The slot grid in `Scenes/UI/InventoryUI.tscn` still shows the fixed number of slot widgets.

## Crafting

Recipes are in `ItemData/Recipes/` and use only the five SurvivalCharacter materials
(`wood`, `stone`, `cloth`, `leather`, `metal`). To use them, add the `.tres` files to the
`recipes` array of the `InventoryManager` node in `main.tscn`. This was not changed.

## Placeholders

The character mesh is the existing rig mesh with the new material `survival_character_pbr`.
Every item scene is a simple primitive mesh with the node name `PLACEHOLDER_<Item>` and
`metadata/placeholder = true`. Icons are drawn placeholder PNGs. See `ASSET_PROMPTS.md` for the
prompt of each missing asset.
