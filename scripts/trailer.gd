extends Node
## Cinematic trailer director. Run with Movie Maker:  godot --write-movie out.avi --fixed-fps 24 -- --trailer

var M   # main
var g
var cam: Camera3D
var T = 0.0
var shot = -1
var st = {}
var ui: CanvasLayer
var big: Label
var small: Label
var fade: ColorRect
var SHOTS = []
const FPS = 24.0

func run(main) -> void:
	M = main; g = main.game; cam = g.cam
	g.cinematic = true; g.mode = "title"
	M.hud.visible = false
	M.hud.show_title(false)
	M.envc.sky.minutes_per_day = 100000.0
	if OS.get_environment("TQ") != "": M.envc.apply_quality(int(OS.get_environment("TQ")))
	get_viewport().scaling_3d_scale = 1.0
	ui = CanvasLayer.new(); ui.layer = 20; add_child(ui)
	for top in [true, false]:
		var r = ColorRect.new(); r.color = Color.BLACK; r.anchor_right = 1.0
		if top: r.anchor_bottom = 0.0; r.offset_bottom = 88
		else: r.anchor_top = 1.0; r.anchor_bottom = 1.0; r.offset_top = -88
		ui.add_child(r)
	fade = ColorRect.new(); fade.color = Color(0, 0, 0, 1); fade.set_anchors_preset(Control.PRESET_FULL_RECT); ui.add_child(fade)
	big = _lbl(120); small = _lbl(44)
	big.anchor_top = 0.38; small.anchor_top = 0.56
	SHOTS = [
		[0.0, "aerial_dawn"], [5.0, "univ_ave"], [9.0, "swamp"], [12.5, "glenn"], [16.5, "laith"], [20.5, "chase_cam"],
		[26.0, "drift"], [30.0, "police"], [35.0, "shock"], [38.0, "boom"], [41.5, "guns"], [46.0, "backrooms"], [48.6, "br_ocean"], [50.0, "br_doors"], [51.4, "br_sky"],
		[53.0, "pz_atrium"], [56.5, "pz_hall"], [59.3, "pz_scare"], [60.6, "boss"], [63.5, "title"], [72.0, "end"]]
	if OS.get_environment("TSTART") != "": T = float(OS.get_environment("TSTART")) - 1.0 / FPS
	set_process(true)

func _lbl(size: int) -> Label:
	var l = Label.new(); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.anchor_right = 1.0
	l.add_theme_font_size_override("font_size", size); l.add_theme_font_override("font", M.hud.font_bold)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9)); l.add_theme_constant_override("outline_size", size / 7)
	l.modulate.a = 0.0; ui.add_child(l); return l

func _card(b: String, s: String, col := Color(1, 1, 1)) -> void:
	big.text = b; small.text = s; big.add_theme_color_override("font_color", col)

func _process(_dt: float) -> void:
	var dt = 1.0 / FPS
	T += dt
	if OS.get_environment("TSTOP") != "" and T >= float(OS.get_environment("TSTOP")) - 0.0001: get_tree().quit(); return
	var idx = 0
	for i in SHOTS.size():
		if T >= SHOTS[i][0]: idx = i
	if idx != shot:
		shot = idx; st = {"t0": SHOTS[idx][0], "dur": (SHOTS[idx + 1][0] - SHOTS[idx][0]) if idx + 1 < SHOTS.size() else 1.0}
		big.modulate.a = 0.0; small.modulate.a = 0.0
		call("_setup_" + SHOTS[idx][1])
	var lt = T - st.t0; var u = clampf(lt / st.dur, 0.0, 1.0)
	call("_shot_" + SHOTS[idx][1], lt, u, dt)
	# cut fades
	var edge = min(lt, st.dur - lt)
	if not st.get("nofade", false): fade.color.a = clampf(1.0 - edge / 0.25, 0.0, 1.0) * 0.9
	for who in g.CH: g.CH[who].h.tick(dt, cam.global_position)
	for c in g.cars:
		if c.has_meta("drv") and is_instance_valid(c.get_meta("drv")): c.get_meta("drv").tick(dt, cam.global_position)

func _look(from: Vector3, to: Vector3) -> void:
	cam.global_position = from; cam.look_at(to + Vector3(0.001, 0, 0.001))

