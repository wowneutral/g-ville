extends Node3D
## Core game: player (on foot / driving), camera, characters, crime & police, effects, save.

const CarS = preload("res://scripts/car.gd")
const HumanS = preload("res://scripts/person.gd")

var W   # world
var E   # env
var hud
var au
var ai
var mis
var cam: Camera3D
var mode = "title"   # title, play, switch, dead, intro
var gt = 0.0         # game seconds
var P = {"who": "glenn", "car": null, "hp": 100.0, "armor": 0.0, "money": 500, "meter": {"glenn": 100.0, "laith": 100.0}, "weapon": "fists", "ammo": {"pistol": 90, "rifle": 120}}
var aiming = false
var fire_cd = 0.0
var combo_t = 0.0
var tracers = []
var CH = {}
var body: CharacterBody3D
var cam_yaw = 0.0
var cam_pitch = 0.25
var cam_dist = 4.4
var mouse_idle = 10.0
var shake = 0.0
var sens = 0.0024
var invert = false
var wanted = 0
var last_seen = Vector3.ZERO
var evade_t = 0.0
var seen = false
var bust_t = 0.0
var focus_t = 0.0
var waypoint = null
var gps_path: Array = []
var gps_t = 0.0
var cars: Array = []
var followers = 0
var save = {"done": [], "money": 500, "tags": [], "races": [], "sens": 1.0, "vol": 0.8, "music": 0.7, "quality": 2, "invert": false}
var sw = {}
var death_t = 0.0
var passenger = null
var punch_cd = 0.0
var vel_y = 0.0
var foot_speed = 0.0
var fx_root: Node3D
var skid_mm: MultiMesh
var skid_i = 0
var particles = {}
var pickups: Array = []
var title_t = 0.0
var stunt = {}
var cinematic = false
var br
var pz
var perf_t = 0.0
var perf_frames = 0
var perf_checks = 0
var admin
var god = false
var inf_ammo = false

const SPOTS = {"glennHome": [-150, -110], "wings": [-60, 14], "hospital": [-232, 214], "police": [211, -130], "hideout": [318, 300], "duck": [560, -80]}

func spot(name: String) -> Vector3:
	var s = W.spot.get(name, [0, 0]) if W.OSM else SPOTS.get(name, W.spot.get(name, [0, 0]))
	return Vector3(float(s[0]), 0, float(s[1]))

# ------------------------------------------------------------------ setup
func setup(world, envc, h, a, aictl, missions) -> void:
	W = world; E = envc; hud = h; au = a; ai = aictl; mis = missions
	_load_save()
	_input_map()
	cam = Camera3D.new(); cam.fov = 62; cam.far = 4000; cam.near = 0.1; add_child(cam); cam.current = true
	var al = AudioListener3D.new(); cam.add_child(al); al.make_current()
	fx_root = Node3D.new(); add_child(fx_root)
	_make_fx()
	body = CharacterBody3D.new(); body.name = "PlayerBody"; add_child(body); body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var cs = CollisionShape3D.new(); var cap = CapsuleShape3D.new(); cap.radius = 0.32; cap.height = 1.8; cs.shape = cap; cs.position.y = 0.9; body.add_child(cs)
	body.floor_snap_length = 0.4; body.floor_max_angle = deg_to_rad(50)
	for who in ["glenn", "laith"]:
		var hm = HumanS.new(); add_child(hm)
		hm.setup({"who": who, "scale": 1.02 if who == "laith" else 0.99}); hm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		CH[who] = {"h": hm, "pos": Vector3.ZERO, "yaw": 0.0, "car": null, "hp": 100.0}
	CH.glenn.pos = W.sidewalk(spot("glennHome")) if W.OSM else spot("glennHome") + Vector3(4, 0.2, 10); CH.glenn.yaw = PI
	CH.laith.pos = W.sidewalk(spot("plaza") + Vector3(4, 0, 14)) if W.OSM else Vector3(250, 0.2, 55); CH.laith.yaw = 0.0
	for who in CH: CH[who].h.global_position = CH[who].pos
	_build_pickups()
	set_player("glenn")
	cam.global_position = body.global_position + Vector3(5, 4, 5)

func _input_map() -> void:
	var keys = {"fwd": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "jump": [KEY_SPACE], "enter": [KEY_F], "switch": [KEY_Q], "special": [KEY_E],
		"map": [KEY_M], "pause": [KEY_ESCAPE, KEY_P], "radio": [KEY_R], "sprint": [KEY_SHIFT], "horn": [KEY_H], "missions": [KEY_J], "look_back": [KEY_C], "camera": [KEY_V]}
	for a in keys:
		if not InputMap.has_action(a): InputMap.add_action(a)
		for k in keys[a]:
			var ev = InputEventKey.new(); ev.physical_keycode = k; InputMap.action_add_event(a, ev)
	for pair in [["punch", MOUSE_BUTTON_LEFT], ["kick", MOUSE_BUTTON_RIGHT], ["aim", MOUSE_BUTTON_RIGHT], ["wpn_next", MOUSE_BUTTON_WHEEL_DOWN], ["wpn_prev", MOUSE_BUTTON_WHEEL_UP]]:
		if not InputMap.has_action(pair[0]): InputMap.add_action(pair[0])
		var mb = InputEventMouseButton.new(); mb.button_index = pair[1]; InputMap.action_add_event(pair[0], mb)
	# gamepad
	var pad = {"enter": JOY_BUTTON_Y, "jump": JOY_BUTTON_A, "punch": JOY_BUTTON_B, "switch": JOY_BUTTON_LEFT_SHOULDER, "special": JOY_BUTTON_RIGHT_SHOULDER, "map": JOY_BUTTON_BACK, "pause": JOY_BUTTON_START, "radio": JOY_BUTTON_DPAD_RIGHT, "horn": JOY_BUTTON_LEFT_STICK}
	for a in pad:
		var jb = InputEventJoypadButton.new(); jb.button_index = pad[a]; InputMap.action_add_event(a, jb)

