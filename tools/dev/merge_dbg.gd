extends SceneTree
var n = 0
func _process(dt):
	n += 1
	if n == 2:
		var C = load("res://scripts/car.gd")
		var c = C.new(); get_root().add_child(c); c.setup("sedan")
		for mi in c.body_root.get_children():
			if mi is MeshInstance3D:
				print("child ", mi.name, " pos ", mi.position, " surfaces ", mi.mesh.get_surface_count(), " aabb ", mi.mesh.get_aabb())
				for si in mi.mesh.get_surface_count(): print("   s", si, " verts ", mi.mesh.surface_get_array_len(si), " mat ", mi.mesh.surface_get_material(si))
		quit()
	return false