func _ease(u: float) -> float: return u * u * (3.0 - 2.0 * u)

func _text_in(lt: float, a: float, b: float) -> float: return clampf(min((lt - a) / 0.5, (b - lt) / 0.5), 0.0, 1.0)

func _clear_cars() -> void:
	for c in g.cars.duplicate(): g.remove_car(c)

func _hour(h: float) -> void: M.envc.sky.current_time = h

func _car(type: String, pos: Vector3, yaw: float, col = null):
	var c = g.spawn_car(type, pos, yaw, col); c.driver = null; c.npc = false; c.ai = null; c.add_headlights(); c.set_night(M.envc.night_amount())
	M.ai.add_driver(c)
	return c

# ------------------------------------------------------------------ helpers for the real-map city
func _sp(n: String) -> Vector3: return Vector3(float(M.world.spot[n][0]), 0, float(M.world.spot[n][1]))
func _road(lat: float, lon: float, name_sub = "") -> Vector3:
	if name_sub == "": return M.world.road_at(lat, lon)
	var W = M.world; var p = W.ll(lat, lon); var best = p; var bd = 1e9
	for ei in W.edges_near(p, 250.0):
		var e = W.edges[ei]
		if not (name_sub in str(W.roads[int(e.road)].name)): continue
		var A = W.node_pos(int(e.a)); var d = W.edge_dir(e); var tt = clampf((p - A).dot(d), 0.0, float(e.len)); var q = A + d * tt
		if q.distance_to(p) < bd: bd = q.distance_to(p); best = q
	return best

# ------------------------------------------------------------------ shots
func _setup_aerial_dawn() -> void: _hour(7.1); st.nofade = true
func _shot_aerial_dawn(lt, u, dt) -> void:
	var k = _ease(u); var tw = _sp("tower")
	_look(tw + Vector3(220, 210, 420).lerp(Vector3(70, 70, 140), k), tw + Vector3(0, 40, 0))
	fade.color.a = clampf(1.0 - lt / 1.5, 0.0, 1.0) if lt < 4.6 else clampf((lt - 4.6) / 0.4, 0.0, 1.0)
	_card("", "GAINESVILLE, FLORIDA"); small.modulate.a = _text_in(lt, 1.2, 4.4)

func _setup_univ_ave() -> void:
	_hour(8.3); st.a = _road(29.6519, -82.3460, "University Avenue"); st.b = _road(29.6519, -82.3330, "University Avenue"); st.d = (st.b - st.a).normalized()
func _shot_univ_ave(lt, u, dt) -> void:
	var side = Vector3(-st.d.z, 0, st.d.x)
	var p = st.a + st.d * (lt * 11.0) + side * 2.0
	_look(p + Vector3(0, 1.4, 0), p + st.d * 50.0 + Vector3(0, 2.5, 0))

func _setup_swamp() -> void: _hour(9.5)
func _shot_swamp(lt, u, dt) -> void:
	var a = 0.6 + u * 1.1; var c = _sp("swamp")
	_look(c + Vector3(sin(a) * 160, 60 - u * 15, cos(a) * 190), c + Vector3(0, 5, 0))
	_card("", "HOME OF THE GATORS"); small.modulate.a = _text_in(lt, 0.4, 3.2)

func _setup_glenn() -> void:
	_hour(16.6)
	var p = M.world.sidewalk(_sp("glennHome")); var ne = M.world.nearest_edge(p, true); st.d = M.world.edge_dir(M.world.edges[ne.e])
	var h = g.CH.glenn.h; g.CH.glenn.pos = p; h.hide_model(false); h.global_position = p; h.yaw = atan2(st.d.x, st.d.z); h.set_weapon("fists")
func _shot_glenn(lt, u, dt) -> void:
	var h = g.CH.glenn.h; h.speed = 1.45; h.global_position += st.d * 1.45 * dt; h.yaw = atan2(st.d.x, st.d.z)
	var p = h.global_position; var side = Vector3(-st.d.z, 0, st.d.x)
	_look(p + st.d * (1.55 - u * 0.25) + side * (0.35 - u * 0.7) + Vector3(0, 1.72, 0), p + Vector3(0, 1.68, 0))
	_card("GLENN", "back in the Ville", Color(0.45, 1, 0.4)); big.modulate.a = _text_in(lt, 1.0, 3.8); small.modulate.a = big.modulate.a
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; small.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; big.offset_left = 90; small.offset_left = 96

