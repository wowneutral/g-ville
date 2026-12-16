extends SceneTree
var frames = 0
var people = []
var cam: Camera3D
func _init():
	var root3 = Node3D.new(); get_root().add_child(root3)
	var env = WorldEnvironment.new(); var e = Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55, 0.65, 0.75); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.6, 0.65, 0.7); e.ambient_light_energy = 0.7; e.tonemap_mode = Environment.TONE_MAPPER_AGX; env.environment = e; root3.add_child(env)
	var sun = DirectionalLight3D.new(); sun.rotation = Vector3(-0.7, 0.5, 0); sun.light_energy = 1.7; sun.shadow_enabled = true; root3.add_child(sun)
	cam = Camera3D.new(); root3.add_child(cam); cam.fov = 38
	var fl = MeshInstance3D.new(); var pm = PlaneMesh.new(); pm.size = Vector2(30, 30); fl.mesh = pm; root3.add_child(fl)
	var P = load("res://scripts/person.gd")
	var specs = [{"who": "glenn"}, {"who": "laith"}, {"cop": true}, {}, {"female": true}, {}]
	var x = -2.5
	for sp in specs:
		var p = P.new(); root3.add_child(p); p.setup(sp); p.position = Vector3(x, 0, 0); x += 1.0; people.append(p)
	people[0].speed = 0.0; people[1].speed = 1.5; people[2].set_weapon("pistol"); people[2].aim = true; people[3].speed = 3.6; people[4].speed = 1.4; people[5].speed = 6.5
	var v = OS.get_environment("VIEW")
	if v == "face": cam.position = Vector3(-2.0, 1.68, 1.3)
	elif v == "gun": cam.position = Vector3(1.2, 1.6, 1.6)
	elif v == "q34": cam.position = Vector3(-1.2, 1.7, 0.9)
	else: cam.position = Vector3(0, 1.3, 6.5)
func _process(dt):
	frames += 1
	if frames == 2:
		var v = OS.get_environment("VIEW")
		if v == "face": cam.look_at(Vector3(-2.0, 1.62, 0))
		elif v == "gun": cam.look_at(Vector3(-0.5, 1.35, 0))
		elif v == "q34": cam.look_at(Vector3(-2.0, 1.62, 0))
		else: cam.look_at(Vector3(0, 0.95, 0))
	for p in people: p.tick(1.0 / 30.0, cam.global_position)
	if frames == 20:
		get_root().get_texture().get_image().save_jpg("/tmp/claude-0/-home-claude/2ab8cafc-6f9d-5af2-b9c6-12af3aaef620/scratchpad/person_%s.jpg" % OS.get_environment("VIEW"), 0.9); print("saved"); quit()
	return false
