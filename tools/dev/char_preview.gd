extends SceneTree
var frames = 0
var root3: Node3D
var ap: AnimationPlayer
func _init():
	root3 = Node3D.new(); get_root().add_child(root3)
	var env = WorldEnvironment.new(); var e = Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.5, 0.6, 0.7); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.6, 0.65, 0.7); e.ambient_light_energy = 0.6; e.tonemap_mode = Environment.TONE_MAPPER_AGX; env.environment = e; root3.add_child(env)
	var sun = DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.6, 0); sun.light_energy = 1.6; sun.shadow_enabled = true; root3.add_child(sun)
	var cam = Camera3D.new(); root3.add_child(cam); cam.position = Vector3(0, 1.2, 4.2); cam.look_at(Vector3(0, 0.95, 0)); cam.fov = 40
	var fl = MeshInstance3D.new(); var pm = PlaneMesh.new(); pm.size = Vector2(20, 20); fl.mesh = pm; root3.add_child(fl)
	var lib = load("res://assets/chars/ual1.glb").instantiate().find_child("AnimationPlayer", true, false).get_animation_library("")
	var x = -1.6
	for spec in [["Male", "hair-simpleparted", "Walk"], ["Female", "hair-long", "Idle"], ["Male", "hair-buzzed", "Jog_Fwd"], ["Male", "", "Punch_Cross"]]:
		var m: Node3D = load("res://assets/chars/Superhero_%s_FullBody.gltf" % spec[0]).instantiate(); root3.add_child(m); m.position.x = x; x += 1.1
		var sk: Skeleton3D = m.find_child("Skeleton3D", true, false)
		if spec[1] != "":
			var hs = load("res://assets/chars/%s.glb" % spec[1]).instantiate()
			for mi in hs.find_children("*", "MeshInstance3D", true, false):
				print("hair mesh ", mi.name, " skin ", mi.skin != null, " parent ", mi.get_parent().get_class())
				mi.get_parent().remove_child(mi); sk.add_child(mi); mi.skeleton = NodePath("..")
		var a = AnimationPlayer.new(); m.add_child(a); a.add_animation_library("", lib); a.play(spec[2]); a.seek(0.3, true)
	print("ready")
func _process(dt):
	frames += 1
	if frames == 8:
		get_root().get_texture().get_image().save_jpg("/tmp/claude-0/-home-claude/2ab8cafc-6f9d-5af2-b9c6-12af3aaef620/scratchpad/charprev.jpg", 0.9); print("saved"); quit()
	return false