func _setup_laith() -> void:
	_hour(17.1)
	g.CH.glenn.h.hide_model(true)
	var h = g.CH.laith.h; h.hide_model(false); h.global_position = _sp("plaza") + Vector3(4, 0.14, 12); h.yaw = PI
func _shot_laith(lt, u, dt) -> void:
	var h = g.CH.laith.h; h.speed = 0.0
	if lt > 1.2 and lt < 1.3: h.do_gesture("agree", 2.0)
	var p = h.global_position
	var a = PI + 0.5 - u * 0.9
	_look(p + Vector3(sin(a) * 1.45, 1.74, cos(a) * 1.45), p + Vector3(0, 1.7, 0))
	_card("LAITH", "zero impulse control", Color(1, 0.4, 0.45)); big.modulate.a = _text_in(lt, 0.8, 3.8); small.modulate.a = big.modulate.a
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; small.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; big.offset_right = -90; small.offset_right = -96; big.offset_left = 0; small.offset_left = 0

func _lane(a: Vector3, b: Vector3) -> Dictionary:
	var d = (b - a).normalized(); return {"a": a + Vector3(-d.z, 0, d.x) * 2.0, "d": d}

func _setup_chase_cam() -> void:
	_hour(18.05); g.CH.laith.h.hide_model(true)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; big.offset_right = 0; small.offset_right = 0
	var L = _lane(_road(29.6505, -82.3389, "13th Street"), _road(29.6380, -82.3389, "13th Street")); st.L = L
	st.car = _car("sports", L.a, atan2(L.d.x, L.d.z), Color(0.75, 0.03, 0.04)); st.car.linear_velocity = L.d * 30.0
func _shot_chase_cam(lt, u, dt) -> void:
	var c = st.car; var L = st.L
	var along = (c.global_position - L.a).dot(L.d)
	M.ai._pursue(c, L.a + L.d * (along + 40.0), 70.0, dt)
	var p = c.global_position; var side = Vector3(-L.d.z, 0, L.d.x)
	if lt < 2.7: _look(p - L.d * 4.8 - side * 2.6 + Vector3(0, 0.55, 0), p + L.d * 6.0 + Vector3(0, 0.7, 0))
	else: _look(p + L.d * (9.0 - (lt - 2.7) * 3.0) - side * (5.5 - (lt - 2.7) * 1.5) + Vector3(0, 1.0, 0), p + Vector3(0, 0.6, 0))

func _setup_drift() -> void:
	_clear_cars(); _hour(18.3)
	var L = _lane(_road(29.6519, -82.3300, "University Avenue"), _road(29.6519, -82.3260, "University Avenue")); st.L = L
	st.car = _car("sports", L.a, atan2(L.d.x, L.d.z), Color(0.75, 0.03, 0.04)); st.car.linear_velocity = L.d * 24.0
	st.cam = L.a + L.d * 48.0 + Vector3(-L.d.z, 0, L.d.x) * 4.5 + Vector3(0, 1.1, 0)
func _shot_drift(lt, u, dt) -> void:
	var c = st.car
	c.throttle = 1.0
	if lt > 0.9 and lt < 2.3: c.handbrake = lt < 1.5; c.steer_in = 1.0
	else: c.handbrake = false; c.steer_in = 0.0 if lt < 0.9 else -0.3
	if c.slip_amount > 0.5:
		g._emit("smoke", c.global_transform * Vector3(0, 0.3, c.S.L * 0.5), 3)
		for i in [2, 3]:
			var w = c.wheels[i]; var wp = c.global_transform * Vector3(w.pos.x, 0, w.pos.z); g._skid(Vector3(wp.x, 0.045, wp.z), c.heading())
	_look(st.cam, c.global_position + Vector3(0, 0.6, 0))

func _setup_police() -> void:
	_clear_cars(); _hour(21.6)
	var L = _lane(_road(29.6519, -82.3420, "University Avenue"), _road(29.6519, -82.3300, "University Avenue")); st.L = L
	st.car = _car("sports", L.a + L.d * 18.0, atan2(L.d.x, L.d.z), Color(0.05, 0.05, 0.06)); st.car.linear_velocity = L.d * 32.0
	st.cops = []
	for i in 3:
		var side = Vector3(-L.d.z, 0, L.d.x)
		var c = _car("police", L.a + side * (i - 1) * 3.0 - L.d * (i * 9.0), atan2(L.d.x, L.d.z)); c.cop = true; c.siren_on = true; c.linear_velocity = L.d * 32.0
		st.cops.append(c)
