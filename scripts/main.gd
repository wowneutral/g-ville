extends Node3D

var world
var envc
var game
var hud
var au
var ai
var mis
const SHOTS = "/tmp/claude-0/-home-claude/2ab8cafc-6f9d-5af2-b9c6-12af3aaef620/scratchpad/"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # only cars + the player opt in (they move in physics)
	# loading screen first, so the window draws and responds while Gainesville is built
	var load_ui = CanvasLayer.new(); load_ui.layer = 100; add_child(load_ui)
	var bg = ColorRect.new(); bg.color = Color(0.03, 0.03, 0.04); bg.set_anchors_preset(Control.PRESET_FULL_RECT); load_ui.add_child(bg)
	var lt = Label.new(); lt.text = "G-VILLE"; lt.add_theme_font_size_override("font_size", 96); lt.add_theme_color_override("font_color", Color(1, 0.55, 0.15)); lt.set_anchors_preset(Control.PRESET_CENTER); lt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lt.position -= Vector2(200, 90); lt.size = Vector2(400, 120); load_ui.add_child(lt)
	var ls = Label.new(); ls.text = "Loading Gainesville…"; ls.add_theme_font_size_override("font_size", 24); ls.set_anchors_preset(Control.PRESET_CENTER); ls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ls.position += Vector2(-300, 40); ls.size = Vector2(600, 40); load_ui.add_child(ls)
	await get_tree().process_frame; await get_tree().process_frame
	world = preload("res://scripts/world.gd").new(); world.name = "World"; add_child(world)
	var names = {"_roads": "roads", "_osm_buildings": "6,800 buildings", "_props": "street props", "_trees": "the oak canopy", "_lamps": "street lights", "_landmarks": "Century Tower & the Swamp"}
	world.loading_cb = func(m): ls.text = "Loading Gainesville… " + names.get(m, "")
	await world.build()
	ls.text = "Compiling shaders (first launch can take a minute)…"
	await get_tree().process_frame
	envc = preload("res://scripts/env.gd").new(); add_child(envc)
	envc.setup(self, 17.4)
	game = preload("res://scripts/game.gd").new(); game.name = "Game"; add_child(game)
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	au = preload("res://scripts/audio.gd").new(); add_child(au)
	ai = preload("res://scripts/ai.gd").new(); add_child(ai); ai.process_mode = Node.PROCESS_MODE_DISABLED
	mis = preload("res://scripts/missions.gd").new(); add_child(mis); mis.process_mode = Node.PROCESS_MODE_DISABLED
	hud = preload("res://scripts/hud.gd").new(); add_child(hud)
	game.setup(world, envc, hud, au, ai, mis)
	ai.setup(game); mis.setup(game); au.setup(game); hud.setup(game)
	game.br = preload("res://scripts/backrooms.gd").new(); add_child(game.br); game.br.setup(game)
	game.pz = preload("res://scripts/pizzaplex.gd").new(); add_child(game.pz); game.pz.setup(game)
	game.admin = preload("res://scripts/admin.gd").new(); add_child(game.admin); game.admin.setup(game)
	envc.apply_quality(int(game.save.quality))
	var warm = preload("res://scripts/car.gd").new(); add_child(warm); warm.setup("sports"); warm.queue_free()   # cache the sports car mesh behind the loading screen
	au.vol_master = float(game.save.vol); au.vol_music = float(game.save.music); au.apply_volume()
	hud.show_title(true)
	ai.populate(true)
	await get_tree().process_frame; await get_tree().process_frame
	load_ui.queue_free()
	var args = OS.get_cmdline_user_args()
	# pre-build the Pizzaplex while the title screen is up, so entering it later is instant
	var testing = "--trailer" in args
	for a in args: if a.begins_with("--test="): testing = true
	if not testing:
		await get_tree().create_timer(1.5).timeout
		var t0 = Time.get_ticks_msec()
		if not game.pz.built: game.pz._build()
		print("pizzaplex prebuilt in ", Time.get_ticks_msec() - t0, " ms")
	for a in args:
		if a.begins_with("--test="): _test(a.split("=")[1])
		if a == "--trailer":
			var tr = preload("res://scripts/trailer.gd").new(); add_child(tr); tr.run(self)

