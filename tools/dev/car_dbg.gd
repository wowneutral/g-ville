extends SceneTree
var n = 0
func _process(dt):
	n += 1
	if n == 2:
		var C = load("res://scripts/car.gd")
		for t in ["sedan", "sports", "police", "bus"]:
			var c = C.new(); get_root().add_child(c); c.setup(t)
			var ms = c.find_children("*", "MeshInstance3D", true, false)
			var surf = 0
			for m in ms: surf += m.mesh.get_surface_count() if m.mesh else 0
			print(t, " meshes ", ms.size(), " surfaces ", surf)
			for m in ms.slice(0, 6): print("   ", m.get_path(), " ", m.mesh)
		quit()
	return false