func _load_save() -> void:
	save.quality = 1 if OS.get_name() == "macOS" else 2
	if FileAccess.file_exists("user://save.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
		if d is Dictionary:
			for k in d: save[k] = d[k]
	if int(save.get("qv", 0)) < 3:   # graphics presets changed: start from the new default
		save.quality = 1 if OS.get_name() == "macOS" else 2; save.qv = 3
	P.money = int(save.money); sens = 0.0024 * float(save.sens); invert = bool(save.invert)

func write_save() -> void:
	save.money = P.money
	var f = FileAccess.open("user://save.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(save))

func start_game(free_roam: bool) -> void:
	mode = "play"
	if E.sky.current_time > 16.5 or E.sky.current_time < 7.0: E.sky.current_time = 13.5   # start in daylight
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show_title(false)
	cam_yaw = CH[P.who].yaw + PI
	au.set_radio(false)
	if not free_roam and save.done.size() == 0:
		hud.help("<b>WASD</b> move · <b>Mouse</b> look · <b>F</b> get in cars · <b>Q</b> switch to Laith · <b>M</b> map · <b>J</b> missions\nWalk into the yellow <b>G</b> marker to start the story.", 9.0)
	elif free_roam:
		hud.help("Free roam. Steal a car (<b>F</b>), cause chaos, collect the 10 graffiti tags.", 6.0)
	mis.refresh_markers()
	ai.populate(true)

# ------------------------------------------------------------------ player / characters
func ppos() -> Vector3: return P.car.global_position if P.car else body.global_position

func set_player(who: String) -> void:
	P.who = who; var c = CH[who]
	P.h = c.h; P.hp = c.hp; P.car = c.car
	if P.car:
		P.h.sit_in(P.car); body.process_mode = Node.PROCESS_MODE_DISABLED; body.global_position = P.car.global_position + Vector3(0, -10, 0); body.reset_physics_interpolation(); P.h.reset_physics_interpolation()
		P.car.driver = who; P.car.npc = false; P.car.ai = null
		P.car.add_headlights()
	else:
		body.process_mode = Node.PROCESS_MODE_INHERIT
		body.global_position = c.pos; P.h.hide_model(false); body.reset_physics_interpolation(); P.h.reset_physics_interpolation()
	cam_yaw = (P.car.heading() if P.car else c.yaw) + PI

func store_char() -> void:
	var c = CH[P.who]
	c.pos = P.car.global_position if P.car else body.global_position
	c.yaw = P.h.yaw; c.car = P.car; c.hp = P.hp

func switch_char() -> void:
	if mode != "play": return
	if mis.active and mis.active.get("lock", false): hud.help("You can't switch during this part of the mission.", 2.0); return
	if wanted > 0: hud.help("Lose the cops before switching.", 2.0); return
	store_char()
	var to = "laith" if P.who == "glenn" else "glenn"
	if not P.car: P.h.hide_model(false); P.h.global_position = body.global_position
	var from = cam.global_position
	var tgt: Vector3 = CH[to].car.global_position if CH[to].car else CH[to].pos
	sw = {"t": 0.0, "from": from, "to": to, "tgt": tgt, "a": from + Vector3(0, 260, 0), "b": tgt + Vector3(0, 280, 40)}
	mode = "switch"; au.sfx("whoosh", null, -2.0); au.set_radio(false)
	hud.show_switch(true, to)

func _update_switch(dt: float) -> void:
	sw.t += dt; var t: float = sw.t
	if t < 0.8:
		var k = smoothstep(0.0, 0.8, t); cam.global_position = sw.from.lerp(sw.a, k); cam.look_at(Vector3(sw.from.x, 0, sw.from.z) + Vector3(0.01, 0, 0.01))
	elif t < 1.9:
		var k = smoothstep(0.8, 1.9, t); cam.global_position = sw.a.lerp(sw.b, k)
		cam.look_at(Vector3(lerpf(sw.from.x, sw.tgt.x, k), 0, lerpf(sw.from.z, sw.tgt.z, k)) + Vector3(0.01, 0, 0.01))
	elif t < 2.7:
		var k = smoothstep(1.9, 2.7, t); var end: Vector3 = sw.tgt + Vector3(0, 4, 8); cam.global_position = sw.b.lerp(end, k); cam.look_at(sw.tgt + Vector3(0, 1, 0))
	else:
		hud.show_switch(false, "")
		set_player(sw.to); mode = "play"
		if P.car and au.station < au.STATIONS.size(): au.set_radio(true)

# ------------------------------------------------------------------ input
func _unhandled_input(ev: InputEvent) -> void:
	if pz and pz.mode in ["night", "jumpscare", "roam", "hide", "menu"] or (pz and pz.mode == "won" and mode == "fnag"): pz.handle_input(ev); return
	if pz and pz.mode == "won" and ev is InputEventKey and ev.pressed and ev.physical_keycode == KEY_ENTER: pz.leave(); return
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and mode in ["play"]:
		cam_yaw -= ev.relative.x * sens
		cam_pitch = clampf(cam_pitch + ev.relative.y * sens * (-1.0 if invert else 1.0), -0.6, 1.2)
		mouse_idle = 0.0
	if mode == "play":
		if ev.is_action_pressed("pause"): hud.pause(true); return
		if ev.is_action_pressed("map"): hud.toggle_map(); return
		if ev.is_action_pressed("missions"): hud.toggle_missions(); return
		if ev.is_action_pressed("enter"):
			if pz and pz.near_entrance(): pz.enter()
			else: toggle_car()
		if ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_F3: hud.toggle_fps()
		if ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_N and not P.car and br and not br.active and pz.mode == "" and not mis.active:
			br.enter(body.global_position)
		if ev.is_action_pressed("switch"): switch_char()
		if ev.is_action_pressed("special"): special()
		if ev.is_action_pressed("radio") and P.car: au.next_station()
		if ev.is_action_pressed("horn") and P.car: au.sfx("horn", P.car.global_position, 0.0); ai.honked(P.car)
		if ev.is_action_pressed("punch") and not P.car and P.weapon == "fists": punch()
		if ev.is_action_pressed("kick") and not P.car and P.weapon == "fists": kick()
		if ev.is_action_pressed("wpn_next") and not P.car: cycle_weapon(1)
		if ev.is_action_pressed("wpn_prev") and not P.car: cycle_weapon(-1)
		for i in 3:
			if ev is InputEventKey and ev.pressed and ev.physical_keycode == KEY_1 + i and not P.car: equip(["fists", "pistol", "rifle"][i])
		if ev is InputEventMouseButton and ev.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not hud.menu_open():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == "play": hud.pause(true)

# ------------------------------------------------------------------ main loop
func _physics_process(dt: float) -> void:
	if mode == "title": return
	if mode == "play" or mode == "dead":
		if P.car: _drive(dt)
		elif mode == "play": _foot(dt)

func _process(rdt: float) -> void:
	if mode == "title":
		_title_cam(rdt); hud.tick(rdt); return
	var dt = rdt
	gt += dt
	if mode == "switch": _update_switch(rdt)
	if pz: pz.tick(rdt)
	if br: br.tick(rdt)
	if mode == "fnag":
		hud.tick(rdt); au.tick(rdt); return
	# dynamic resolution: every second, nudge the 3D render scale to hold ~60 fps (city, Backrooms, Pizzaplex)
	perf_t += rdt; perf_frames += 1
	if perf_t > 1.0:
		var fps = perf_frames / perf_t; perf_t = 0.0; perf_frames = 0
		var vp = get_viewport()
		if fps < 50.0 and vp.scaling_3d_scale > 0.5:
			vp.scaling_3d_scale = max(0.5, vp.scaling_3d_scale - (0.1 if fps < 35.0 else 0.05)); vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			low_secs += 1
		elif fps > 62.0 and vp.scaling_3d_scale < E.max_scale:
			vp.scaling_3d_scale = min(E.max_scale, vp.scaling_3d_scale + 0.03)
		if fps >= 50.0: low_secs = 0
		# still struggling at minimum resolution for a few seconds: drop a graphics level
		if low_secs >= 6 and vp.scaling_3d_scale <= 0.51 and E.quality > 0 and mode == "play":
			E.apply_quality(E.quality - 1); save.quality = E.quality; write_save(); low_secs = 0
			hud.help("Lowered graphics to keep it smooth (%d fps). Change it in Settings." % int(fps), 4.0)
	if mode == "play" or mode == "dead":
		_update_camera(rdt)
		_crime_tick(dt)
		_pickups_tick(dt)
		if not (br and br.active) and (pz == null or pz.mode == ""): mis.tick(dt)
		P.meter[P.who] = min(100.0, P.meter[P.who] + dt * 4.0)
		combo_t = max(0.0, combo_t - dt)
		var other = "laith" if P.who == "glenn" else "glenn"
		P.meter[other] = min(100.0, P.meter[other] + dt * 4.0)
		if focus_t > 0.0:
			focus_t -= rdt / max(Engine.time_scale, 0.01) * Engine.time_scale
			if focus_t <= 0.0: Engine.time_scale = 1.0
		gps_t -= dt
		if gps_t <= 0.0: gps_t = 1.0; _update_gps()
	if mode == "dead":
		death_t -= rdt
		if death_t <= 0.0: _respawn()
	# humans
	for who in CH:
		var c = CH[who]
		if who != P.who and not c.car and mode != "switch":
			c.h.global_position = c.pos; c.h.yaw = c.yaw; c.h.speed = 0.0
		c.h.tick(dt, cam.global_position)
	E.sky.sun.directional_shadow_max_distance = E.sky.sun.directional_shadow_max_distance
	if mode == "play" and P.car: _stunts(rdt)
	else: _drift_s = 0.0; _air = 0.0
	var night: float = E.night_amount()
	W.update_time(night, E.hour())
	W.update_lamp_lights(cam.global_position, night if not (br and br.active) and (pz == null or pz.mode == "") else 0.0, rdt)
	# moonlit night instead of pitch black: blend in a cool ambient + a touch more exposure
	if not (br and br.active) and (pz == null or pz.mode == ""):
		E.env.ambient_light_sky_contribution = 1.0 - 0.6 * night
		E.env.ambient_light_color = Color(0.3, 0.36, 0.52); E.env.ambient_light_energy = 1.0 + 0.4 * night
		E.env.tonemap_exposure = 1.05 + 0.4 * night
	W.update_signals(gt)
	for c in cars: c.set_night(night)
	ai.tick(dt)
	au.tick(dt)
	hud.tick(dt)

func _title_cam(dt: float) -> void:
	if cinematic:
		W.update_time(E.night_amount(), E.hour()); W.update_signals(gt + title_t); title_t += dt
		var night = E.night_amount()
		for c in cars: c.set_night(night)
		ai.tick(dt); return
	title_t += dt * 0.035
	var c = (spot("tower") + Vector3(60, 0, -60)) if W.OSM else Vector3(-260, 0, 40)
	cam.global_position = c + Vector3(sin(title_t) * 260, 70 + sin(title_t * 0.7) * 20, cos(title_t) * 260)
	cam.look_at(spot("swamp") + Vector3(0, 20, 0) if W.OSM else Vector3(-300, 20, -60))
	W.update_time(E.night_amount(), E.hour()); W.update_signals(title_t * 30.0)
	ai.tick(dt)

# ------------------------------------------------------------------ on foot
func _foot(dt: float) -> void:
	var h = P.h
	var inp = Vector2(Input.get_axis("left", "right"), Input.get_axis("back", "fwd"))
	if h.down_t > 0.0: inp = Vector2.ZERO
	var fwd = Vector3(-sin(cam_yaw), 0, -cos(cam_yaw)); var right = Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var dir = (fwd * inp.y + right * inp.x)
	if dir.length() > 1.0: dir = dir.normalized()
	var sprint = Input.is_action_pressed("sprint")
	var target = (6.4 if sprint else 3.6) * dir.length()
	if Input.is_key_pressed(KEY_ALT): target = 1.4 * dir.length()
	foot_speed = move_toward(foot_speed, target, dt * (14.0 if target > foot_speed else 18.0))
	var v = body.velocity
	if dir.length() > 0.05:
		var want = atan2(dir.x, dir.z)
		h.yaw = lerp_angle(h.yaw, want, clampf(dt * 12.0, 0.0, 1.0))
	aiming = Input.is_action_pressed("aim") and P.weapon != "fists" and h.down_t <= 0.0
	h.aim = aiming
	var move_dir = Vector3(sin(h.yaw), 0, cos(h.yaw))
	if aiming:
		h.yaw = lerp_angle(h.yaw, cam_yaw + PI, clampf(dt * 20.0, 0.0, 1.0))
		h.aim_pitch = clampf(-cam_pitch + 0.15, -1.0, 1.0)
		target = min(target, 2.4)
		move_dir = dir.normalized() if dir.length() > 0.05 else Vector3.ZERO
		foot_speed = move_toward(foot_speed, target if dir.length() > 0.05 else 0.0, dt * 14.0)
	fire_cd = max(0.0, fire_cd - dt)
	if P.weapon != "fists" and Input.is_action_pressed("punch") and fire_cd <= 0.0 and h.down_t <= 0.0: shoot()
	var facing = move_dir
	v.x = facing.x * foot_speed; v.z = facing.z * foot_speed
	if body.is_on_floor():
		v.y = -1.0
		if Input.is_action_just_pressed("jump") and h.down_t <= 0.0: v.y = 5.2
	else: v.y -= 15.0 * dt
	if admin and admin.fly: v = Vector3.ZERO   # admin fly moves the body itself
	body.velocity = v; body.move_and_slide()
	if admin and admin.fly: pass
	elif body.global_position.y < -5 and body.global_position.y > -300: body.global_position = (W.sidewalk(spot("glennHome")) if W.OSM else spot("glennHome")) + Vector3(0, 1, 0); body.reset_physics_interpolation(); P.h.reset_physics_interpolation()
	h.global_position = body.global_position; h.speed = Vector2(body.velocity.x, body.velocity.z).length()
	if W.in_water(body.global_position.x, body.global_position.z):
		body.global_position += -facing * 0.5; hud.help("Glenn can't swim. Nobody in Gainesville swims in Lake Alice (alligators).", 2.0)
	punch_cd = max(0.0, punch_cd - dt)
	var near = nearest_car(4.0)
	if pz and pz.near_entrance(): hud.prompt("Press [F] to enter GLENN'S MEGA PIZZAPLEX")
	elif near and not mis.prompt_override:
		hud.prompt("Press <b>F</b> to %s" % ("steal car" if near.npc and near.driver == "npc" else "get in"))
	else: hud.prompt("")

# ------------------------------------------------------------ melee: lock-on, lunge, hit-stop
var lock_ped = null
func _melee_target(rng: float):
	# whoever is closest in front of you (or in front of the camera) gets the punch
	var me = body.global_position
	var fwd_cam = Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var best = null; var bs = 1e9
	for p in ai.peds:
		if p.state == "dead": continue
		var d = p.h.global_position - me; d.y = 0
		var L = d.length()
		if L > rng or L < 0.01: continue
		var facing = max(d.normalized().dot(fwd_cam), d.normalized().dot(Vector3(sin(P.h.yaw), 0, cos(P.h.yaw))))
		if facing < 0.2: continue
		var sc = L * (1.6 - facing)
		if sc < bs: bs = sc; best = p
	return best

func _melee(dmg: float, heavy: bool, delay: float, reach: float) -> void:
	var h = P.h
	var t = _melee_target(4.2)
	var f = Vector3(sin(h.yaw), 0, cos(h.yaw))
	if t:
		var d = t.h.global_position - body.global_position; d.y = 0
		f = d.normalized(); h.yaw = atan2(f.x, f.z)
		# lunge in to striking distance
		if d.length() > 1.0: body.velocity += f * clampf((d.length() - 0.9) * 9.0, 0.0, 14.0)
		lock_ped = t
	else: body.velocity += f * 1.5
	await get_tree().create_timer(delay).timeout
	if t and is_instance_valid(t.h) and t.state != "dead" and t.h.global_position.distance_to(body.global_position) < reach + 0.9:
		ai.melee_hit(t, f, dmg, heavy)
		_hitstop(0.07 if not heavy else 0.12); shake = max(shake, 0.25 if heavy else 0.12)
		_emit("sparks", t.h.global_position + Vector3(0, 1.3, 0), 4)
		hud.hitmark(heavy)
	else:
		ai.melee_at(body.global_position + f * 0.95 + Vector3(0, 1.1, 0), f, dmg, heavy)

func _hitstop(tm: float) -> void:
	if focus_t > 0.0: return
	Engine.time_scale = 0.05
	await get_tree().create_timer(tm, true, false, true).timeout
	if focus_t <= 0.0: Engine.time_scale = 1.0

func punch() -> void:
	if punch_cd > 0.0: return
	var h = P.h
	var k = (h.punch_kind + 1) % 3 if combo_t > 0.0 else 0
	h.do_punch(k); punch_cd = 0.34 if k == 2 else 0.22; combo_t = 0.8
	au.sfx("whoosh", body.global_position, -14.0, 1.6)
	_melee(30.0 if k < 2 else 55.0, k == 2, 0.12 if k < 2 else 0.18, 1.3)

func kick() -> void:
	if punch_cd > 0.0: return
	var h = P.h; h.do_kick(); punch_cd = 0.55
	au.sfx("whoosh", body.global_position, -12.0, 1.2)
	_melee(48.0, true, 0.2, 1.5)

func equip(w: String) -> void:
	if w != "fists" and br and br.active: hud.help("Your guns didn't make it through the floor.", 1.5); w = "fists"
	if w != "fists" and P.ammo.get(w, 0) <= 0: hud.help("No %s ammo." % w, 1.2); return
	P.weapon = w; P.h.set_weapon(w); au.sfx("door", body.global_position, -10.0, 2.0)

func cycle_weapon(d: int) -> void:
	var L = ["fists", "pistol", "rifle"]; var i = L.find(P.weapon)
	for n in 3:
		i = (i + d + 3) % 3
		if L[i] == "fists" or P.ammo[L[i]] > 0: equip(L[i]); return

func shoot() -> void:
	var w = P.weapon
	if P.ammo[w] <= 0: equip("fists"); return
	P.ammo[w] -= 1
	fire_cd = 0.32 if w == "pistol" else 0.1
	P.h.fire()
	if not aiming: P.h.yaw = cam_yaw + PI
	var from = cam.global_position
	var spread = (0.012 if aiming else 0.05) + foot_speed * 0.006
	var dir = (-cam.global_transform.basis.z + cam.global_transform.basis.x * randf_range(-spread, spread) + cam.global_transform.basis.y * randf_range(-spread, spread)).normalized()
	# aim assist: snap to the person closest to the crosshair (tighter cone when aiming)
	var cf = -cam.global_transform.basis.z; var best = null; var ba = deg_to_rad(5.0 if aiming else 11.0)
	for p in ai.peds:
		if p.state == "dead": continue
		var chest = p.h.global_position + Vector3(0, 1.25 if p.state != "down" else 0.3, 0)
		var to_p = chest - cam.global_position; var L = to_p.length()
		if L > 70.0 or L < 1.0: continue
		var ang = cf.angle_to(to_p / L)
		if ang < ba: ba = ang; best = chest
	if pz and pz.mode == "boss" and pz.boss:
		var bc = pz.boss.global_position + Vector3(0, 3.5, 0); var tb = bc - cam.global_position
		if cf.angle_to(tb.normalized()) < deg_to_rad(10.0): best = bc
	if best != null: dir = (best - cam.global_position).normalized()
	from += dir * (cam.global_position.distance_to(body.global_position) + 0.6)
	var to = from + dir * 220.0
	var q = PhysicsRayQueryParameters3D.create(from, to); q.exclude = [body.get_rid()]
	var hit = get_world_3d().direct_space_state.intersect_ray(q)
	var end = to if hit.is_empty() else hit.position
	var bh = pz.boss_ray(from, end) if pz else {}
	var ph = ai.ray_ped(from, end)
	if not bh.is_empty():
		end = bh.pos; pz.boss_hit(bh.node, 34.0 if w == "pistol" else 26.0); _emit("sparks", end, 10)
	elif not ph.is_empty():
		end = ph.pos; ai.shoot_ped(ph.ped, 40.0 if w == "pistol" else 30.0, dir)
		_emit("blood", end, 8); hud.hitmark(ph.ped.state == "dead")
	elif not hit.is_empty():
		_emit("sparks", end, 6)
		var col = hit.collider
		if col is RigidBody3D and col.has_method("damage"):
			col.damage(4.0); col.apply_impulse(dir * 60.0, end - col.global_position)
			if col.cop: ai.crime(max(3, wanted), "shot at a cop car", 1.0)
	var mz = P.h.muzzle_pos()
	_tracer(mz, end)
	_flash_light(mz, Color(1, 0.75, 0.4), 6.0, 0.06)
	au.sfx("gun_" + w, mz, 2.0 if w == "rifle" else 0.0)
	shake = max(shake, 0.12 if w == "pistol" else 0.08)
	cam_pitch = clampf(cam_pitch - (0.012 if w == "pistol" else 0.006), -0.6, 1.2)
	ai.gunshot(body.global_position)
	if P.ammo[w] <= 0: hud.help("Out of %s ammo." % w, 1.5)

func _tracer(a: Vector3, b: Vector3) -> void:
	var mi = MeshInstance3D.new(); var im = ImmediateMesh.new(); mi.mesh = im
	var m = StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(1, 0.85, 0.5); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	im.surface_begin(Mesh.PRIMITIVE_LINES, m); im.surface_add_vertex(a); im.surface_add_vertex(b); im.surface_end()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; fx_root.add_child(mi)
	var tw = create_tween(); tw.tween_property(m, "albedo_color:a", 0.0, 0.08); tw.tween_callback(mi.queue_free)

# ------------------------------------------------------------------ cars
func spawn_car(type: String, pos: Vector3, yaw: float, col = null) -> Node:
	var c = CarS.new()
	c.setup(type, col)
	add_child(c)
	c.global_transform = Transform3D(Basis(Vector3.UP, yaw + PI), pos + Vector3(0, 0.25, 0))  # yaw: heading angle, forward = (sin, cos)
	c.reset_physics_interpolation()
	c.game = self
	cars.append(c)
	return c

func remove_car(c) -> void:
	ai.drop_driver(c)
	if OS.get_environment("DBGRM") != "": print("remove_car ", c.type, " ", get_stack())
	cars.erase(c)
	if c == P.car: return
	c.queue_free()

func nearest_car(r: float):
	var best = null; var bd = r
	for c in cars:
		var d: float = c.global_position.distance_to(body.global_position)
		if d < bd and not c.wrecked: bd = d; best = c
	return best

func toggle_car() -> void:
	if mode != "play": return
	if P.car:
		if abs(P.car.speed) > 7.0: hud.help("Slow down to get out.", 1.2); return
		var c = P.car
		var side: Vector3 = c.global_transform.basis.x * -(c.S.W * 0.5 + 0.9)
		var p: Vector3 = c.global_position + side
		if W.solid_at(p): p = c.global_position - side
		body.process_mode = Node.PROCESS_MODE_INHERIT
		body.global_position = Vector3(p.x, c.global_position.y + 0.3, p.z); body.velocity = Vector3.ZERO; body.reset_physics_interpolation(); P.h.reset_physics_interpolation()
		c.throttle = 0; c.brake = 0.4; c.handbrake = true; c.steer_in = 0
		c.driver = null; c.remove_headlights()
		P.h.sit_in(null); P.h.hide_model(false); P.h.yaw = c.heading(); P.car = null; c.player_driven = false
		au.sfx("door", c.global_position); au.set_radio(false)
		hud.show_speed(false)
		cam_yaw = P.h.yaw + PI
	else:
		var c = nearest_car(4.0)
		if c == null: return
		if c.cop and wanted == 0: ai.crime(2, "stole a police car", 1.0)
		if c.driver == "npc":
			ai.eject_driver(c)
			ai.crime(1, "carjacking", 0.35)
		elif c.driver in ["glenn", "laith"] and c.driver != P.who:
			return
		ai.release_car(c)
		c.npc = false; c.driver = P.who; c.handbrake = false; c.brake = 0.0
		P.car = c; c.player_driven = true; P.h.sit_in(c); body.process_mode = Node.PROCESS_MODE_DISABLED; aiming = false; P.h.aim = false
		c.add_headlights(); c.set_night(E.night_amount())
		au.sfx("door", c.global_position)
		cam_yaw = c.heading() + PI
		hud.show_speed(true)
		if au.station < au.STATIONS.size(): au.set_radio(true); hud.show_radio(au.STATIONS[au.station].name, au.STATIONS[au.station].dj)
		hud.prompt("")

func _drive(dt: float) -> void:
	var c = P.car
	if mode != "play":
		c.throttle = 0; c.brake = 1; c.steer_in = 0; return
	var thr = Input.get_action_strength("fwd"); var brk = Input.get_action_strength("back")
	var st = Input.get_axis("left", "right")
	c.throttle = thr; c.brake = brk; c.steer_in = st; c.handbrake = Input.is_action_pressed("jump")
	if c.speed < -0.5 and thr > 0.1: c.brake = max(c.brake, thr); c.throttle = 0.0
	# skid marks & smoke
	if c.grounded > 0 and c.slip_amount > 0.55 and abs(c.speed) > 4.0:
		for i in [2, 3]:
			var w = c.wheels[i]; var wp: Vector3 = c.global_transform * Vector3(w.pos.x, 0, w.pos.z)
			_skid(Vector3(wp.x, 0.045, wp.z), c.heading())
		_emit("smoke", c.global_transform * Vector3(0, 0.3, c.S.L * 0.5), 2)
		followers_add(dt * 4.0 * (abs(c.speed) / 20.0), "drift")
	if c.airtime > 0.0: stunt.air = stunt.get("air", 0.0) + dt
	elif stunt.get("air", 0.0) > 0.0:
		var air: float = stunt.air; stunt.air = 0.0
		if air > 1.1:
			var bonus = int(air * 120)
			add_money(bonus); hud.center("STUNT", "%.1fs airtime  +$%d" % [air, bonus], Color(1, 0.8, 0.25), 1.6); followers_add(air * 60.0, "air")
	if W.in_water(c.global_position.x, c.global_position.z) and c.global_position.y < 0.6:
		c.damage(200)
	var road = W.road_name_at(c.global_position)
	hud.set_speed(abs(c.speed) * 2.237, road)

func add_money(n: int) -> void: P.money = max(0, P.money + n); hud.money_pop(n)

func followers_add(n: float, _why = "") -> void:
	if mis.active and mis.active.get("followers_goal", 0) > 0: followers += int(ceil(n))

func on_car_impact(c, dv: float) -> void:
	var dmg = (dv - 7.0) * 3.2
	c.damage(dmg)
	if dv > 9.0: au.sfx("crash", c.global_position, clampf((dv - 9.0) * 1.2 - 8.0, -14.0, 4.0))
	_emit("sparks", c.global_position + Vector3(0, 0.6, 0), int(clampf(dv, 4, 24)))
	if c == P.car:
		shake = max(shake, clampf(dv / 30.0, 0.1, 0.8))
		if dv > 14.0: hurt_player((dv - 14.0) * 1.5)
		ai.player_car_hit(c, dv)

func on_car_wrecked(c) -> void:
	_emit("fire", c.global_position + Vector3(0, 1.0, 0), 1)
	var t = get_tree().create_timer(5.0)
	t.timeout.connect(func(): if is_instance_valid(c) and c.is_inside_tree(): explode(c.global_position + Vector3(0, 0.6, 0), c))

func explode(p: Vector3, src = null) -> void:
	au.sfx("explosion", p, 6.0)
	_emit("explosion", p, 1)
	shake = max(shake, clampf(1.6 - ppos().distance_to(p) / 40.0, 0.0, 1.2))
	for c in cars:
		var d: float = c.global_position.distance_to(p)
		if d < 14.0:
			c.apply_central_impulse(((c.global_position - p).normalized() + Vector3(0, 1.4, 0)) * c.mass * (14.0 - d) * 0.9)
			c.apply_torque_impulse(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * c.mass * 2.0)
			if c != src: c.damage(max(0.0, 90.0 - d * 6.0))
	ai.explosion(p)
	if src and src == P.car: hurt_player(999.0)
	elif ppos().distance_to(p) < 9.0: hurt_player(80.0 - ppos().distance_to(p) * 7.0)

func hurt_player(n: float) -> void:
	if mode != "play" or n <= 0.0 or god: return
	if P.armor > 0.0:
		var a: float = min(P.armor, n * 0.7); P.armor -= a; n -= a
	P.hp -= n; hud.flash(Color(1, 0, 0), clampf(n / 40.0, 0.15, 0.6))
	if P.hp <= 0.0: wasted()

func wasted() -> void:
	if mode != "play": return
	mode = "dead"; death_t = 5.0; Engine.time_scale = 0.35
	hud.center("WASTED", "", Color(0.85, 0.1, 0.1), 4.5, true)
	if mis.active: mis.fail("You died.")
	au.set_radio(false)

func busted() -> void:
	if mode != "play": return
	mode = "dead"; death_t = 4.0; Engine.time_scale = 0.5
	hud.center("BUSTED", "", Color(0.35, 0.6, 1.0), 3.5, true)
	if mis.active: mis.fail("You got busted.")
	au.set_radio(false)

func _respawn() -> void:
	var was_bust = wanted > 0 and P.hp > 0.0
	Engine.time_scale = 1.0
	set_wanted(0)
	ai.clear_cops()
	var at = spot("police") if was_bust else spot("hospital")
	if P.car:
		P.car.driver = null; P.car.remove_headlights(); P.car = null
	body.process_mode = Node.PROCESS_MODE_INHERIT
	body.global_position = at + Vector3(0, 0.3, 0); body.velocity = Vector3.ZERO; body.reset_physics_interpolation(); P.h.reset_physics_interpolation()
	P.h.hide_model(false); P.h.down_t = 0.0
	P.hp = 100.0; P.armor = 0.0
	var fee = min(P.money, 100 + P.money / 20)
	P.money -= fee
	hud.center("", "%s  -$%d" % ["Gainesville Police Dept." if was_bust else "UF Health Shands Hospital", fee], Color(1, 1, 1), 3.0)
	hud.show_speed(false)
	mode = "play"; cam_yaw = P.h.yaw + PI

# ------------------------------------------------------------------ special abilities
func special() -> void:
	var m: float = P.meter[P.who]
	if m < 35.0: hud.help("Special ability is still charging.", 1.5); return
	if P.who == "glenn":
		P.meter.glenn = 0.0; focus_t = 5.0; Engine.time_scale = 0.38
		hud.feed("time literally slowed down?? @glenn explain", "laith"); au.sfx("whoosh", null, 0.0, 0.5)
	else:
		P.meter.laith = 0.0; var p = ppos()
		au.sfx("explosion", p, 2.0, 1.6); shake = 0.8; hud.flash(Color(1, 0.12, 0.2), 0.45)
		_emit("shock", p + Vector3(0, 0.5, 0), 1)
		for c in cars:
			if c == P.car: continue
			var d: float = c.global_position.distance_to(p)
			if d < 28.0:
				c.apply_central_impulse(((c.global_position - p).normalized() * 1.0 + Vector3(0, 0.9, 0)) * c.mass * (28.0 - d) * 0.55)
				c.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * c.mass * 1.5)
		ai.shockwave(p)
		hud.feed("WHO PLAYED THAT BASS?? my windows are gone", "bodiddley_bob")

# ------------------------------------------------------------------ camera
var _bob = 0.0
var low_secs = 0
var first_person = false
func fp_active() -> bool:
	return P.car == null and (first_person or (br != null and br.active and not br_third))
var br_third = false
var car_cam_dist = 7.0
# ------------------------------------------------------------ arcade stunts: air time, drifts, near misses pay out
var _air = 0.0
var _drift_s = 0.0
var _drift_t = 0.0
var _near_cd = 0.0
func _stunts(dt: float) -> void:
	var c = P.car
	if c.grounded == 0 and c.speed > 6.0: _air += dt
	elif _air > 0.0:
		if _air > 0.7:
			var pay = int(_air * _air * 60.0) + 20
			hud.stunt("AIR TIME  %.1fs   +$%d" % [_air, pay], Color(0.4, 0.9, 1.0)); add_money(pay)
		_air = 0.0
	var spd = abs(c.speed)
	var lat = abs(c.linear_velocity.dot(c.global_transform.basis.x))
	if c.grounded >= 3 and spd > 9.0 and lat > 3.2:
		_drift_s += dt * lat * 12.0; _drift_t = 0.6
		if int(_drift_s) % 40 < 3: hud.stunt("DRIFT  %d" % int(_drift_s), Color(1.0, 0.75, 0.2))
	elif _drift_t > 0.0:
		_drift_t -= dt
		if _drift_t <= 0.0:
			if _drift_s > 60.0:
				var pay = int(_drift_s * 0.6)
				hud.stunt("DRIFT  %d   +$%d" % [int(_drift_s), pay], Color(1.0, 0.75, 0.2)); add_money(pay)
			_drift_s = 0.0
	_near_cd -= dt
	if spd > 18.0 and _near_cd <= 0.0:
		for o in cars:
			if o == c or o.wrecked: continue
			var d = o.global_position.distance_to(c.global_position)
			if d < 3.3 and d > 1.6 and (o.linear_velocity - c.linear_velocity).length() > 14.0:
				hud.stunt("NEAR MISS   +$25", Color(0.6, 1.0, 0.5)); add_money(25); _near_cd = 1.2; break

func _update_camera(dt: float) -> void:
	mouse_idle += dt
	if Input.is_action_just_pressed("camera"):
		if br and br.active: br_third = not br_third
		else: first_person = not first_person
	for who in CH: CH[who].h.fp_hide = false
	if fp_active() and mode != "dead":
		# first person: eyes at head height, body hidden, slight head bob from movement
		var hp = body.get_global_transform_interpolated().origin + Vector3(0, 1.62 * P.h.scale.y, 0)
		_bob += dt * clampf(foot_speed, 0.0, 8.0) * 1.7
		hp.y += sin(_bob * 2.0) * 0.03 * clampf(foot_speed / 4.0, 0.0, 1.0)
		cam.global_position = hp
		var fwd3 = Vector3(-sin(cam_yaw) * cos(cam_pitch), -sin(cam_pitch), -cos(cam_yaw) * cos(cam_pitch))
		cam.look_at(hp + fwd3)
		cam.fov = lerpf(cam.fov, 50.0 if aiming else 72.0, dt * 8.0)
		P.h.fp_hide = true
		if shake > 0.0:
			cam.rotation += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.03
			shake = max(0.0, shake - dt * 1.6)
		return
	var target: Vector3; var dist: float; var height: float
	if P.car:
		var c = P.car
		var ct: Transform3D = c.get_global_transform_interpolated()
		target = ct.origin + Vector3(0, 1.3 + c.S.h * 0.35, 0)
		var spd: float = abs(c.speed)
		car_cam_dist = lerpf(car_cam_dist, 6.2 + c.S.len * 0.35 + clampf(spd, 0.0, 50.0) * 0.04, clampf(dt * 2.0, 0.0, 1.0))
		dist = car_cam_dist
		if mouse_idle > 1.0:
			# always settle BEHIND the car (also when reversing — no flipping around)
			var cf: Vector3 = -ct.basis.z; cf.y = 0
			if cf.length() > 0.1:
				cf = cf.normalized()
				var want = atan2(-cf.x, -cf.z)
				cam_yaw = lerp_angle(cam_yaw, want, clampf(dt * (2.2 + clampf(spd / 20.0, 0.0, 1.5)), 0.0, 1.0))
			cam_pitch = lerpf(cam_pitch, 0.17, dt * 1.5)
		if Input.is_action_pressed("look_back"):
			var bf: Vector3 = -ct.basis.z; cam_yaw = atan2(bf.x, bf.z)
		cam.fov = lerpf(cam.fov, 62.0 + clampf(spd - 12.0, 0.0, 40.0) * 0.35, dt * 2.0)
	else:
		target = body.get_global_transform_interpolated().origin + Vector3(0, 1.55, 0)
		dist = 3.6 if not Input.is_action_pressed("sprint") else 4.0
		if aiming: dist = 2.0
		if mouse_idle > 2.5 and foot_speed > 2.0 and not aiming:
			cam_yaw = lerp_angle(cam_yaw, P.h.yaw + PI, dt * 1.2)
		cam.fov = lerpf(cam.fov, 48.0 if aiming else 60.0, dt * 8.0)
	var off = Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch)) * dist
	var shoulder = Vector3(cos(cam_yaw), 0, -sin(cam_yaw)) * (0.0 if P.car else (0.75 if aiming else 0.55))
	var want = target + off + shoulder
	# collision pull-in
	var q = PhysicsRayQueryParameters3D.create(target, want)
	var ex = [body.get_rid()]
	if P.car: ex.append(P.car.get_rid())
	q.exclude = ex
	var hit = get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty(): want = hit.position + (target - want).normalized() * 0.35
	want.y = max(want.y, target.y - 1.1)
	if P.car:
		# rigidly attached to the (interpolated) car — smoothing comes from yaw/dist, so no lag-wobble at speed
		if not hit.is_empty(): car_cam_dist = min(car_cam_dist, target.distance_to(want) + 0.5)
		cam.global_position = want
		var lf: Vector3 = Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
		cam.look_at(target + lf * 2.0 + Vector3(0, -0.2, 0))
	else:
		var k = clampf(dt * 18.0, 0.0, 1.0)
		cam.global_position = cam.global_position.lerp(want, k) if cam.global_position.distance_to(want) < 30.0 else want
		cam.look_at(target + shoulder * 0.9)
	if shake > 0.0:
		cam.rotation += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.03
		shake = max(0.0, shake - dt * 1.6)

