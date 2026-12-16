extends SceneTree
var n = 0
func _process(dt):
	n += 1
	if n == 2:
		var C = load("res://scripts/car.gd")
		for i in 2:
			var c = C.new(); get_root().add_child(c); c.setup("sports")
			var fl = c.body_root.find_child("wheel_fl", true, false)
			var aabb = AABB()
			for mi in c.body_root.find_children("*", "MeshInstance3D", true, false):
				if mi.mesh.get_surface_count() > 4: print("  body mesh surfaces ", mi.mesh.get_surface_count())
			print("car ", i, " wheel_fl local-to-car ", c.to_local(fl.global_position), " root rot ", c.body_root.rotation, " scale ", c.body_root.scale)
			# find headlight-ish material: emission
		quit()
	return false
