# World Environment – Systems Overview

ParadieZ: Survival Instincts – open-world survival environment (Godot 4.8, Terrain3D 1.1.0, Proton Scatter 4.2.0).

The world is 3072 x 3072 m (144 Terrain3D regions, region size 256 m, mesh size 64 m) with
9 biome zones, 12 POIs, 4 caves, 4 lakes, 5 rivers, 8 waterfalls, 4 natural ponds, a swamp and a
south-east coast. The geography (heights, biome layout, lakes, rivers, POIs) is unchanged from the
original generated map.

## 1. Build pipeline

```
python World/Tools/generate_world.py                      # offline data (height, control, colour, masks, world.json)
godot --headless --path . --import                        # import new assets
godot --headless --path . -s res://World/Tools/build_env_assets.gd   # procedural props (reeds, boulders, cliffs, lily pads)
godot --path . -s res://World/Tools/build_world.gd         # Terrain3D regions (windowed, Terrain3D GDExtension)
godot --headless --path . -s res://World/Tools/build_scatter.gd      # Proton Scatter scene from world.json
godot --path . res://World/Tools/world_probe.tscn --resolution 1280x720   # validation + screenshots
```

`generate_world.py` writes:

| File | Content |
|---|---|
| `World/Data/height.f32` | 3072 x 3072 float32 heights (m) |
| `World/Data/control.bin`, `color.bin` | Terrain3D control map words, terrain tint / wetness |
| `World/Data/lake_mask.png` | 8-bit lake basin IDs (1..4), used to fit lake water meshes |
| `World/Data/scatter_masks/<layer>.png` | 20 biome probability masks (1 byte per metre) for Proton Scatter |
| `World/Data/world.json` | POIs, lakes, ponds, rivers, falls, caves, trails, scatter layer manifest |

`build_world.gd` bakes the Terrain3D regions. `BAKE_TERRAIN_FOLIAGE = false`: the old
Terrain3D instancer foliage is no longer baked, because all vegetation is now placed by Proton Scatter.

## 2. Proton Scatter vegetation (primary scatter system)

Scene: `World/Scatter/world_scatter.tscn` (child `WorldScatter` of `World/World.tscn`, instanced in `main.tscn`).
Built by `World/Tools/build_scatter.gd`. Every layer is an editable `ProtonScatter` node with:

* one `ProtonScatterShape` (BoxShape 3072 x 2400 x 3072 m, world bounds and editor gizmo),
* a `ProtonScatterModifierStack` with `World/Scatter/mask_scatter_modifier.gd` - a Proton Scatter
  modifier (`extends base_modifier.gd`) that samples the layer's biome probability mask and the
  heightmap, puts each instance on the terrain surface, aligns it to the terrain normal and applies
  random yaw, scale and lean. It is driven by a `RandomNumberGenerator` seeded from the Proton Scatter
  `global_seed`, so placement is deterministic,
* one `ProtonScatterItem` per mesh asset (baked FBX scene in `World/Meshes`, generated prop in
  `World/Meshes/Env`, or project GLB) with proportion, shadow override, visibility range (distance
  culling) and optional material override.

Rendering: `render_mode = 0` (chunked multimeshes, chunk sizes 160-512 m), `lod_generate` on the
large solid layers (trees, boulders, cliffs), `force_rebuild_on_load = true` (threaded build,
about 0.2 s), `enable_updates_in_game = false`. Total 373 093 instances.

