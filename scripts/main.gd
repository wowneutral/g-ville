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
	world = preload("res://scripts/world.gd").new(); world.name = "World"; add_child(world)
	world.build()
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
	envc.apply_quality(int(game.save.quality))
	au.vol_master = float(game.save.vol); au.vol_music = float(game.save.music); au.apply_volume()
	hud.show_title(true)
	ai.populate(true)
	var args = OS.get_cmdline_user_args()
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
			await get_tree().physics_frame
		print("speed after ", nf * 3, " phys frames: ", game.P.car.speed, " pos ", game.P.car.global_position)
		await _frames(nf); await _shot("drive")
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
			print("LEVEL ", n, " body ", game.body.global_position, " chunks ", game.br.chunks.size(), " exits ", game.br.exits.size() if "exits" in game.br else -1, " fps ", Engine.get_frames_per_second())
			await _shot("lvl%02d" % int(n))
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