func _shot_police(lt, u, dt) -> void:
	var c = st.car; var L = st.L; var side = Vector3(-L.d.z, 0, L.d.x)
	M.ai._pursue(c, c.global_position + L.d * 40.0, 62.0, dt)
	for k in st.cops.size(): M.ai._pursue(st.cops[k], c.global_position + side * (k - 1) * 3.0 - L.d * 6.0, 64.0, dt)
	var p = c.global_position
	if lt < 2.6: _look(p - L.d * (14.0 - lt * 3.0) + side * 2.5 + Vector3(0, 0.7, 0), p + L.d * 6.0 + Vector3(0, 0.8, 0))
	else: _look(p - L.d * (12.0 - (lt - 2.6) * 2.0) + side * 8.0 + Vector3(0, 1.2, 0), p + L.d * 4.0 + Vector3(0, 0.8, 0))

func _setup_shock() -> void:
	_clear_cars(); _hour(19.6)
	var c0 = _road(29.6519, -82.3330, "University Avenue")
	var h = g.CH.laith.h; h.hide_model(false); h.global_position = c0 + Vector3(0, 0.14, 0); h.yaw = 0.0
	st.cars = []
	for i in 5:
		var a = i * TAU / 5.0 + 0.4
		st.cars.append(_car(["sedan", "suv", "police", "hatch", "taxi"][i], c0 + Vector3(sin(a) * 9.0, 0, cos(a) * 9.0), a + PI / 2))
	st.done = false
func _shot_shock(lt, u, dt) -> void:
	var p = g.CH.laith.h.global_position
	if lt > 1.0 and not st.done:
		st.done = true; g.CH.laith.h.do_punch(2)
		g._emit("shock", p + Vector3(0, 0.5, 0), 1); g.shake = 0.8
		for c in st.cars:
			var d = c.global_position.distance_to(p)
			c.apply_central_impulse(((c.global_position - p).normalized() + Vector3(0, 0.9, 0)) * c.mass * (28.0 - d) * 0.55)
			c.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * c.mass * 1.5)
	_look(p + Vector3(13 - u * 3.0, 2.2 + u * 2.0, 13 - u * 2.0), p + Vector3(0, 1.2, 0))
	if lt > 1.0 and lt < 1.25: fade.color = Color(1, 0.1, 0.2, 0.45)
	elif lt > 1.25: fade.color = Color(0, 0, 0, fade.color.a)

func _setup_boom() -> void:
	_clear_cars(); g.CH.laith.h.hide_model(true); _hour(19.9)
	var L = _lane(_road(29.6519, -82.3290, "University Avenue"), _road(29.6519, -82.3260, "University Avenue")); st.L = L
	st.car = _car("sedan", L.a + L.d * 10.0, atan2(L.d.x, L.d.z)); st.car2 = _car("pickup", L.a + L.d * 18.0, atan2(L.d.x, L.d.z)); st.done = false
func _shot_boom(lt, u, dt) -> void:
	var L = st.L; var side = Vector3(-L.d.z, 0, L.d.x)
	if lt > 0.8 and not st.done:
		st.done = true; g.explode(st.car.global_position + Vector3(0, 0.6, 0), null)
		st.car.damage(999)
	_look(L.a - L.d * (6.0 + u * 4.0) + side * 5.0 + Vector3(0, 1.6, 0), L.a + L.d * 12.0 + Vector3(0, 1.5, 0))

func _setup_guns() -> void:
	_clear_cars(); _hour(19.3)
	var L = _lane(_road(29.6519, -82.3370, "University Avenue"), _road(29.6519, -82.3350, "University Avenue")); st.L = L
	var side = Vector3(-L.d.z, 0, L.d.x)
	var h = g.CH.glenn.h; h.hide_model(false); h.global_position = L.a + side * 4.5 + Vector3(0, 0.16, 0); h.yaw = atan2(L.d.x, L.d.z); h.set_weapon("pistol"); h.aim = true
	st.cop = _car("police", L.a + L.d * 20.0, atan2(-L.d.x, -L.d.z)); st.cop.siren_on = true; st.n = 0.0