# ------------------------------------------------------------------ wanted / crime
func set_wanted(n: int, why = "") -> void:
	n = clampi(n, 0, 5)
	if (br and br.active) or (pz and pz.mode != ""): n = 0   # no police in other dimensions
	if n == wanted: return
	if n > wanted and why != "": hud.feed(["someone just %s on %s lmaooo", "GPD everywhere. %s?? on %s", "bro really %s on %s"][randi() % 3] % [why, W.road_name_at(ppos()) if W.road_name_at(ppos()) != "" else "campus"], ["gatorgirl22", "swampkid", "uf_alum99", "midtownmike"][randi() % 4])
	if n == 0 and wanted > 0: hud.center("", "You lost the cops.", Color(1, 1, 1), 2.0)
	wanted = n; evade_t = 0.0; last_seen = ppos()

func _crime_tick(dt: float) -> void:
	if wanted == 0: return
	seen = ai.cop_sees(ppos())
	if seen: last_seen = ppos(); evade_t = 0.0
	else:
		var r = 60.0 + wanted * 30.0
		if ppos().distance_to(last_seen) > r * 0.5 or true: evade_t += dt
		if evade_t > 7.0 + wanted * 3.0: set_wanted(0)
	# busted check
	var close: float = ai.nearest_cop_dist(ppos())
	var slow: bool = (P.car == null) or abs(P.car.speed) < 1.2
	if close < (2.0 if P.car == null else 7.0) and slow: bust_t += dt
	else: bust_t = max(0.0, bust_t - dt * 2.0)
	if bust_t > (2.2 if P.car == null else 3.5): bust_t = 0.0; busted()

