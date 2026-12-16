extends SceneTree
func _init():
	var ap = load("res://assets/chars/ual1.glb").instantiate().find_child("AnimationPlayer", true, false)
	for n in ["Driving", "Idle", "Sitting_Idle"]:
		var a = ap.get_animation(n)
		for i in a.get_track_count():
			if str(a.track_get_path(i)).ends_with(":pelvis") and a.track_get_type(i) == Animation.TYPE_POSITION_3D:
				print(n, " pelvis pos ", a.position_track_interpolate(i, 0.2))
	quit()
