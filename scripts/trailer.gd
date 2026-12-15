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
		[26.0, "drift"], [30.0, "police"], [35.0, "shock"], [38.0, "boom"], [41.5, "guns"], [46.0, "backrooms"], [48.0, "boss"], [50.0, "title"], [59.0, "end"]]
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

func _look(from: Vector3, to: Vector3) -> void:
	cam.global_position = from; cam.look_at(to + Vector3(0.001, 0, 0.001))

func _ease(u: float) -> float: return u * u * (3.0 - 2.0 * u)

func _text_in(lt: float, a: float, b: float) -> float: return clampf(min((lt - a) / 0.5, (b - lt) / 0.5), 0.0, 1.0)

func _clear_cars() -> void:
	for c in g.cars.duplicate(): g.remove_car(c)

func _hour(h: float) -> void: M.envc.sky.current_time = h

func _car(type: String, pos: Vector3, yaw: float, col = null):
	var c = g.spawn_car(type, pos, yaw, col); c.driver = null; c.npc = false; c.ai = null; c.add_headlights(); c.set_night(M.envc.night_amount())
	return c

# ------------------------------------------------------------------ shots
func _setup_aerial_dawn() -> void: _hour(7.1); st.nofade = true
func _shot_aerial_dawn(lt, u, dt) -> void:
	var k = _ease(u)
	_look(Vector3(-120, 190, 380).lerp(Vector3(-270, 62, 200), k), Vector3(-330, 38, 110))
	fade.color.a = clampf(1.0 - lt / 1.5, 0.0, 1.0) if lt < 4.6 else clampf((lt - 4.6) / 0.4, 0.0, 1.0)
	_card("", "GAINESVILLE, FLORIDA"); small.modulate.a = _text_in(lt, 1.2, 4.4)

func _setup_univ_ave() -> void: _hour(8.3)
func _shot_univ_ave(lt, u, dt) -> void:
	_look(Vector3(-170 + lt * 9.0, 1.4, 9.0), Vector3(-120 + lt * 9.0, 2.5, 2.0))

func _setup_swamp() -> void: _hour(9.5)
func _shot_swamp(lt, u, dt) -> void:
	var a = 0.6 + u * 1.1
	_look(Vector3(-300 + sin(a) * 150, 55 - u * 15, -190 + cos(a) * 170), Vector3(-300, 5, -190))
	_card("", "HOME OF THE GATORS"); small.modulate.a = _text_in(lt, 0.4, 3.2)

func _setup_glenn() -> void:
	_hour(16.6)
	var h = g.CH.glenn.h; g.CH.glenn.pos = Vector3(250, 0.14, 22); h.hide_model(false); h.global_position = g.CH.glenn.pos; h.yaw = 0.0; h.set_weapon("fists")
func _shot_glenn(lt, u, dt) -> void:
	var h = g.CH.glenn.h; h.speed = 1.45; h.global_position += Vector3(0, 0, 1.45 * dt); h.yaw = 0.0
	var p = h.global_position
	_look(p + Vector3(0.35 - u * 0.7, 1.72, 1.55 - u * 0.25), p + Vector3(0, 1.68, 0))
	_card("GLENN", "back in the Ville", Color(0.45, 1, 0.4)); big.modulate.a = _text_in(lt, 1.0, 3.8); small.modulate.a = big.modulate.a
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; small.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; big.offset_left = 90; small.offset_left = 96

func _setup_laith() -> void:
	_hour(17.1)
	g.CH.glenn.h.hide_model(true)
	var h = g.CH.laith.h; h.hide_model(false); h.global_position = Vector3(262, 0.14, 50); h.yaw = PI
func _shot_laith(lt, u, dt) -> void:
	var h = g.CH.laith.h; h.speed = 0.0
	if lt > 1.2 and lt < 1.3: h.do_gesture("agree", 2.0)
	var p = h.global_position
	var a = PI + 0.5 - u * 0.9
	_look(p + Vector3(sin(a) * 1.45, 1.74, cos(a) * 1.45), p + Vector3(0, 1.7, 0))
	_card("LAITH", "zero impulse control", Color(1, 0.4, 0.45)); big.modulate.a = _text_in(lt, 0.8, 3.8); small.modulate.a = big.modulate.a
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; small.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; big.offset_right = -90; small.offset_right = -96; big.offset_left = 0; small.offset_left = 0