func search_radius() -> float: return 60.0 + wanted * 30.0

# ------------------------------------------------------------------ GPS
func _update_gps() -> void:
	var dest = mis.gps_target()
	if dest == null and waypoint != null: dest = waypoint
	if dest == null: gps_path = []; return
	if waypoint != null and ppos().distance_to(waypoint) < 15.0 and dest == waypoint: waypoint = null; gps_path = []; return
	var a: int = W.nearest_node(ppos()); var b: int = W.nearest_node(dest)
	var path: Array = W.graph_path(a, b)
	var pts = [ppos()]
	for n in path: pts.append(W.node_pos(n))
	pts.append(dest); gps_path = pts

# ------------------------------------------------------------------ effects
func _make_fx() -> void:
	# skid marks ring buffer
	skid_mm = MultiMesh.new(); skid_mm.transform_format = MultiMesh.TRANSFORM_3D
	var qm = QuadMesh.new(); qm.size = Vector2(0.24, 0.6); qm.orientation = PlaneMesh.FACE_Y
	var sm = StandardMaterial3D.new(); sm.albedo_color = Color(0.02, 0.02, 0.02, 0.55); sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.roughness = 0.9
	qm.material = sm; skid_mm.mesh = qm; skid_mm.instance_count = 1500; skid_mm.visible_instance_count = 0
	var mmi = MultiMeshInstance3D.new(); mmi.multimesh = skid_mm; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; fx_root.add_child(mmi)
	particles.smoke = _particles(Color(0.85, 0.85, 0.85, 0.35), 0.9, 2.4, Vector3(0, 1.2, 0), 1.6, 60, 3.0)
	particles.sparks = _particles(Color(1.0, 0.7, 0.2, 1.0), 0.06, 0.5, Vector3(0, 3, 0), 7.0, 80, 0.0, true)
	particles.fire = _particles(Color(1.0, 0.45, 0.1, 0.8), 1.0, 1.2, Vector3(0, 3, 0), 1.0, 40, 0.0, true)
	particles.explosion = _particles(Color(1.0, 0.55, 0.15, 0.9), 2.6, 1.3, Vector3(0, 4, 0), 9.0, 60, 0.0, true)
	particles.boom_smoke = _particles(Color(0.15, 0.14, 0.13, 0.7), 3.5, 5.0, Vector3(0, 3, 0), 4.0, 50, 1.0)
	particles.blood = _particles(Color(0.55, 0.02, 0.02, 0.9), 0.08, 0.5, Vector3(0, -9, 0), 3.0, 60, 0.0)
	particles.shock = _particles(Color(1.0, 0.2, 0.35, 0.8), 1.4, 0.8, Vector3(0, 0.5, 0), 22.0, 120, 0.0, true)

