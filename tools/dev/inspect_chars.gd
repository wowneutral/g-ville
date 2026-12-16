extends SceneTree
func _init():
	var s = load("res://assets/chars/ual1.glb").instantiate()
	var ap: AnimationPlayer = s.find_child("AnimationPlayer", true, false)
	print("ap path ", s.get_path_to(ap), " root_node ", ap.root_node, " libs ", ap.get_animation_library_list())
	var a = ap.get_animation("Walk"); print("walk len ", a.length, " tracks ", a.get_track_count())
	for i in min(4, a.get_track_count()): print("  track ", a.track_get_path(i), " type ", a.track_get_type(i))
	for n in ["Idle","Walk","Jog_Fwd","Sprint","Punch_Jab","Driving","Death01","Pistol_Aim_Neutral"]: print("  ", n, " ", ap.get_animation(n).length, " loop ", ap.get_animation(n).loop_mode)
	for n in s.find_children("*", "", true, false): print("  ualnode ", n.get_class(), " ", s.get_path_to(n))
	for f in ["Male", "Female"]:
		var m = load("res://assets/chars/Superhero_%s_FullBody.gltf" % f).instantiate()
		var sk: Skeleton3D = m.find_child("Skeleton3D", true, false)
		print(f, " bones ", sk.get_bone_count(), " path ", m.get_path_to(sk))
		var names = []
		for b in sk.get_bone_count(): names.append(sk.get_bone_name(b))
		print("  ", names)
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var me: Mesh = mi.mesh; print("  mesh ", mi.name, " surfaces ", me.get_surface_count(), " aabb ", me.get_aabb())
			for si in me.get_surface_count(): print("    surf ", si, " mat ", me.surface_get_material(si).resource_name if me.surface_get_material(si) else "-", " verts ", me.surface_get_array_len(si))
	quit()
