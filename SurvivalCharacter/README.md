# SurvivalCharacter

Player character (working name: Mara, stranded wilderness survivor) and its modular armor
for ParadieZ: Survival Instinct. The character uses the existing player rig and animations.
No animation file, animation resource, animation library, keyframe or animation script was
changed.

## Current status (honest summary)

- **Body:** `Character/survival_character.tscn` is still the rigged hiker base mesh
  (`Assets/Characters/hiker-rigged.glb`, about 300k triangles) with a new PBR skin material
  (`Materials/survival_character_pbr.tres`, albedo/normal/ORM/SSS). It has a detailed face,
  hands, fingers and clothing texture, but it is **not** a newly sculpted body. A completely
  new realistic AAA body and new face/hair textures need a 3D artist or a 3D generation tool.
- **Armor:** nine armor pieces are real fitted shell meshes built from body cross-sections
  measured on the rig (`_tools/generate_armor_pieces.py`). They follow the bones in every
  animation. They are worn steel, dark steel and leather shells with PBR detail textures, but
  they are still simplified plates, not final sculpted hero assets.
- Other items (clothing, gear, tools) are still primitive placeholders.

## Folders

| Folder | Content |
| --- | --- |
| `Character/` | `survival_character.tscn` - inherited scene of the player rig with the new material. |
| `Clothing/` | 17 item scenes: 9 fitted armor shells + 8 primitive placeholders. |
| `Gear/` | 8 placeholder item scenes. |
| `Tools/` | 9 placeholder tool and weapon scenes. |
| `Meshes/` | Fitted armor shell meshes (`<item>_<part>.obj`, imported as ArrayMesh). |
| `Materials/` | `survival_character_pbr.tres`, `armor_steel.tres`, `armor_steel_dark.tres`, `armor_leather.tres`, `prop_*.tres`. |
| `Textures/` | Tileable PBR maps for the armor materials (`armor_<kind>_{albedo,normal,orm}.png`). |
| `Icons/` | `icon_<item>.png`, 512x512 PNG, transparent background. |
| `ItemData/` | `survival_item.gd` (class `SurvivalItemResource`) and 39 item `.tres` files. |
| `ItemData/Recipes/` | 34 crafting recipe `.tres` files. |
| `_tools/` | `generate_placeholder_assets.py` (placeholders, icons, data, recipes, prompts) and `generate_armor_pieces.py` (fitted armor meshes, armor materials, armor scenes, 4 new icons). |
| `ASSET_PROMPTS.md` | Generator prompt for every item model and icon. |

## Armor pieces

| Item | Equip slot | Bones (parts) |
| --- | --- | --- |
| Helmet | `head` | Head (dome, crest, neck guard, rim, brow) |
| Armor Vest (chest armor) | `torso` | Spine01 (front plate, back plate, sternum strip, chest straps, shoulder straps) |
| Shoulder Armor | `shoulders` | LeftArm, RightArm (cap + ridge, strap) |
| Gloves | `hands` | LeftHand, RightHand (cuff, knuckle plate) |
| Forearm Guards | `forearms` | LeftForeArm, RightForeArm (guard + ridge, 2 straps) |
| Leg Armor | `leg_armor` | LeftUpLeg, RightUpLeg, LeftLeg, RightLeg (thigh plate, shin plate, straps) |
| Knee Pads | `knees` | LeftLeg, RightLeg (pad, boss, 2 straps) |
| Hiking Boots / Winter Boots | `feet` | LeftFoot, RightFoot (foot shell, sole, toe cap), LeftLeg, RightLeg (shaft) |
| Cargo Pants / Leather Pants | `legs` | LeftUpLeg, RightUpLeg (one cylinder each) |

Each part is its own `MeshInstance3D` in the item scene with
`metadata/attach_bone`, `metadata/attach_offset` and `metadata/attach_rotation_deg`.
One slot holds one item, so a new armor item replaces the old one in the same slot at once.
Armor slots (`shoulders`, `forearms`, `leg_armor`, `knees`) are separate from the clothing
slots (`torso`, `hands`, `legs`, `feet`, `head`).

## How it is wired

- `Entities/Player/player.tscn` instances `Character/survival_character.tscn` at the node
  name `hiker_rigged` and keeps `hiker_rigged/Armature/Skeleton3D` and
  `hiker_rigged/AnimationPlayer`. Bone names, rest pose, roll, scale and the animation
  library stay the same.
- `SurvivalEquip` node in `player.tscn` (`equip_system.gd`):

```gdscript
var equip := player.get_node("SurvivalEquip")
equip.equip_item(item)        # uses item.equip_slot, calls InventoryManager.set_equipped_item
equip.unequip_slot("head")
```

  - Part-based scenes: every mesh child mounts on its own bone.
  - Other scenes: root metadata `attach_bones`, `attach_offset`, `attach_rotation_deg`.
  - Mounts follow the bone rotation (rest pose orientation plus the rotation the bone made
    since rest), so plates, straps and boots stay on the limb when it moves.
  - Offsets are in character space: +X = character left, +Y = up, +Z = front.
- `Scripts/InventoryCharacterPreview.gd` mounts a hidden `equip_system.gd` node
  (`manage_slot_count = false`) on the preview skeleton, so the inventory preview shows the
  same equipped items as the world view and never changes the slot count. The preview camera
  and its behaviour are unchanged.
- `Scripts/InventoryHUD.gd` refreshes on `equipment_changed`, so the equipped list, the
  equipped count and the Equip/Unequip button follow every equipment change.

## Inventory slots from backpacks

`InventoryManager.set_slot_count(n)` is called by the equip system:

- no backpack: 20 slots (base)
- Small Backpack: 32 slots
- Medium Backpack: 48 slots
- Large Backpack: 64 slots
- plus `storage_space` of other equipped items (Cargo Pants +4, Tool Pouch +4)

## Crafting

34 recipes are in `ItemData/Recipes/` and use the five SurvivalCharacter materials
(`wood`, `stone`, `cloth`, `leather`, `metal`). `main.tscn` registers all 34 next to the 3 old
recipes (37 total) and gives small starting stacks of the five materials.

## Rebuild the assets

Run from the project root:

```
python SurvivalCharacter/_tools/generate_placeholder_assets.py
python SurvivalCharacter/_tools/generate_armor_pieces.py
godot --headless --path . --import
```

The second script must run after the first: the first one skips the armor scenes
(`ARMOR_SCENE_ITEMS`) and the four new armored item icons.

## Validation

Headless check: `godot --headless --path . -s _tmp_survival_armor_test.gd` (temporary test
script in the project root; log: `_tmp_survival_armor_test.log`). It checks item data and
recipes, armor parts and bones, independent equip/unequip of all 8 armor categories,
bone-follow under a leg bend, the slot grid, the preview mirror and the HUD count.
Visual renders: `_tmp_render_char.gd` (armor in rest pose and in the "run" pose) and
`_tmp_render_preview.gd` (real inventory UI preview).

## What is still missing for the full "AAA" goal

- A newly sculpted body mesh, face, hair and final clothing meshes (replacing the hiker mesh).
- Final sculpted armor, weapons, packs and tools instead of the fitted shells and primitives.
- Final hand-drawn icons and the character's own 4K texture set in `Textures/`.