func _particles(col: Color, size: float, life: float, grav: Vector3, vel: float, amount: int, grow: float, glow = false) -> GPUParticles3D:
	var p = GPUParticles3D.new(); p.amount = amount; p.lifetime = life; p.one_shot = false; p.emitting = false; p.explosiveness = 0.0
	var pm = ParticleProcessMaterial.new(); pm.direction = Vector3(0, 1, 0); pm.spread = 70.0; pm.initial_velocity_min = vel * 0.4; pm.initial_velocity_max = vel
	pm.gravity = grav; pm.damping_min = 1.0; pm.damping_max = 2.0; pm.scale_min = 0.6; pm.scale_max = 1.2
	var curve = Curve.new(); curve.add_point(Vector2(0, 0.4)); curve.add_point(Vector2(1, 1.0 + grow)); var ct = CurveTexture.new(); ct.curve = curve; pm.scale_curve = ct
	var grad = Gradient.new(); grad.set_color(0, col); grad.set_color(1, Color(col.r, col.g, col.b, 0.0)); var gt2 = GradientTexture1D.new(); gt2.gradient = grad; pm.color_ramp = gt2
	p.process_material = pm
	var qm = QuadMesh.new(); qm.size = Vector2(size, size)
	var m = StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.vertex_color_use_as_albedo = true; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if glow else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	var img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d = Vector2(x - 31.5, y - 31.5).length() / 32.0; img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 1.5))
	m.albedo_texture = ImageTexture.create_from_image(img)
	if glow: m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = 3.0
	qm.material = m; p.draw_pass_1 = qm
	p.local_coords = false; p.visibility_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 60, 80))
	fx_root.add_child(p); return p