| Layer | Count | Assets | Placement rule (mask) |
|---|---|---|---|
| trees_deciduous | 20 036 | CommonTree_1..5 | valley / meadow / coast forest, gentle slopes |
| trees_conifer | 24 159 | Pine_1..5 | taiga, mountain flanks (70-185 m), canyon |
| trees_twisted | 2 460 | TwistedTree_1..5 | elder forest, plateau, swamp, light valley |
| trees_dead | 3 302 | DeadTree_1..5 | swamp, canyon, high altitude |
| bushes | 16 000 | Bush_Common, Bush_Common_Flowers | forest and meadow edges |
| ferns | 14 000 | Fern_1 | forest floor, swamp |
| plants | 16 000 | Plant_1, Plant_1_Big, Plant_7, Plant_7_Big | forest floor, swamp |
| clover | 12 000 | Clover_1..2 | meadows, denser near spawn / trails / POIs |
| wildflowers | 7 594 | Flower_3/4 Single + Group | meadow flower patches |
| petals | 6 903 | Petal_1..5 | meadow patches |
| mushrooms |6 000 | Mushroom_Common, Mushroom_Laetiporus | forest floor, swamp |
| grass | 210 000 | Grass_Common_Short/Tall, Grass_Wispy_Short/Tall | open land + forest, denser near the player |
| boulders | 5 023 | Rock_Medium_1..3, Boulder_Granite_A/B | rocky slopes, canyon, snow line, peaks |
| cliffs | 996 | Cliff_Spire_A/B, Boulder_Granite_A | steep mountain / canyon walls |
| pebbles | 10 948 | Pebble_Round_1..5, Pebble_Square_1..6 | beaches, banks, trail edges, rock areas |
| trail_stones | 4 200 | RockPath_* (10) | along every trail centre line |
| deadwood | 2 185 | Fallen_Log_Medium, Branch_Deadwood, Tree_Stump (GLB, bark material) | forest floor, swamp |
| reeds | 9 666 | Reed_Cluster_A/B, Cattail_A (new) | swamp pools, river shallows, lake rims |
| shore_rocks | 1 117 | Boulder_Granite_A, Boulder_Mossy_A, Rock_Medium_1, pebbles | beaches, river banks, lake rims |
| lilies | 512 | Lily_Pad_A/B (new) | calm swamp water at water level 0.92 m |

All masks exclude open water, POI pads and trail corridors (with a soft edge), so vegetation does not
grow on paths, structures or water. Forest areas get undergrowth (ferns, plants, bushes, deadwood,
mushrooms); meadows get flowers and clover; wetlands get reeds, dead trees and lilies; mountains get
boulders, cliff spires and sparse conifers.

## 3. Water systems (`World/Scripts/water_builder.gd`, `World/Shaders/water*.gdshader`)

* Sea: 3600 m plane at sea level 0 (south-east coast, sand/rock seabed painted in the terrain).
* Lakes: Mirror Lake, Mistwater, High Tarn, Timber Pond. Water is now a 2 m grid fitted to each lake
  basin (`lake_mask.png`), so it follows the real shoreline and never floats over lower land.
* Ponds: 8 small natural rock basins found by `find_ponds()` (closed ring, no spill, basin floor
  below spill level). Water plane at spill level - 0.2 m.
* Swamp pools at 0.96 m, river ribbons sampled every 6 m from the river bed and level profile
  (5 rivers), 4 waterfall curtains + spray particles (largest drop per river).
* Materials: depth-based colour and transparency, shoreline foam from the depth buffer, animated wave
  normals, fresnel sky tint, white-water streaks on steep river sections (UV2.x).

## 4. Natural paths and trails

`generate_world.py` builds 10 smoothed trails between POIs, lakes and caves (7 original + 3 new:
Forgotten Shrine -> Echo Cave, Mire Stilt Hut -> Gorge Grotto -> Sunken Temple, Mountain Shelter ->
Glacier Cave). Trails are painted into the terrain as a worn packed-earth strip (texture blend, tint,
wetness) and dressed by Proton Scatter: trail stones along the centre, pebbles, grass and vegetation
on the edges, and the vegetation masks keep a clear corridor.

## 5. New environment props (`World/Tools/build_env_assets.gd` -> `World/Meshes/Env/*.scn`)

| Asset | Use |
|---|---|
| Reed_Cluster_A/B, Cattail_A | wetland / bank reeds with seed heads |
| Lily_Pad_A/B | swamp water surface |
| Boulder_Granite_A/B, Boulder_Mossy_A | shoreline, mountain and trail boulders (terrain rock textures) |
| Cliff_Spire_A/B | crags on steep mountain and canyon slopes |

New sections in the project GLB library (`Assets/Forest_Debris/*`) are used as deadwood with the
existing bark material. All other assets are the existing foliage FBX library (68 baked meshes) and
existing world textures. `Assets/Trees`, `Assets/Rocks`, `Assets/Vegetation` GLBs are untextured
low-detail meshes without materials, so they were not used.

## 6. Atmosphere (`World/Scripts/world_root.gd::_apply_atmosphere`)

Adds aerial haze, light volumetric fog (density 0.0032, 180 m) and a small contrast/saturation
grade to the Sky3D environment at load time. Time of day, sun, moon, clouds and sky stay under
Sky3D control. `main.tscn` is not modified.

## 7. Validation