func _shot_guns(lt, u, dt) -> void:
	var h = g.CH.glenn.h; h.aim = true; h.aim_pitch = 0.05; h.speed = 0.0
	st.n -= dt
	if st.n <= 0.0 and lt > 0.6 and lt < 3.8:
		st.n = 0.33; h.fire()
		var mz = h.muzzle_pos(); var end = st.cop.global_position + Vector3(randf_range(-1.5, 1.5), randf_range(0.4, 1.4), randf_range(-1, 1))
		g._tracer(mz, end); g._flash_light(mz, Color(1, 0.75, 0.4), 6.0, 0.06); g._emit("sparks", end, 6); st.cop.damage(3)
	var p = h.global_position; var L = st.L; var side = Vector3(-L.d.z, 0, L.d.x)
	_look(p - L.d * (1.8 - u * 0.4) + side * 0.8 + Vector3(0, 1.75, 0), p + L.d * 8.0 + Vector3(0, 1.3, 0))

# --- the backrooms
func _br_level(n: int) -> void:
	if not g.br.active: g.br.enter(g.body.global_position, n)
	else: g.br.load_level(n)
	g.mode = "title"; g.hud.visible = false; g.br.hud_lbl.visible = false
func _br_cam(lt: float, from: Vector3, dir: Vector3, speed: float) -> void:
	g.br.tick(1.0 / FPS)
	var p = g.br.BASE + from + dir * lt * speed
	g.body.global_position = p - Vector3(0, 1.6, 0); g.body.velocity = Vector3.ZERO
	_look(p, p + dir * 4.0 + Vector3(0, -0.15, 0))

func _setup_backrooms() -> void:
	_clear_cars(); g.CH.glenn.h.hide_model(true); g.P.h.hide_model(true)
	_br_level(0)
func _shot_backrooms(lt, u, dt) -> void:
	_br_cam(lt, Vector3(2.0, 1.6, 2.0), Vector3(0.3, 0, 1).normalized(), 1.6)
	_card("THE BACKROOMS", "30 levels · noclip out of reality", Color(0.95, 0.9, 0.6)); big.modulate.a = _text_in(lt, 0.2, 2.4); small.modulate.a = big.modulate.a
func _setup_br_ocean() -> void: _br_level(7)
func _shot_br_ocean(lt, u, dt) -> void: _br_cam(lt, Vector3(4, 1.6, 4), Vector3(1, 0, 0.4).normalized(), 0.8)
func _setup_br_doors() -> void: _br_level(21)
func _shot_br_doors(lt, u, dt) -> void: _br_cam(lt, Vector3(16, 1.6, 20), Vector3(0, 0, 1), 2.2)
func _setup_br_sky() -> void: _br_level(30)
func _shot_br_sky(lt, u, dt) -> void: _br_cam(lt, Vector3(10, 4.0, 10), Vector3(1, 0, 1).normalized(), 2.5)

# --- the pizzaplex
func _setup_pz_atrium() -> void:
	if g.br.active: g.br.leave("escape")
	g.mode = "title"; g.hud.visible = false
	g.pz.enter(); g.pz._start_night(2); g.mode = "title"; g.hud.visible = false; g.pz.ui.visible = false; g.pz.amb.volume_db = -80; g.pz.mbox.stop()
	for b in g.pz.bots: b.n.visible = false
func _shot_pz_atrium(lt, u, dt) -> void:
	for d in g.pz.decor: d.tick(dt, cam.global_position)
	var a = -0.9 + u * 0.9
	_look(g.pz.PZ + Vector3(sin(a) * 15.0, 3.2 + u * 2.0, 4 - cos(a) * 15.0), g.pz.PZ + Vector3(0, 4.5, 6))
	_card("GLENN'S MEGA PIZZAPLEX", "five nights · free roam · they move when you don't look", Color(1, 0.4, 0.9)); big.modulate.a = _text_in(lt, 0.4, 3.2); small.modulate.a = big.modulate.a
func _ensure_pz() -> void:
	if g.pz.mode == "" or g.pz.bots.is_empty():
		_clear_cars(); g.CH.glenn.h.hide_model(true); g.CH.laith.h.hide_model(true)
		_setup_pz_atrium()