func _emit(kind: String, at: Vector3, n: int) -> void:
	var p: GPUParticles3D = particles.get(kind)
	if p == null: return
	var xf = Transform3D(Basis(), at)
	var flags = GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY
	var count = n
	if kind == "explosion": count = 50; _emit("boom_smoke", at, 30); _flash_light(at, Color(1, 0.6, 0.2), 30.0, 0.6)
	elif kind == "shock": count = 120; _flash_light(at, Color(1, 0.2, 0.35), 25.0, 0.5)
	elif kind == "fire": count = 30
	var pm: ParticleProcessMaterial = p.process_material
	for i in count:
		var v = Vector3(randf_range(-1, 1), randf_range(0.2, 1.0), randf_range(-1, 1)).normalized() * randf_range(pm.initial_velocity_min, pm.initial_velocity_max)
		if kind == "shock": v.y = 0.2
		p.emit_particle(xf, v, Color.WHITE, Color.WHITE, flags)

func _flash_light(at: Vector3, col: Color, rng_: float, dur: float) -> void:
	var l = OmniLight3D.new(); l.light_color = col; l.light_energy = 12.0; l.omni_range = rng_; fx_root.add_child(l); l.global_position = at + Vector3(0, 1, 0)
	var tw = create_tween(); tw.tween_property(l, "light_energy", 0.0, dur); tw.tween_callback(l.queue_free)

