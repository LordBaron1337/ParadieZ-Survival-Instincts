extends OmniLight3D

## Small flicker for campfires, torch lanterns and lava embers.

@export var base_energy: float = 2.2
@export var flicker: float = 0.35
var _t: float = 0.0
var _seed: float = 0.0


func _ready() -> void:
	_seed = randf() * 100.0


func _process(delta: float) -> void:
	_t += delta
	var n := sin(_t * 9.0 + _seed) * 0.5 + sin(_t * 17.3 + _seed * 1.7) * 0.3 + sin(_t * 3.1 + _seed * 0.3) * 0.2
	light_energy = base_energy * (1.0 + n * flicker)