func _setup_chase_cam() -> void:
	_hour(18.05); g.CH.laith.h.hide_model(true)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; big.offset_right = 0; small.offset_right = 0
	st.car = _car("sports", Vector3(-196, 0, 470), PI, Color(0.75, 0.03, 0.04))
	st.car.linear_velocity = Vector3(0, 0, -30)
func _shot_chase_cam(lt, u, dt) -> void:
	var c = st.car; c.throttle = 1.0; c.steer_in = 0.0
	M.ai._pursue(c, c.global_position + Vector3(0, 0, -40) + Vector3(-196 - c.global_position.x, 0, 0), 70.0, dt)
	var p = c.global_position
	if lt < 2.7: _look(p + Vector3(-2.6, 0.55, 4.8), p + Vector3(0, 0.7, -6))
	else: _look(p + Vector3(-5.5 + (lt - 2.7) * 1.5, 1.0, -9.0 + (lt - 2.7) * 3.0), p + Vector3(0, 0.6, 0))

func _setup_drift() -> void:
	_clear_cars(); _hour(18.3)
	st.car = _car("sports", Vector3(-196, 0, 80), PI, Color(0.75, 0.03, 0.04)); st.car.linear_velocity = Vector3(0, 0, -24)
func _shot_drift(lt, u, dt) -> void:
	var c = st.car
	c.throttle = 1.0
	if lt > 0.9 and lt < 2.3: c.handbrake = lt < 1.5; c.steer_in = 1.0
	else: c.handbrake = false; c.steer_in = 0.0 if lt < 0.9 else -0.3
	if c.slip_amount > 0.5:
		g._emit("smoke", c.global_transform * Vector3(0, 0.3, c.S.L * 0.5), 3)
		for i in [2, 3]:
			var w = c.wheels[i]; var wp = c.global_transform * Vector3(w.pos.x, 0, w.pos.z); g._skid(Vector3(wp.x, 0.045, wp.z), c.heading())
	_look(Vector3(-182, 1.1, 12), c.global_position + Vector3(0, 0.6, 0))

func _setup_police() -> void:
	_clear_cars(); _hour(21.6)
	st.car = _car("sports", Vector3(196, 0, -380), 0.0, Color(0.05, 0.05, 0.06)); st.car.linear_velocity = Vector3(0, 0, 32)
	st.cops = []
	for i in 3:
		var c = _car("police", Vector3(196 + (i - 1) * 3.0, 0, -398 - i * 9.0), 0.0); c.cop = true; c.siren_on = true; c.linear_velocity = Vector3(0, 0, 32)
		st.cops.append(c)
func _shot_police(lt, u, dt) -> void:
	var c = st.car
	M.ai._pursue(c, Vector3(196, 0, c.global_position.z + 40), 62.0, dt)
	for k in st.cops.size(): M.ai._pursue(st.cops[k], c.global_position + Vector3((k - 1) * 3.0, 0, -6), 64.0, dt)
	var p = c.global_position
	if lt < 2.6: _look(p + Vector3(2.5, 0.7, 14.0 - lt * 3.0), p + Vector3(0, 0.8, -6))
	else: _look(Vector3(188, 1.2, p.z + 12 - (lt - 2.6) * 2.0), p + Vector3(0, 0.8, -4))

func _setup_shock() -> void:
	_clear_cars(); _hour(21.0)
	var h = g.CH.laith.h; h.hide_model(false); h.global_position = Vector3(250, 0.14, 40); h.yaw = 0.0
	st.cars = []
	for i in 5:
		var a = i * TAU / 5.0 + 0.4
		st.cars.append(_car(["sedan", "suv", "police", "hatch", "taxi"][i], Vector3(250 + sin(a) * 9.0, 0, 40 + cos(a) * 9.0), a + PI / 2))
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
	_clear_cars(); g.CH.laith.h.hide_model(true); _hour(22.0)
	st.car = _car("sedan", Vector3(160, 0, 4), PI / 2); st.car2 = _car("pickup", Vector3(168, 0, 1.8), PI / 2); st.done = false