func _skid(p: Vector3, yaw: float) -> void:
	skid_mm.set_instance_transform(skid_i, Transform3D(Basis(Vector3.UP, yaw), p))
	skid_i = (skid_i + 1) % skid_mm.instance_count
	skid_mm.visible_instance_count = max(skid_mm.visible_instance_count, skid_i)
	if skid_mm.visible_instance_count < skid_mm.instance_count and skid_i == 0: skid_mm.visible_instance_count = skid_mm.instance_count

# ------------------------------------------------------------------ graffiti tags / cash pickups
func _build_pickups() -> void:
	var tags: Array = W.D.tags
	for i in tags.size():
		if save.tags.has(i): continue
		pickups.append(_make_pickup("tag", Vector3(float(tags[i][0]), 0, float(tags[i][1])), i))

func _make_pickup(kind: String, p: Vector3, val) -> Dictionary:
	var n = Node3D.new(); add_child(n); n.global_position = p + Vector3(0, 1, 0)
	var mi = MeshInstance3D.new(); var m = StandardMaterial3D.new(); m.emission_enabled = true; m.emission_energy_multiplier = 2.5
	if kind == "tag":
		var cm = CylinderMesh.new(); cm.top_radius = 0.18; cm.bottom_radius = 0.18; cm.height = 0.7; mi.mesh = cm
		m.albedo_color = Color(0.9, 0.2, 1.0); m.emission = Color(0.9, 0.2, 1.0)
	elif kind == "ammo" or kind == "armor":
		var bm = BoxMesh.new(); bm.size = Vector3(0.5, 0.35, 0.35); mi.mesh = bm; m.albedo_color = Color(0.9, 0.6, 0.15) if kind == "ammo" else Color(0.3, 0.5, 1.0); m.emission = m.albedo_color
	else:
		var bm = BoxMesh.new(); bm.size = Vector3(0.5, 0.3, 0.3); mi.mesh = bm; m.albedo_color = Color(0.3, 0.9, 0.3); m.emission = Color(0.2, 1.0, 0.3)
	mi.material_override = m; n.add_child(mi)
	var l = OmniLight3D.new(); l.light_color = m.albedo_color; l.light_energy = 1.5; l.omni_range = 5.0; n.add_child(l)
	return {"n": n, "kind": kind, "p": p, "val": val, "t": randf() * 6.0}