func _setup_pz_hall() -> void:
	_ensure_pz()
	var b = g.pz.bots[1] if g.pz.bots.size() > 1 else g.pz.bots[0]
	st.b = b; b.n.visible = true; b.n.position = Vector3(-31, 0, 9); b.n.yaw = PI; b.n.set_eyes(10.0)
	g.pz.flash_on = true
func _shot_pz_hall(lt, u, dt) -> void:
	var n = st.b.n; n.speed = 2.4 if lt > 0.6 else 0.0; n.position += Vector3(0, 0, -n.speed * dt); n.tick(dt, cam.global_position)
	var p = g.pz.PZ + Vector3(-31, 1.6, -3.5 + lt * 0.3)
	_look(p, g.pz.PZ + n.position + Vector3(0, 1.6, 0))
	g.pz.flash.global_transform = cam.global_transform.translated_local(Vector3(0.18, -0.15, 0)); g.pz.flash.light_energy = 5.0 * (0.2 if randf() < 0.06 else 1.0)
func _setup_pz_scare() -> void:
	_ensure_pz()
	st.nofade = true; g.pz.mode = "jumpscare"; g.pz.scare_bot = g.pz.bots[0]; g.pz.scare_t = 0.0; g.pz.bots[0].n.visible = true
func _shot_pz_scare(lt, u, dt) -> void:
	cam.global_position = g.pz.PZ + Vector3(0, 1.6, -6); cam.rotation = Vector3(0, PI, 0)
	g.pz._jumpscare(dt); g.hud.visible = false
	fade.color.a = 0.0 if lt < 1.15 else 1.0

func _setup_boss() -> void:
	_ensure_pz()
	g.pz.mode = "night"; g.pz._start_night(5); g.mode = "title"; g.hud.visible = false; g.pz.ui.visible = false
	g.pz.phase = 3; g.pz.boss.scale = Vector3.ONE * 3.6; g.pz.music.volume_db = -80
	g.body.global_position = g.pz.PZ + Vector3(0, 0.3, 4); g.pz.boss.position = Vector3(0, 0, 15)
	g.pz.atk_t = 0.3
	var h = g.P.h; h.hide_model(false); h.set_weapon("rifle")
func _shot_boss(lt, u, dt) -> void:
	g.pz.tick(dt)
	var h = g.P.h; h.global_position = g.body.global_position; h.aim = true; h.yaw = 0.0; h.tick(dt, cam.global_position)
	if fmod(lt, 0.12) < dt:
		h.fire(); var mz = h.muzzle_pos(); var end = g.pz.boss.global_position + Vector3(randf_range(-1, 1), randf_range(2, 6), 0)
		g._tracer(mz, end); g._emit("sparks", end, 5)
	var bp = g.pz.boss.global_position
	_look(g.body.global_position + Vector3(-2.2 + u * 1.5, 1.2, -3.0), bp + Vector3(0, 4.0, 0))
	_card("NIGHT 5", "LAITH-BOT · PHONK MODE", Color(1, 0.2, 0.35)); big.modulate.a = _text_in(lt, 0.2, 2.6); small.modulate.a = big.modulate.a

func _setup_title() -> void:
	if g.pz.mode != "": g.pz.leave(); g.mode = "title"; g.hud.visible = false
	g.P.h.hide_model(true)
	_hour(18.4)
func _shot_title(lt, u, dt) -> void:
	var tw = _sp("tower")
	_look(tw + Vector3(-30, 80 - u * 12, 300).lerp(Vector3(40, 60, 230), _ease(u)), tw + Vector3(300, 20, -200))
	_card("G-VILLE", "GLENN & LAITH  ·  GAINESVILLE, FL", Color(1, 0.55, 0.15))
	big.add_theme_font_size_override("font_size", 190)
	big.modulate.a = _text_in(lt, 1.0, 8.6); small.modulate.a = _text_in(lt, 1.8, 8.6)
	if lt > 5.5: small.text = "OUT NOW"

func _setup_end() -> void: st.nofade = true
func _shot_end(lt, u, dt) -> void:
	fade.color = Color(0, 0, 0, 1)
	if lt > 0.5: get_tree().quit()