# ------------------------------------------------------------------ automated test harness (only used in development)
func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(SHOTS + "t_%s.jpg" % name, 0.85); print("SHOT ", name)

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _test(kind: String) -> void:
	await _frames(3)
	envc.sky.minutes_per_day = 100000.0
	if kind == "title":
		envc.sky.current_time = 17.6; await _frames(int(OS.get_environment("NF") if OS.get_environment("NF") != "" else "10")); await _shot("title"); get_tree().quit(); return
	game.start_game(true)
	envc.sky.current_time = float(OS.get_environment("HOUR")) if OS.get_environment("HOUR") != "" else 17.2
	var nf = int(OS.get_environment("NF")) if OS.get_environment("NF") != "" else 10
	if kind == "house":
		# close look at real buildings near the start
		var p0 = game.body.global_position; var shots = 0
		var want = OS.get_environment("STYLE") if OS.get_environment("STYLE") != "" else "house"
		for b in world.D.bldp:
			if b.s != want: continue
			var o = b.o; var c = Vector3(float(o[0]), 0, float(o[1]))
			if c.distance_to(p0) > 400.0: continue
			var dir = Basis(Vector3.UP, float(o[4])) * Vector3(0, 0, 1)
			var campos = c + dir * (float(o[3]) * 0.5 + 9.0) + Basis(Vector3.UP, float(o[4])) * Vector3(4, 0, 0) + Vector3(0, 2.2, 0)
			game.mode = "cutscene"; game.cam.global_position = campos; game.cam.look_at(c + Vector3(0, 2.0, 0))
			await _frames(nf); await _shot("house%d" % shots); shots += 1
			if shots >= 2: break
		get_tree().quit(); return
	if kind == "perf":
		envc.apply_quality(int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 1)
		if OS.get_environment("DUMP") != "":
			await _frames(20)
			var cam = get_viewport().get_camera_3d(); var cp = cam.global_position
			var cnt = {}
			var stack = [get_tree().root]
			while stack.size() > 0:
				var nd = stack.pop_back()
				for ch in nd.get_children(): stack.append(ch)
				if nd is GeometryInstance3D and nd.is_visible_in_tree():
					var d = nd.global_position.distance_to(cp)
					var top = nd; var path = ""
					var anc = nd.get_parent()
					while anc and anc != world and anc != game and anc != self and anc != get_tree().root:
						if anc.get_script() != null: path = anc.get_script().resource_path.get_file(); break
						anc = anc.get_parent()
					if path == "": path = "(" + str(anc.name if anc else "?") + ")"
					var surf = 1
					if nd is MeshInstance3D and nd.mesh: surf = nd.mesh.get_surface_count()
					if nd is MultiMeshInstance3D and nd.multimesh and nd.multimesh.mesh: surf = nd.multimesh.mesh.get_surface_count()
					var key = nd.get_class() + " in " + path + (" <300m" if d < 300 else " far")
					if not cnt.has(key): cnt[key] = [0, 0]
					cnt[key][0] += 1; cnt[key][1] += surf
			var keys = cnt.keys(); keys.sort_custom(func(a, b): return cnt[a][1] > cnt[b][1])
			for k in keys.slice(0, 25): print("NODES ", cnt[k][0], " nodes ", cnt[k][1], " surfaces  ", k)
			get_tree().quit(); return
		for spot in ["start", "plaza", "uf", "midtown"]:
			if spot != "start" and world.spot.has(spot): game.body.global_position = world.sidewalk(Vector3(float(world.spot[spot][0]), 0, float(world.spot[spot][1]))) + Vector3(0, 1, 0)
			await _frames(30)
			var dc = 0.0; var ob = 0.0; var pr = 0.0; var pt = 0.0; var ph = 0.0; var n = 120
			var fts = []; var tl = Time.get_ticks_usec()
			if OS.get_environment("WALK") != "": Input.action_press("fwd"); Input.action_press("sprint")
			for i in n:
				await get_tree().process_frame
				var tn = Time.get_ticks_usec(); fts.append((tn - tl) / 1000.0); tl = tn
				dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME); ob += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME); pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
				pt += Performance.get_monitor(Performance.TIME_PROCESS); ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
			fts.sort()
			print("PERF %s draws %d objects %d prims %dk  frame med %.1fms p95 %.1fms max %.1fms" % [spot, dc / n, ob / n, pr / n / 1000, fts[n / 2], fts[int(n * 0.95)], fts[n - 1]])
			if OS.get_environment("SHOT") != "": await _shot("perf_" + spot)
		get_tree().quit(); return
	if kind == "foot":
		await _frames(nf); await _shot("foot")
		game.cam_yaw = game.P.h.yaw; await _frames(nf); await _shot("face")
		print("peds ", ai.peds.size(), " cars ", game.cars.size())
	elif kind == "drive":
		var c = game.spawn_car("sports", game.body.global_position + Vector3(3, 0, 0), PI)
		c.driver = null; c.npc = false
		await _frames(2); game.toggle_car()
		Input.action_press("fwd")
		var t0 = Time.get_ticks_msec()
		for i in nf * 3:
			await get_tree().physics_frame; game.mouse_idle = 5.0
		print("speed after ", nf * 3, " phys frames: ", game.P.car.speed, " pos ", game.P.car.global_position)
		for i in nf: game.mouse_idle = 5.0; await get_tree().process_frame
		var cc = game.P.car
		print("DBG fwd ", -cc.global_transform.basis.z, " vel ", cc.linear_velocity, " cam-car ", game.cam.global_position - cc.global_position, " cam_yaw ", game.cam_yaw, " heading ", cc.heading())
		await _shot("drive")
		Input.action_release("fwd")
	elif kind == "phys1":
		ai.TRAFFIC_N = 0; ai.PED_N = 0; ai.clear_cops()
		for c in game.cars.duplicate(): game.remove_car(c)
		var c = game.spawn_car(OS.get_environment("CT") if OS.get_environment("CT") != "" else "sports", Vector3(-196, 0, 200), PI)
		c.driver = null; c.npc = false
		await _frames(2); game.body.global_position = c.global_position + Vector3(2, 0, 0); game.toggle_car()
		for i in 60: await get_tree().physics_frame
		print("rest y=", snappedf(c.global_position.y, 0.01), " up=", snappedf(c.global_transform.basis.y.y, 0.01), " comps=", c.wheels.map(func(w): return snappedf(w.comp, 0.01)))
		Input.action_press("fwd")
		for i in 300:
			await get_tree().physics_frame
			if i % 30 == 29: print("t=", (i + 1) / 60.0, " v=", snappedf(c.speed, 0.1), " g=", c.grounded, " y=", snappedf(c.global_position.y, 0.01), " up=", snappedf(c.global_transform.basis.y.y, 0.02), " pitch=", snappedf(c.rotation.x, 0.01), " comps=", c.wheels.map(func(w): return snappedf(w.comp, 0.02)), " av=", c.angular_velocity.snappedf(0.01))
		Input.action_release("fwd")
	elif kind == "carside":
		# side view of each car type moving forward: the leading end must be the nose (headlights)
		ai.frozen = true
		var fb = StaticBody3D.new(); var fcs = CollisionShape3D.new(); var fbx = BoxShape3D.new(); fbx.size = Vector3(600, 1, 600); fcs.shape = fbx; fb.add_child(fcs); add_child(fb); fb.global_position = Vector3(0, -500.5, 0)
		var fl = MeshInstance3D.new(); var pm = PlaneMesh.new(); pm.size = Vector2(600, 600); fl.mesh = pm; add_child(fl); fl.global_position = Vector3(0, -499.99, 0)
		for tp in (OS.get_environment("CT").split(",") if OS.get_environment("CT") != "" else ["sports", "sedan", "suv", "police"]):
			var c = game.spawn_car(tp, Vector3(0, -499.4, 0), 0.0); c.driver = null; c.npc = false; c.ai = null; c.player_driven = true
			game.body.global_position = Vector3(30, -498, 0)
			for i in 40: await get_tree().physics_frame
			for i in 50:
				await get_tree().physics_frame; c.throttle = 1.0; c.brake = 0.0; c.steer_in = 0.0
			var v = c.linear_velocity; var p = c.global_position
			game.mode = "cutscene"
			game.cam.global_position = p + Vector3(9, 1.6, 0) * 1.0 + Vector3(0, 0, 0)
			game.cam.look_at(p + Vector3(0, 0.6, 0))
			await get_tree().process_frame; await get_tree().process_frame
			print("CARSIDE ", tp, " vel ", v, " fwd ", -c.global_transform.basis.z)
			await _shot("side_" + tp)
			game.remove_car(c); game.mode = "play"
		get_tree().quit(); return
	elif kind == "dyn":
		# vehicle dynamics metrics on open ground past the edge of town
		ai.TRAFFIC_N = 0; ai.PED_N = 0
		var base = Vector3(0, -499.4, 0)
		var fb = StaticBody3D.new(); var fcs = CollisionShape3D.new(); var fbx = BoxShape3D.new(); fbx.size = Vector3(6000, 1, 6000); fcs.shape = fbx; fb.add_child(fcs); add_child(fb); fb.global_position = Vector3(0, -500.5, 0)
		game.body.global_position = base + Vector3(-60, 1, 0); ai.frozen = true; ai.process_mode = Node.PROCESS_MODE_DISABLED
		for tp in (OS.get_environment("CT").split(",") if OS.get_environment("CT") != "" else ["sports", "sedan", "suv"]):
			var res = []
			# 1) launch + top speed
			var c = game.spawn_car(tp, base, 0.0); c.driver = null; c.npc = false; c.ai = null; c.player_driven = true
			for i in 30: await get_tree().physics_frame
			var t100 = -1.0; var t = 0.0
			print("dyn start ", tp, " pos ", c.global_position, " fps ", Engine.get_frames_per_second())
			c.throttle = 1.0
			for i in 60 * 25:
				await get_tree().physics_frame; t += 1.0 / 60.0
				c.throttle = 1.0; c.brake = 0.0; c.steer_in = 0.0; game.body.global_position = c.global_position + Vector3(8, 1, 0)
				if t100 < 0 and c.speed > 27.78: t100 = t
				if i % 300 == 0: print("  t ", t, " v ", c.speed, " y ", c.global_position.y)
			res.append("0-100 %.1fs top %.0f km/h" % [t100, c.speed * 3.6])
			game.remove_car(c)
			# 2) braking 100->0
			c = game.spawn_car(tp, base, 0.0); c.driver = null; c.npc = false; c.ai = null; c.player_driven = true
			for i in 20: await get_tree().physics_frame
			c.linear_velocity = -c.global_transform.basis.z * 27.78
			var p0 = c.global_position; var bt = 0.0
			for i in 600:
				await get_tree().physics_frame; c.throttle = 0.0; c.brake = 1.0; bt += 1.0 / 60.0; game.body.global_position = c.global_position + Vector3(8, 1, 0)
				if c.speed < 0.3: break
			res.append("brake 100-0 %.1fm %.1fs" % [p0.distance_to(c.global_position), bt])
			game.remove_car(c)
			# 3) steady full-lock turn at 50 km/h and lane change at 110 km/h
			for test in [[13.9, "turn"], [30.5, "lane"]]:
				c = game.spawn_car(tp, base, 0.0); c.driver = null; c.npc = false; c.ai = null; c.player_driven = true
				for i in 20: await get_tree().physics_frame
				c.linear_velocity = -c.global_transform.basis.z * test[0]
				var maxslip = 0.0; var spun = false; var yawr = 0.0; var h0 = c.heading()
				for i in 240:
					await get_tree().physics_frame
					var v: Vector3 = c.linear_velocity; var f = -c.global_transform.basis.z
					var slip = rad_to_deg(abs(f.signed_angle_to(Vector3(v.x, 0, v.z), Vector3.UP))) if v.length() > 3 else 0.0
					maxslip = max(maxslip, slip)
					if slip > 60: spun = true
					var target_v = test[0]; game.body.global_position = c.global_position + Vector3(8, 1, 0)
					c.throttle = clampf((target_v - c.speed) * 0.5, 0.0, 1.0) if test[1] == "turn" else 0.3
					c.brake = 0.0
					if test[1] == "turn": c.steer_in = 1.0
					else: c.steer_in = 1.0 if i < 24 else (-1.0 if i < 48 else 0.0)
					if i == 200: yawr = c.angular_velocity.y
				var latg = abs(yawr) * c.linear_velocity.length() / 9.8
				res.append("%s: v=%.0f maxslip=%.0fdeg spun=%s %s" % [test[1], c.speed * 3.6, maxslip, spun, ("radius=%.1fm latG=%.2f" % [c.linear_velocity.length() / max(abs(yawr), 0.01), latg]) if test[1] == "turn" else ("dheading=%.0fdeg yawrate_end=%.2f" % [rad_to_deg(wrapf(c.heading() - h0, -PI, PI)), c.angular_velocity.y])])
				game.remove_car(c)
			print("DYN ", tp, " | ", " | ".join(res))
		get_tree().quit(); return
	elif kind == "phys":
		# headless physics: accelerate, brake, turn
		var c = game.spawn_car("sports", Vector3(-196, 0, 100), PI)
		c.driver = null; c.npc = false
		await _frames(2); game.body.global_position = c.global_position + Vector3(2, 0, 0); game.toggle_car()
		Input.action_press("fwd")
		for i in 360:
			await get_tree().physics_frame
			if i % 60 == 59: print("t=", (i + 1) / 60.0, " v=", snappedf(game.P.car.speed, 0.1), " grounded=", game.P.car.grounded, " y=", snappedf(game.P.car.global_position.y, 0.01))
		Input.action_release("fwd"); Input.action_press("jump"); Input.action_press("left")
		var h0: float = game.P.car.heading()
		for i in 90: await get_tree().physics_frame
		print("handbrake turn: dheading=", snappedf(wrapf(game.P.car.heading() - h0, -PI, PI), 0.01), " v=", snappedf(game.P.car.speed, 0.1), " slip=", snappedf(game.P.car.slip_amount, 0.01))
		Input.action_release("jump"); Input.action_release("left"); Input.action_press("back")
		for i in 180: await get_tree().physics_frame
		print("after brake v=", snappedf(game.P.car.speed, 0.1))
		Input.action_release("back")
		var n = 0; var off = 0
		for car in game.cars:
			if car.ai: n += 1
		for i in 600: await get_tree().physics_frame
		for car in game.cars:
			if car.ai == null: continue
			var ne: Dictionary = world.nearest_edge(car.global_position)
			if ne.dist > float(world.edges[ne.e].w) * 0.5 + 1.0: off += 1
		var moving = 0
		for car in game.cars:
			if car.ai and abs(car.speed) > 2.0: moving += 1
		print("traffic ", n, " moving ", moving, " offroad ", off, " peds ", ai.peds.size(), " fps ", Engine.get_frames_per_second())
		game.set_wanted(2, "test")
		for i in 900: await get_tree().physics_frame
		var md = 1e9
		for cp in ai.cops: md = min(md, cp.global_position.distance_to(game.ppos()))
		print("cops ", ai.cops.size(), " nearest ", snappedf(md, 0.1), " wanted ", game.wanted, " mode ", game.mode)
	elif kind == "mat":
		var Kit = preload("res://scripts/br/kit.gd"); Kit.noise_tex = world.noise_tex
		var base = Vector3(0, -1000, 0)
		var ids = ["Ground068", "Rock058", "PavingStones138", "Concrete046"]
		for i in 4:
			var mi = MeshInstance3D.new(); var pm = PlaneMesh.new(); pm.size = Vector2(4, 4); mi.mesh = pm; mi.material_override = Kit.pbr(ids[i], Color(0.62, 0.62, 0.62), 0.1); mi.position = base + Vector3(-6 + i * 4.2, 0, 0); add_child(mi)
		var dl = DirectionalLight3D.new(); add_child(dl); dl.rotation_degrees = Vector3(-50, 30, 0); dl.light_energy = 2.0
		var envx = Environment.new(); envx.background_mode = Environment.BG_COLOR; envx.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; envx.ambient_light_energy = 0.2
		game.cam.environment = envx; envc.enter_interior(); game.set_process(false); hud.visible = false
		game.cam.global_position = base + Vector3(0, 6, 7); game.cam.look_at(base)
		await _frames(nf); await _shot("mat"); get_tree().quit(); return
	elif kind == "jobs":
		await _frames(5)
		print("jobs ", mis.JOBS.size(), " races ", mis.RACES.size(), " markers ", mis.markers.size())
		mis.start_job(mis.JOBS[1])
		for i in 30: await get_tree().process_frame
		print("job active ", mis.active != null, " step ", mis.step, " steps ", mis.active.steps.size() if mis.active else 0, " pay ", mis.active.pay if mis.active else 0)
		print("race pts ", mis.active.steps[-1].race if mis.active else [])
		get_tree().quit(); return
	elif kind == "pzboss":
		var pz = game.pz
		game.body.global_position = pz.entrance; await _frames(2)
		pz.enter(); pz._start_night(5); pz.atk_t = 99.0
		for i in nf: await get_tree().process_frame
		game.set_process(false)
		var bp = pz.boss.global_position
		game.cam.global_position = bp + Vector3(1.0, 5.4, -5.5); game.cam.look_at(bp + Vector3(0, 5.3, 0))
		for i in nf: pz.boss.tick(0.03, game.cam.global_position); await get_tree().process_frame
		await _shot("boss_face")
		game.cam.global_position = bp + Vector3(6, 2.5, -16); game.cam.look_at(bp + Vector3(0, 3.5, 0))
		for i in nf: pz.boss.tick(0.03, game.cam.global_position); await get_tree().process_frame
		await _shot("boss_wide")
		get_tree().quit(); return
	elif kind == "pz":
		var pz = game.pz
		game.body.global_position = pz.entrance; await _frames(2)
		pz.enter(); await _frames(nf); await _shot("pz_menu")
		pz._start_night(1)
		if OS.get_environment("PZLIT") != "": pz._set_blackout(false); hud.visible = false
		var views = [["pz_lobby", Vector3(0, 0.2, -25), PI, 0.08], ["pz_atrium", Vector3(-12, 0.2, -10), PI * 0.82, 0.12], ["pz_stage", Vector3(-6, 0.2, 18), PI * 0.95, 0.05], ["pz_arcade", Vector3(-26, 0.2, -6), PI * 0.85, 0.0],
			["pz_dining", Vector3(24, 0.2, -6), PI * 1.2, 0.0], ["pz_parts", Vector3(20, 0.2, 33), PI * 0.8, -0.05], ["pz_kitchen", Vector3(24, 0.2, 16), PI * 1.25, -0.05],
			["pz_race", Vector3(44, 0.2, -3), -PI * 0.42, 0.12], ["pz_race2", Vector3(88, 0.2, 26), -PI * 0.25 - PI, 0.15], ["pz_daycare", Vector3(13, 0.2, 43), 2.6, 0.1], ["pz_lasertag", Vector3(-44, 0.2, 6), PI / 2, 0.05]]
		if OS.get_environment("PZV") != "":
			var keep = OS.get_environment("PZV").split(",")
			views = views.filter(func(v): return v[0] in keep)
		for v in views:
			game.body.global_position = pz.PZ + v[1]; pz.yaw = v[2]; pz.pitch = v[3]
			for b in pz.bots: b.n.position = v[1] + Vector3(sin(v[2]) * -7.0, 0, cos(v[2]) * -7.0) if OS.get_environment("PZLIT") == "" else Vector3(0, -50, 0); b.state = "patrol"; b.path = []
			for i in nf: await get_tree().process_frame
			await _shot(v[0])
		pz.flash_on = true; game.body.global_position = pz.PZ + Vector3(-31, 0.2, -2); pz.yaw = PI; pz.pitch = 0.0
		for b in pz.bots: b.n.position = Vector3(-31, 0, 5); b.n.yaw = PI; b.state = "patrol"; b.path = [Vector3(-31, 0, 5)]
		for i in nf: await get_tree().process_frame
		await _shot("pz_flashlight")
		pz._scare(pz.bots[0])
		for i in 8: await get_tree().process_frame
		await _shot("pz_jumpscare")
		pz._start_night(3); await _frames(nf); pz.cam_yaw = 0.2; await _frames(nf); await _shot("pz_office")
		pz.cam_up = true; pz.cam_i = 0; await _frames(nf); await _shot("pz_cam")
		pz.cam_up = false; pz._start_night(5); for i in nf * 2: await get_tree().process_frame
		await _shot("pz_boss")
		get_tree().quit(); return
	elif kind == "anims":
		var A = preload("res://scripts/pz/animatronic.gd")
		var base = Vector3(0, -1600, 300)
		var fl = MeshInstance3D.new(); var pm = PlaneMesh.new(); pm.size = Vector2(30, 30); fl.mesh = pm; var fm = StandardMaterial3D.new(); fm.albedo_color = Color(0.1, 0.1, 0.12); fm.roughness = 0.2; fl.material_override = fm; fl.position = base; add_child(fl)
		var envx = Environment.new(); envx.background_mode = Environment.BG_COLOR; envx.background_color = Color(0.02, 0.01, 0.03); envx.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; envx.ambient_light_color = Color(0.5, 0.4, 0.6); envx.ambient_light_energy = 0.06; envx.tonemap_mode = Environment.TONE_MAPPER_AGX; envx.glow_enabled = true; envx.ssao_enabled = true; envx.ssr_enabled = true; envx.volumetric_fog_enabled = true; envx.volumetric_fog_density = 0.03; envx.adjustment_enabled = true; envx.adjustment_contrast = 1.2
		game.cam.environment = envx; envc.enter_interior(); game.set_process(false); hud.visible = false
		var key = SpotLight3D.new(); key.position = base + Vector3(0.4, 1.5, 6.5); key.look_at_from_position(key.position, base + Vector3(0, 1.4, 0)); key.spot_angle = 22; key.light_energy = 22; key.light_volumetric_fog_energy = 2.0; key.spot_range = 20; key.shadow_enabled = true; key.light_color = Color(1, 0.9, 0.8); add_child(key)
		var rim = OmniLight3D.new(); rim.position = base + Vector3(-3, 3, -3); rim.light_color = Color(0.8, 0.1, 0.2); rim.light_energy = 2; rim.omni_range = 10; add_child(rim)
		var bots = []
		var kinds = ["glenn", "laith", "gator", "shadow"]
		for i in 4:
			var b = A.new(); add_child(b); b.setup(kinds[i]); b.position = base + Vector3(-3.3 + i * 2.2, 0, 0); bots.append(b)
		game.cam.global_position = base + Vector3(0, 1.7, 6.2); game.cam.look_at(base + Vector3(0, 1.3, 0)); game.cam.fov = 55
		for i in nf:
			for b in bots: b.tick(0.033, game.cam.global_position)
			await get_tree().process_frame
		await _shot("anims")
		for b in bots: b.visible = false
		bots[0].visible = true; bots[0].position = base + Vector3(0, 0, 3.6); bots[0].yaw = 0.0
		key.position = base + Vector3(0.3, 2.0, 6.4); key.look_at_from_position(key.position, base + Vector3(0, 2.2, 3.6))
		game.cam.global_position = base + Vector3(0.15, 1.85, 5.0); game.cam.look_at(base + Vector3(0, 1.8, 3.6)); game.cam.fov = 50
		key.position = base + Vector3(0.5, 2.0, 5.6); key.look_at_from_position(key.position, base + Vector3(0, 2.2, 3.6)); key.light_energy = 10
		for i in nf: bots[0].tick(0.033, game.cam.global_position); await get_tree().process_frame
		await _shot("anim_face")
		bots[0].visible = false; bots[1].visible = true; bots[1].position = base + Vector3(0, 0, 3.6); bots[1].yaw = 0.0
		for i in nf: bots[1].tick(0.033, game.cam.global_position); await get_tree().process_frame
		await _shot("anim_face2")
		bots[1].visible = false; bots[2].visible = true; bots[2].position = base + Vector3(0, 0, 3.6); bots[2].yaw = 0.0
		for i in nf: bots[2].tick(0.033, game.cam.global_position); await get_tree().process_frame
		await _shot("anim_face3")
		bots[2].visible = false; bots[3].visible = true; bots[3].position = base + Vector3(0, 0, 3.6); bots[3].yaw = 0.0
		game.cam.global_position = base + Vector3(0.15, 2.0, 5.0); game.cam.look_at(base + Vector3(0, 1.95, 3.6))
		for i in nf: bots[3].tick(0.033, game.cam.global_position); await get_tree().process_frame
		await _shot("anim_face4")
		game.cam.global_position = base + Vector3(0, 1.7, 6.2); game.cam.look_at(base + Vector3(0, 1.3, 0)); game.cam.fov = 55
		bots[3].visible = false; bots[0].visible = true
		bots[0].position = base + Vector3(0, 0, 4.2); bots[0].yaw = 0.0
		for b in bots.slice(1): b.visible = false
		for i in nf:
			bots[0].jumpscare_pose(1.0); bots[0].tick(0.033, game.cam.global_position); await get_tree().process_frame
		await _shot("anim_scare")
		bots[0].visible = false; bots[2].visible = true; bots[2].position = base + Vector3(0, 0, 3.0); bots[2].speed = 3.5; bots[2].yaw = 0.6
		for i in nf:
			bots[2].tick(0.05, game.cam.global_position); await get_tree().process_frame
		await _shot("anim_walk")
		get_tree().quit(); return
	elif kind == "admin":
		await _frames(4)
		var A = game.admin
		A.show_panel(); await _frames(6); await _shot("admin_panel")
		A.tabs.current_tab = 5; await _frames(3); await _shot("admin_br")
		A.close()
		for s in ["uf", "midtown", "mall", "lakeAlice"]:
			A._tp_spot(s); await _frames(20); print("TP ", s, " -> ", game.ppos())
		A._tp_spot("uf"); await _frames(20)
		A._spawn_car("sports"); await _frames(10); print("cars ", game.cars.size())
		game.god = true; game.hurt_player(500); print("god hp ", game.P.hp)
		A._toggle_fly(); for i in 30: Input.action_press("fwd"); await get_tree().physics_frame
		Input.action_release("fwd"); print("fly pos ", game.body.global_position); A._toggle_fly()
		A._br_level(7); await _frames(40); print("BR active ", game.br.active, " lvl ", game.br.level)
		A._br_ent("hound"); await _frames(20); await _shot("admin_ent")
		A._br_level(12); await _frames(40); print("BR lvl ", game.br.level)
		A._pz_enter(2); await _frames(40); print("PZ mode ", game.pz.mode, " night ", game.pz.night, " br ", game.br.active)
		await _shot("admin_pz")
		A._tp_spot("uf"); await _frames(30); print("back ", game.pz.mode, " ", game.mode, " ", game.ppos())
		await _shot("admin_back")
		get_tree().quit(); return
	elif kind == "pzwalk":
		await _frames(4)
		game.admin._pz_enter(int(OS.get_environment("PZN")) if OS.get_environment("PZN") != "" else 1)
		await _frames(10)
		var p0 = game.body.global_position
		Input.action_press("fwd")
		for i in 120: await get_tree().physics_frame
		Input.action_release("fwd")
		print("PZWALK mode ", game.pz.mode, " moved ", game.body.global_position.distance_to(p0), " m")
		for i in 330: await get_tree().process_frame
		print("PZWALK center alpha ", game.hud.center_box.modulate.a, " tint ", game.hud.tint_rect.color.a, " text '", game.hud.center_big.text, "'")
		await _shot("pzwalk")
		get_tree().quit(); return
	elif kind == "levels":
		var lv = OS.get_environment("LV").split(",")
		await _frames(4)
		game.br.enter(game.body.global_position, int(lv[0]))
		for n in lv:
			game.br.load_level(int(n))
			game.br.t = 0.0
			for i in nf * 2: await get_tree().process_frame
			game.cam_yaw = 0.7; game.cam_pitch = -0.02
			for i in nf: await get_tree().process_frame
			var nm = 0
			for ck in game.br.chunks.values(): nm += ck.get_child_count() if ck is Node else 0
			print("LEVEL ", n, " nodes ", nm, " sun ", game.br.get_node("Sun").visible if game.br.has_node("Sun") else "none", " body ", game.body.global_position, " chunks ", game.br.chunks.size(), " exits ", game.br.exits.size() if "exits" in game.br else -1, " fps ", Engine.get_frames_per_second())
			await _shot("lvl%02d" % int(n))
			if OS.get_environment("ENT") != "":
				for et in OS.get_environment("ENT").split(","):
					var e = game.br.ENT.spawn(et, game.br, game.body.global_position, game.br.cfg)
					var fwd = Vector3(-sin(game.cam_yaw), 0, -cos(game.cam_yaw))
					e.node.global_position = game.body.global_position + fwd * 3.2 + Vector3(0.6, 0, 0)
					e.node.rotation.y = atan2(-fwd.x, -fwd.z)
					if e.node.has_method("tick"):
						e.node.yaw = e.node.rotation.y; e.node.speed = 1.0
						for i in 30: e.node.tick(0.03, game.cam.global_position); await get_tree().process_frame
					await _shot("ent_" + et)
					e.node.queue_free()
		get_tree().quit(); return
	elif kind == "worlds":
		await _frames(4)
		game.br.enter(game.body.global_position)
		for i in nf * 3: await get_tree().process_frame
		print("BR body ", game.body.global_position, " cam ", game.cam.global_position, " chunks ", game.br.chunks.size())
		game.cam_yaw = 0.6; game.cam_pitch = 0.05
		for i in nf: await get_tree().process_frame
		await _shot("backrooms")
		game.br.leave("escape")
		await _frames(4)
		game.body.global_position = game.pz.entrance; await _frames(2)
		game.pz.enter()
		for i in nf * 2: await get_tree().process_frame
		await _shot("office")
		game.pz.cam_yaw = 1.2; game.pz.lights_on = [false, true]
		Input.action_press("right") if false else null
		for i in nf: await get_tree().process_frame
		await _shot("office_door")
		game.pz.cam_up = true; game.pz.cam_i = 0
		for i in nf: await get_tree().process_frame
		await _shot("cam_stage")
		game.pz.cam_up = false; game.pz.hour = 5.99
		for i in 200: await get_tree().process_frame
		print("pz mode ", game.pz.mode, " boss ", game.pz.boss != null)
		game.cam_yaw = PI; game.cam_pitch = 0.15
		for i in nf * 2: await get_tree().process_frame
		await _shot("boss")
		game.pz.boss_hit(game.pz.boss, 2100.0)
		for i in nf * 3: await get_tree().process_frame
		await _shot("boss_phonk")
		print("phase ", game.pz.phase, " hp ", game.pz.boss_hp, " player hp ", game.P.hp)
	elif kind == "faces":
		await _frames(4)
		game.set_process(false)
		for who in ["glenn", "laith"]:
			var h = game.CH[who].h
			var hp: Vector3 = h.global_position
			for spec in [["close", 1.0, 0.0, 1.55], ["body", 3.2, 0.5, 1.0]]:
				var fy: float = h.yaw + spec[2]
				game.cam.global_position = hp + Vector3(sin(fy) * spec[1], spec[3] + 0.1, cos(fy) * spec[1]); game.cam.look_at(hp + Vector3(0, spec[3], 0))
				for i in nf:
					h.tick(0.033, game.cam.global_position); await get_tree().process_frame
				await _shot("%s_%s" % [who, spec[0]])
	elif kind == "shots":
		for spec in OS.get_environment("SPECS").split(";"):
			var v = spec.split(",")
			game.mode = "title"; game.title_t = 0
			var cam: Camera3D = game.cam
			cam.global_position = Vector3(float(v[1]), float(v[2]), float(v[3])); cam.look_at(Vector3(float(v[4]), float(v[5]), float(v[6])))
			envc.sky.current_time = float(v[7])
			game.set_process(false)
			await _frames(nf); await _shot(v[0])
	get_tree().quit()
