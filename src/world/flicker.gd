extends Node3D
## Makes a child named "Flame" (and any OmniLight3D) flicker like a gas ring.

var _t := randf() * 10.0


func _process(dt: float) -> void:
	_t += dt
	var k := 1.0 + 0.12 * sin(_t * 23.0) + 0.08 * sin(_t * 37.0 + 1.3)
	var flame := get_node_or_null("Flame") as Node3D
	if flame:
		flame.scale = Vector3(1.0, k, 1.0)
	for c in get_children():
		if c is OmniLight3D:
			(c as OmniLight3D).light_energy = 0.4 * k