func _shot_boom(lt, u, dt) -> void:
	if lt > 0.8 and not st.done:
		st.done = true; g.explode(st.car.global_position + Vector3(0, 0.6, 0), null)
		st.car.damage(999)
	_look(Vector3(150 - u * 4.0, 1.6, 22), Vector3(162, 1.5, 3))

func _setup_guns() -> void:
	_clear_cars(); _hour(21.8)
	var h = g.CH.glenn.h; h.hide_model(false); h.global_position = Vector3(-100, 0.16, 8.5); h.yaw = PI / 2; h.set_weapon("pistol"); h.aim = true
	st.cop = _car("police", Vector3(-80, 0, 2.5), -PI / 2); st.cop.siren_on = true; st.n = 0.0
func _shot_guns(lt, u, dt) -> void:
	var h = g.CH.glenn.h; h.aim = true; h.aim_pitch = 0.05; h.speed = 0.0
	st.n -= dt
	if st.n <= 0.0 and lt > 0.6 and lt < 3.8:
		st.n = 0.33; h.fire()
		var mz = h.muzzle_pos(); var end = st.cop.global_position + Vector3(randf_range(-1.5, 1.5), randf_range(0.4, 1.4), randf_range(-1, 1))
		g._tracer(mz, end); g._flash_light(mz, Color(1, 0.75, 0.4), 6.0, 0.06); g._emit("sparks", end, 6); st.cop.damage(3)
	var p = h.global_position
	if lt < 2.2: _look(p + Vector3(-1.6, 1.75, -0.9), p + Vector3(6, 1.4, 0.4))
	else: _look(p + Vector3(3.0, 1.2, 1.6), p + Vector3(0, 1.45, 0))

func _setup_night_aerial() -> void: _clear_cars(); g.CH.glenn.h.hide_model(true); _hour(22.5)
func _shot_night_aerial(lt, u, dt) -> void:
	var a = -0.4 + u * 0.7
	_look(Vector3(260 + sin(a) * 260, 95 - u * 25, 40 + cos(a) * 260), Vector3(240, 15, 20))

func _setup_backrooms() -> void:
	_clear_cars(); g.CH.glenn.h.hide_model(true)
	g.br.enter(Vector3(-100, 0, 8)); g.mode = "title"; g.hud.visible = false
	g.br.ent_t = 30.0
func _shot_backrooms(lt, u, dt) -> void:
	g.br.tick(dt)
	var p = g.br.BASE + Vector3(2.0, 1.6, 2.0 + lt * 1.6)
	g.body.global_position = p - Vector3(0, 1.6, 0)
	_look(p, p + Vector3(0.3, -0.05, 4.0))
	_card("LEVEL 0", "noclip out of reality", Color(0.95, 0.9, 0.6)); big.modulate.a = _text_in(lt, 0.2, 1.9); small.modulate.a = big.modulate.a

func _setup_boss() -> void:
	g.br.leave(false); g.mode = "title"; g.hud.visible = false
	g.pz.enter(); g.pz._start_boss(); g.mode = "title"; g.hud.visible = false; g.pz.ui.visible = false
	g.pz.phase = 3; g.pz.boss.scale = Vector3.ONE * 3.7; g.pz.music.volume_db = -80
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
	_card("FINAL BOSS", "LAITH-BOT · PHONK MODE", Color(1, 0.2, 0.35)); big.modulate.a = _text_in(lt, 0.2, 1.9); small.modulate.a = big.modulate.a

func _setup_title() -> void:
	if g.pz.mode != "": g.pz.leave(); g.mode = "title"; g.hud.visible = false
	g.P.h.hide_model(true)
	_hour(18.4)
func _shot_title(lt, u, dt) -> void:
	_look(Vector3(-360, 80 - u * 12, 260).lerp(Vector3(-280, 60, 230), _ease(u)), Vector3(150, 20, -40))
	_card("G-VILLE", "GLENN & LAITH  ·  GAINESVILLE, FL", Color(1, 0.55, 0.15))
	big.add_theme_font_size_override("font_size", 190)
	big.modulate.a = _text_in(lt, 1.0, 8.6); small.modulate.a = _text_in(lt, 1.8, 8.6)
	if lt > 5.5: small.text = "OUT NOW"

func _setup_end() -> void: st.nofade = true
func _shot_end(lt, u, dt) -> void:
	fade.color = Color(0, 0, 0, 1)
	if lt > 0.5: get_tree().quit()
