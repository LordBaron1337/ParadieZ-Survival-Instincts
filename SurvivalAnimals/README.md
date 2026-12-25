# SurvivalAnimals - test batch (Deer, Wild Boar, Hawk)

Creature system for ParadieZ: Survival Instinct. This folder holds the first test batch for
style and animation review. It does not touch any existing player scene, script, animation or
animator controller. Nothing outside `SurvivalAnimals/` was changed.

## Test batch content

| Animal | Biome folder | Behavior | Rig | Animations |
| --- | --- | --- | --- | --- |
| Deer | `Forest/` | passive | 20 bones | idle, walk, run, flee, eat, sleep, attack, take_damage, death |
| Wild Boar | `Forest/` | neutral (retaliates) | 21 bones | idle, walk, run, flee, eat, sleep, attack, take_damage, death |
| Hawk | `Meadow/` | neutral (hunts, dives) | 14 bones | idle, fly, glide, eat, sleep, attack, take_damage, death |

Each animal has one painted 512x512 atlas (4x4 cells of painted colour swatches), one skinned
mesh for LOD0 (3.0k-3.7k triangles) and one for LOD1 (1.1k-1.3k triangles, 55% detail),
hand-keyed style animations, a prefab, a data file and a 512x512 RGBA icon rendered from the
real model.

## Folder layout

```
SurvivalAnimals/
  README.md, ASSET_PROMPTS.md
  Core/animal_base.gd                 base AI controller used by every prefab (class SurvivalAnimal)
  Resources/<id>.tres                 11 ItemResource files (script Resources/ItemData.gd)
  Resources/Icons/<id>.png            512x512 RGBA painted resource icons
  Previews/                           review sheets: <animal>_views.jpg, <animal>_animations.jpg,
                                      test_batch_icons.jpg, test_batch_resources.jpg
  _tools/                             generator scripts (see below)
  <Biome>/
    Models/      <id>_mesh.res (LOD0), <id>_mesh_lod1.res, <id>_material.tres
    Textures/    <id>_albedo.png (512x512) + .import (mipmaps on)
    Animations/  <id>_anims.res (AnimationLibrary)
    Prefabs/     <id>.tscn  (CharacterBody3D + Rig/Skeleton3D + AnimationPlayer + capsule)
    Icons/       icon_<id>.png (512x512 RGBA, transparent background)
    Data/        <id>.json  (stats, AI, loot, animation list, paths)
```

## How the prefab works

- Root `CharacterBody3D` with script `res://SurvivalAnimals/Core/animal_base.gd`
  (`SurvivalAnimal`). Metadata: `animal_id`, `biome`, `data_path`.
- Children: `Rig` (Node3D) -> `Skeleton3D` -> `Body` (LOD0, visible to 26 m) and `BodyLOD1`
  (26-70 m, no shadows); `AnimationPlayer` (autoplay `idle`, library in `Animations/`);
  `CollisionShape3D` (capsule).
- `animal_base.gd` loads `Data/<id>.json`, then runs a small state machine:
  idle / eat / sleep / wander / return / flee / chase / attack / hit / dead.
  - passive: flees when the player comes close or health drops below `flee_at_health`.
  - neutral: chases and attacks only after `take_hit()` (retaliation).
  - flying (`"flying": true`, `hover_height`): keeps altitude and plays glide/fly.
- API: `take_hit(amount, from_pos)`, `roll_drops()`, signal `died(animal, drops)`.
  Attack damage goes to `Player/PlayerStats.damage()` (existing script).
- Do not rename nodes, bones or animation names; the scripts, tracks and data paths rely on them.

## Rebuild from source

Run from the project root (Godot 4.8 console exe, Python 3.12 with Pillow and numpy):

```
python SurvivalAnimals/_tools/paint_textures.py
godot --headless --path . --import
godot --headless --path . -s res://SurvivalAnimals/_tools/build_animals.gd
godot --path . -s res://SurvivalAnimals/_tools/render_previews.gd        # optional: -- deer|boar|hawk
python SurvivalAnimals/_tools/compose_sheets.py
python SurvivalAnimals/_tools/make_resources.py       # after raw icons exist in _tools/raw_icons
```

- `animal_kit.gd`: mesh primitives, skinning, skeleton, animation helpers.
- `deer_def.gd`, `boar_def.gd`, `hawk_def.gd`: bones, geometry, animations for one animal.
- `build_animals.gd`: writes models, animations, prefabs and data JSON.
- `render_previews.gd`: renders views, animation frame strips and the 512x512 icons.

## Placeholder / missing (see ASSET_PROMPTS.md)

- Meshes are script-built low-poly parts with rigid skinning (one bone per part). They are a
  stylised stand-in, not sculpted or hand-painted pack assets. Joints do not blend weights.
- Not built yet (next step after approval): the other 38 animals of the A-list, the remaining 13
  resources, crafting recipes, loot pickups, the biome spawn manager with spawn caps, and biome
  placement on the Terrain3D world.
- No sounds were created.
