extends SceneTree
## Prints a fitted model's size and where its walkable (upward-facing) surfaces are.
## Usage: godot --headless --path . --script res://tools/inspect_model.gd -- <asset> <longest_m> <turn_deg>

const Assets := preload("res://src/assets.gd")

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var holder: Node3D = Assets.load_fitted(args[0], float(args[1]), float(args[2]))
	if holder == null:
		print("missing ", args[0])
		quit()
		return
	print("size ", holder.get_meta("size"))
	var tris := PackedVector3Array()
	var stack: Array = [[holder, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var node: Node = item[0]
		var xf: Transform3D = item[1]
		if node is MeshInstance3D:
			for v in node.mesh.get_faces():
				tris.append(xf * v)
		for c in node.get_children():
			stack.append([c, xf * c.transform if c is Node3D else xf])
	# Area of upward-facing triangles per 10 cm of height, split by position along the hull.
	var bands := {}
	var half_w := {}
	for i in range(0, tris.size(), 3):
		var a := tris[i]; var b := tris[i + 1]; var c := tris[i + 2]
		var n := (b - a).cross(c - a)
		var area := n.length() * 0.5
		if area <= 0.0:
			continue
		var cen := (a + b + c) / 3.0
		var zk := int(floor(cen.z / 2.0))
		half_w[zk] = maxf(half_w.get(zk, 0.0), absf(cen.x))
		if absf(n.normalized().y) > 0.9 and absf(cen.x) < 1.2:
			var key := "%d|%.1f" % [zk, snappedf(cen.y, 0.1)]
			bands[key] = bands.get(key, 0.0) + area
	var keys := bands.keys()
	keys.sort()
	for k in keys:
		if bands[k] > 0.6:
			print("z_band(2m)|y ", k, "  area ", snappedf(bands[k], 0.1))
	var zs := half_w.keys()
	zs.sort()
	for z in zs:
		print("z_band ", z, " half_width ", snappedf(half_w[z], 0.01))
	quit()