`World/Tools/world_probe.tscn` loads the real `main.tscn`, waits for the terrain and Proton Scatter,
prints per-layer instance counts and height deltas, saves screenshots to `World/Screenshots/` and
runs a player movement / terrain collision test. Last run: 20 scatter nodes, 373 093 multimesh
instances, player moved 12.5 m on the terrain collider and stayed on the floor, no script errors.

## 8. Known limitations / next steps

* Waterfall curtains now follow terrain; remaining spray uses layered particles. If the 40/24-particle
  spray is still too heavy on low-end GPUs, reduce `amount` in `water_builder.gd::_fall()`.
* The foliage meshes are the project's stylized FBX assets; they have one LOD each in the scatter
  (auto-LOD is generated for trees/rocks/cliffs), no impostor billboards.
* Volumetric fog + SDFGI + SSR are enabled, as before; on low-end GPUs reduce
  `volumetric_fog_density` or disable volumetric fog in `world_root.gd::_apply_atmosphere`.
* Natural closed depressions were rare on this terrain; the generator found 8 small rock ponds in
  the west canyon / plateau area. The rest of the lowlands drain to the existing lakes, rivers and
  the swamp.
* `Assets/Trees`, `Assets/Rocks`, `Assets/Vegetation` GLBs are untextured, material-less meshes and
  are still unused.

## 9. Performance and visual polish pass (Dec 2026)

### Waterfalls
* `water_builder.gd::_fall()` now samples `World/Data/height.f32` and fits both the top and bottom
  edges of each curtain to the real terrain, with a 12 m downstream run. Curtain vertices are clamped
  above the terrain, so Tarn Falls and the Gorge falls no longer clip or float at the banks.
* The flat disc spray was replaced with layered effects: 40-particle fast spray, 24-particle soft
  volumetric mist, a foam patch and 5 wet-rock spheres at the base. Effects are unshaded billboards
  with small particle counts.
* `waterfall.gdshader` unchanged; `water.gdshader` improved (depth colour, shoreline foam, cascade
  white water, fresnel, subtle vertex swell).

### Vegetation materials
* `World/Tools/polish_foliage_materials.gd` polishes all 47 baked mesh scenes in place: solid parts
  get roughness/normal/anisotropic filtering; leaf-like surfaces use `World/Shaders/foliage.gdshader`
  with albedo, normal, backlight translucency and wind sway. FBX geometry is unchanged.

### Scatter tuning
* `World/Tools/build_scatter.gd`: chunk sizes adjusted (grass 512, plants 256, pebbles 256, etc.),
  visibility ranges trimmed 8-28% for the densest small-prop layers, shadows disabled for small props,
  and LOD generation extended to bushes, boulders, cliffs, deadwood and shore rocks.
* Instance count unchanged: 20 scatter nodes, 373 093 multimesh instances.

### Measured performance (headless real-scene probe, 1280x720, same views)

| View | Before FPS | After FPS | Before draw calls | After draw calls | Before process ms | After process ms |
|---|---:|---:|---:|---:|---:|---:|
| 01_meadow_camp | 38.3 | 58.0 | 670 | 621 | 60.0 | 26.3 |
| 02_dense_forest | 24.2 | 45.6 | 467 | 414 | 60.1 | 24.9 |
| 04_lake_mirror | 17.7 | 53.8 | 976 | 947 | 63.4 | 31.4 |
| 05_river_gorge | 65.1 | 111.4 | 451 | 461 | 30.8 | 20.2 |
| 06_swamp_mire | 50.9 | 54.0 | 210 | 189 | 34.9 | 24.1 |
| 07_mountains | 34.4 | 130.0 | 400 | 392 | 33.6 | 18.3 |
| 09_coast_wreck | 44.9 | 62.1 | 337 | 279 | 33.2 | 22.2 |
| 11_canyon | 54.5 | 107.0 | 541 | 530 | 30.0 | 17.0 |

Video memory stayed about 1950 MB; static memory about 625 MB. Primitive counts were essentially
unchanged (dense forest 127.2M -> 125.5M). Before/after screenshots are in
`World/Screenshots/before/` and `World/Screenshots/`.

### Validation
* `main.tscn` loads with no script errors; Proton Scatter reports 20 nodes and 373 093 instances.
* `world_probe.tscn` completed: 12 screenshots saved, player moved 12.5 m on the terrain collider and
  stayed on the floor.
* Performance probe outputs: `World/Perf/baseline.json` and `World/Perf/after.json`.