func drop_cash(p: Vector3) -> void: pickups.append(_make_pickup("cash", p, randi_range(20, 120)))
func drop_pickup(kind: String, p: Vector3) -> void: pickups.append(_make_pickup(kind, p, 0))

func _pickups_tick(dt: float) -> void:
	var pp = ppos()
	for i in range(pickups.size() - 1, -1, -1):
		var k = pickups[i]; k.t += dt
		k.n.rotation.y += dt * 2.0; k.n.global_position.y = 1.0 + sin(k.t * 2.0) * 0.2
		if Vector2(k.p.x - pp.x, k.p.z - pp.z).length() < (2.2 if k.kind == "tag" else 1.6):
			if k.kind == "tag":
				save.tags.append(k.val); add_money(250); au.sfx("pickup", pp)
				hud.center("GRAFFITI TAG", "%d / 10 tagged  +$250" % save.tags.size(), Color(0.9, 0.3, 1.0), 2.0)
				hud.feed("someone tagged GLENN WAS HERE at %s 💀" % W.district_at(pp).capitalize(), "gnv_art_scene")
				write_save()
			elif k.kind == "ammo":
				var w = "rifle" if randf() < 0.5 else "pistol"
				P.ammo[w] += 30 if w == "rifle" else 24; au.sfx("pickup", pp, -6.0); hud.help("+ %s ammo" % w, 1.2)
			elif k.kind == "armor":
				P.armor = 100.0; au.sfx("pickup", pp, -6.0); hud.help("+ body armor", 1.2)
			else:
				add_money(int(k.val)); au.sfx("pickup", pp, -6.0)
			k.n.queue_free(); pickups.remove_at(i)
