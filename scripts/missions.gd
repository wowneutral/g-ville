extends Node
## Story missions + street races, mission markers, checkpoints.

var g
var W
var active = null
var step = -1
var st = {}
var markers: Array = []
var checkpoint: Node3D
var prompt_override = false
var say_q: Array = []
var say_t = 0.0
var mcar = null
var truck = null
var rivals: Array = []
var MISSIONS: Array
var RACES: Array

func setup(game) -> void:
	g = game; W = game.W
	var Q = {"m1": [-140, -96], "laith_drop": [-40, 26], "m2": [-188, -268], "m2car": [Vector3(-188, 0, -258), PI], "m2race": [[-196, -120], [-196, 0], [-196, 120], [-196, 260], [-196, 400], [-196, 520], [-196, 640], [-150, 762], [-20, 762], [60, 762]],
		"m3": [-205, -150], "m3car": [Vector3(-214, 0, -170), 0.0], "m4": [262, 44], "m4car": [Vector3(262, 0, 66), PI / 2], "m5": [318, 300], "m6": [-330, 262], "m6car": [Vector3(-322, 0, 252), -PI / 2]}
	if W.OSM:
		var f = func(v: Vector3): return [snappedf(v.x, 0.1), snappedf(v.z, 0.1)]
		var sp = func(n: String): return Vector3(float(W.spot[n][0]), 0, float(W.spot[n][1]))
		Q.m1 = f.call(W.sidewalk(sp.call("glennHome") + Vector3(10, 0, 0))); Q.laith_drop = f.call(W.sidewalk(sp.call("wings")))
		Q.m2 = f.call(W.curb(W.ll(29.6519, -82.3392))[0] + Vector3(0, 0, -6)); Q.m2car = W.curb(W.ll(29.6512, -82.3390))
		Q.m2race = []
		for lat in [29.6490, 29.6460, 29.6430, 29.6400, 29.6370, 29.6340, 29.6300, 29.6262, 29.6230]: Q.m2race.append(f.call(W.road_at(lat, -82.3389)))
		Q.m3 = f.call(W.sidewalk(sp.call("swamp") + Vector3(95, 0, 0))); Q.m3car = W.curb(sp.call("swamp") + Vector3(100, 0, 20))
		Q.m4 = f.call(W.sidewalk(sp.call("plaza") + Vector3(10, 0, 22))); Q.m4car = W.curb(sp.call("plaza") + Vector3(14, 0, 30))
		Q.m5 = f.call(W.sidewalk(sp.call("hideout"))); Q.m6 = f.call(W.curb(sp.call("archer"))[0]); Q.m6car = W.curb(sp.call("archer") + Vector3(8, 0, 8))
	MISSIONS = [
		{"id": "m1", "name": "Gator Nation", "who": "glenn", "at": Q.m1, "desc": "Glenn is back in Gainesville. Pick up Laith at Century Tower.", "pay": 600, "steps": [
			{"say": [["Glenn", "Yo Laith, I'm finally back in the Ville. Where you at?"], ["Laith", "Century Tower, bro. Campus. My car got towed. Again."], ["Glenn", "Say less. I'll grab a car."]]},
			{"car": true, "text": "Get in a car. Walk up to one and press [F]."},
			{"act": func(): CH_place("laith", W.spot.tower, 0.0, true)},
			{"goto": "tower", "text": "Pick up Laith at Century Tower (UF campus). Follow the yellow GPS route.", "r": 10.0, "in_car": true},
			{"act": func(): g.CH.laith.h.hide_model(true); g.passenger = "laith"},
			{"say": [["Laith", "FINALLY. Bro you drive like my grandma."], ["Laith", "Midtown. Wings. I'm starving and it's on me."], ["Glenn", "You said that last time and I paid."]]},
			{"goto": "wings", "text": "Drive to Midtown on University Ave.", "r": 10.0, "in_car": true},
			{"say": [["Laith", "Okay okay. Text me tomorrow. I've got something we can do with that 13th Street drag."], ["Glenn", "Why does that sound illegal."]]},
			{"act": func(): g.passenger = null; CH_place("laith", Q.laith_drop, 0.0, false)},
		]},
		{"id": "m2", "name": "Phonk on Thirteenth", "who": "laith", "at": Q.m2, "desc": "Race down 13th St all the way to Paynes Prairie with PHONK 104.9 blasting.", "pay": 1500, "steps": [
			{"act": func(): mcar = g.ai.parked("sports", Q.m2car[0], Q.m2car[1], Color(0.6, 0.03, 0.05))},
			{"say": [["Laith", "Glenn says I can't make it from 16th Ave to the Prairie in under a minute and a half."], ["Laith", "Watch me."]]},
			{"car": "mcar", "text": "Get in the red Gator GT."},
			{"act": func(): g.au.station = 0; g.au.set_radio(true); g.hud.show_radio(g.au.STATIONS[0].name, g.au.STATIONS[0].dj)},
			{"race": Q.m2race, "time": 95.0, "text": "Hit every checkpoint down 13th St to the Prairie Overlook!"},
			{"say": [["Laith", "EIGHTY-SOMETHING SECONDS. Screenshot that."], ["Glenn", "(text) ok that was actually insane"]]},
		]},
		{"id": "m3", "name": "The Swamp", "who": "glenn", "at": Q.m3, "desc": "A booster left his orange-and-blue sports car outside the stadium. It would look great in Butler Plaza.", "pay": 2500, "steps": [
			{"act": func(): mcar = g.ai.parked("sports", Q.m3car[0], Q.m3car[1], Color(1.0, 0.36, 0.05))},
			{"say": [["Glenn", "Laith said 'just borrow it'. That's not what borrowing means, Laith."]]},
			{"car": "mcar", "text": "Take the orange car outside The Swamp."},
			{"act": func(): g.set_wanted(2, "stole a booster's car")},
			{"lose": true, "text": "Lose the cops. Get out of the red search area and stay out of sight."},
			{"goto": "butler", "text": "Bring the car to the garage at Butler Plaza.", "r": 12.0, "in_car": "mcar"},
			{"say": [["Glenn", "Clean. Not a scratch. ...okay, a couple scratches."]]},
		]},
		{"id": "m4", "name": "Viral", "who": "laith", "at": Q.m4, "desc": "Laith wants to go viral on Glenngram. Drift, jump and near-miss your way to 2,000 followers.", "pay": 2000, "steps": [
			{"act": func(): mcar = g.ai.parked("sports", Q.m4car[0], Q.m4car[1], Color(0.03, 0.03, 0.035))},
			{"say": [["Laith", "Glenngram algorithm loves three things: drifts, airtime, and almost dying."]]},
			{"car": "mcar", "text": "Get in Laith's black Gator GT."},
			{"followers": 2000, "time": 180.0, "text": "Get 2,000 followers: drift (SPACE handbrake), hit the yellow stunt ramps, wreck stuff."},
			{"say": [["Laith", "We're TRENDING in Gainesville. Mom's gonna see this."]]},
		]},
		{"id": "m5", "name": "Heat Check", "who": "glenn", "at": Q.m5, "desc": "Grab a package at Depot Park. The police were tipped off.", "pay": 3000, "steps": [
			{"say": [["Glenn", "Package is behind the old depot. What could possibly go wrong."]]},
			{"goto": "depot", "text": "Get the package at Depot Park.", "r": 4.0},
			{"act": func(): g.set_wanted(3, "tip-off"); g.hud.center("AMBUSH", "GPD was waiting", Color(1, 0.35, 0.4), 2.5)},
			{"lose": true, "text": "Lose the cops. Steal a car, cut through side streets, break line of sight."},
			{"goto": "duck", "text": "Lay low at the Duckpond safehouse.", "r": 9.0},
			{"say": [["Glenn", "Laith. The package is a 2004 Gator yearbook."], ["Laith", "Priceless. Absolutely priceless."]]},
		]},
		{"id": "m6", "name": "The Big Score", "who": "laith", "at": Q.m6, "desc": "A GATOR SECURE armored truck is driving down Archer Road. Stop it. Take the cash. Escape.", "pay": 25000, "steps": [
			{"act": func(): mcar = g.ai.parked("pickup", Q.m6car[0], Q.m6car[1], Color(0.12, 0.12, 0.13))},
			{"say": [["Laith", "Armored truck leaves Butler Plaza every night at this time."], ["Glenn", "(on the phone) I am SO not involved in this."], ["Laith", "You're literally the getaway plan."]]},
			{"car": "mcar", "text": "Get in the pickup."},
			{"truck": true, "text": "Ram the GATOR SECURE armored truck until it stops."},
			{"grab": true, "text": "Get out and grab the cash from the back of the truck [F]."},
			{"act": func(): g.set_wanted(4, "robbed an armored truck"); g.hud.center("$25,000", "now get out of there", Color(0.5, 1, 0.45), 2.5)},
			{"lose": true, "text": "Escape! Lose the cops. ([E] = phonk shockwave)"},
			{"goto": "hideout", "text": "Get to the hideout at Depot Park.", "r": 9.0},
			{"say": [["Glenn", "...you actually did it."], ["Laith", "WE actually did it. Wings are on me. For real this time."], ["Glenn", "I'll believe it when I see it."]]},
		]},
	]
	RACES = []
	for r in W.D.races: RACES.append(r)
	if W.OSM:
		var sp = func(n: String): return W.sidewalk(Vector3(float(W.spot[n][0]), 0, float(W.spot[n][1])))
		JOBS = [{"kind": "pizza", "p": sp.call("midtown"), "label": "$", "col": Color(1, 0.55, 0.15), "name": "PIZZA RUN"},
			{"kind": "ride", "p": sp.call("uf"), "label": "U", "col": Color(0.3, 1, 0.5), "name": "GATOR RIDES"},
			{"kind": "pizza", "p": sp.call("butler"), "label": "$", "col": Color(1, 0.55, 0.15), "name": "PIZZA RUN"}]
		var tour = []
		for k in ["tower", "swamp", "lakeAlice", "hospital", "depot", "plaza", "duck"]:
			var c = W.curb(Vector3(float(W.spot[k][0]), 0, float(W.spot[k][1])))[0]; tour.append([c.x, c.z])
		RACES.append({"id": "r3", "name": "Grand Tour of Gainesville", "at": [tour[0][0], tour[0][1]], "pts": tour.slice(1), "pay": 2500})

var JOBS = []
const PIZZA_LINES = ["Large pepperoni, extra hot. Don't let it get cold.", "Customer tips if it's under the timer. No pressure.", "Double cheese for a frat house. They're starving."]
const RIDE_LINES = ["Bro can you go faster, I'm late for my exam.", "Is this a Ferrari? Why does a rideshare have a Ferrari?", "Five stars if you don't get us arrested."]

func _rand_dest(from: Vector3, dmin: float, dmax: float) -> Vector3:
	for i in 80:
		var n = W.nodes[randi() % W.nodes.size()]; var p = Vector3(float(n.x), 0, float(n.z))
		var d = p.distance_to(from)
		if d > dmin and d < dmax: return W.sidewalk(p)
	return W.sidewalk(from + Vector3(dmin, 0, 0))

func start_job(j) -> void:
	var a = _rand_dest(j.p, 450.0, 1300.0)
	var pts = [[a.x, a.z]]; var dist = a.distance_to(j.p); var text = "Deliver the pizza to %s before it gets cold!" % (W.road_name_at(a) if W.road_name_at(a) != "" else "the customer")
	if j.kind == "ride":
		var b = _rand_dest(a, 600.0, 1600.0); pts = [[a.x, a.z], [b.x, b.z]]; dist += a.distance_to(b)
		text = "Pick up your rider, then drop them off at %s. Hurry!" % (W.road_name_at(b) if W.road_name_at(b) != "" else "their stop")
	var m = {"id": "job", "name": j.name, "race_only": true, "job": true, "pay": int(120 + dist * 0.45), "desc": text, "steps": []}
	if g.P.car == null:
		mcar = g.ai.parked("hatch" if j.kind == "pizza" else "sedan", g.ppos() + Vector3(3, 0, 0), 0.0, Color(1, 0.5, 0.1) if j.kind == "pizza" else Color(0.1, 0.1, 0.12))
		m.steps.append({"car": "mcar", "text": "Get in the %s." % ("delivery car" if j.kind == "pizza" else "car")})
	m.steps.append({"say": [["Glenn" if g.P.who == "glenn" else "Laith", (PIZZA_LINES if j.kind == "pizza" else RIDE_LINES)[randi() % 3]]]})
	m.steps.append({"race": pts, "time": dist / 11.0 + 30.0, "text": text})
	start(m)

func CH_place(who: String, at, yaw: float, visible: bool) -> void:
	var c = g.CH[who]; c.pos = Vector3(float(at[0]), 0.16, float(at[1])); c.yaw = yaw
	c.h.global_position = c.pos; c.h.hide_model(not visible)

func keeps(car) -> bool: return car == mcar or car == truck or rivals.has(car)

# ------------------------------------------------------------------ markers
func _marker(p: Vector3, letter: String, col: Color) -> Node3D:
	var n = Node3D.new(); g.add_child(n); n.global_position = p
	var cm = CylinderMesh.new(); cm.top_radius = 1.6; cm.bottom_radius = 1.6; cm.height = 3.0; cm.cap_top = false; cm.cap_bottom = false; cm.radial_segments = 32
	var m = ShaderMaterial.new(); m.shader = Shader.new()
	m.shader.code = "shader_type spatial; render_mode unshaded, cull_disabled, blend_add, depth_draw_never; uniform vec4 col : source_color; void fragment(){ float a = (1.0 - UV.y) * (0.55 + 0.25 * sin(TIME * 3.0)); ALBEDO = col.rgb * 2.0; ALPHA = a * col.a; }"
	m.set_shader_parameter("col", col)
	var mi = MeshInstance3D.new(); mi.mesh = cm; mi.material_override = m; mi.position.y = 1.5; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(mi)
	var ring = MeshInstance3D.new(); var tm = TorusMesh.new(); tm.inner_radius = 1.45; tm.outer_radius = 1.7; ring.mesh = tm; ring.material_override = m; ring.position.y = 0.1; n.add_child(ring)
	if letter != "":
		var l = Label3D.new(); l.text = letter; l.font_size = 160; l.pixel_size = 0.01; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.modulate = col; l.outline_size = 24; l.position.y = 4.2; l.no_depth_test = false; n.add_child(l)
	var lt = OmniLight3D.new(); lt.light_color = col; lt.light_energy = 2.0; lt.omni_range = 8.0; lt.position.y = 1.5; n.add_child(lt)
	return n

func refresh_markers() -> void:
	for m in markers: m.n.queue_free()
	markers.clear()
	if active: return
	var next = null
	for m in MISSIONS:
		if not g.save.done.has(m.id): next = m; break
	if next:
		markers.append({"n": _marker(Vector3(float(next.at[0]), 0, float(next.at[1])), "G" if next.who == "glenn" else "L", Color(1, 0.8, 0.2)), "m": next, "kind": "mission", "p": Vector3(float(next.at[0]), 0, float(next.at[1]))})
	for r in RACES:
		markers.append({"n": _marker(Vector3(float(r.at[0]), 0, float(r.at[1])), "R", Color(0.75, 0.4, 1.0)), "m": r, "kind": "race", "p": Vector3(float(r.at[0]), 0, float(r.at[1]))})
	for j in JOBS:
		markers.append({"n": _marker(j.p, j.label, j.col), "m": j, "kind": "job", "p": j.p})

func next_mission():
	for m in MISSIONS:
		if not g.save.done.has(m.id): return m
	return null

# ------------------------------------------------------------------ flow
func start(m) -> void:
	active = m; step = -1; st = {}; rivals.clear(); mcar = null; truck = null
	refresh_markers()
	g.hud.center(m.name.to_upper(), m.desc, Color(1, 0.82, 0.25), 3.5)
	_next()

func start_race(r) -> void:
	var m = {"id": r.id, "name": r.name, "race_only": true, "pay": int(r.pay), "steps": [{"race": r.pts, "time": 0.0, "rivals": true, "text": "Win the race! Beat the 3 rival drivers."}]}
	if r.id == "r3": m.steps = [{"race": r.pts, "time": 260.0, "text": "Hit every Gainesville landmark: Century Tower, the Swamp, Lake Alice, Shands, Depot Park, Bo Diddley Plaza, the Duckpond."}]
	if g.P.car == null:
		mcar = g.ai.parked("sports", g.ppos() + Vector3(3, 0, 0), 0.0, Color(0.9, 0.9, 0.95))
		m.steps.insert(0, {"car": "mcar", "text": "Get in the race car."})
	start(m)

func _next() -> void:
	step += 1; st = {}
	if checkpoint: checkpoint.queue_free(); checkpoint = null
	if active == null: return
	if step >= active.steps.size(): pass_mission(); return
	var s: Dictionary = active.steps[step]
	if s.has("text"): g.hud.objective(s.text)
	if s.has("act"): s.act.call(); _next(); return
	if s.has("say"):
		say_q = s.say.duplicate(); say_t = 0.0
	if s.has("goto"):
		var p: Vector3 = g.spot(s.goto)
		checkpoint = _marker(p, "", Color(1, 0.85, 0.2)); st.p = p
	if s.has("race"):
		st.i = 0; st.t = 0.0; st.pts = s.race
		_race_cp()
		if s.get("rivals", false): _spawn_rivals(s.race)
		g.hud.timer(true)
	if s.has("followers"):
		g.followers = 0; active.followers_goal = int(s.followers); st.t = 0.0
		g.hud.timer(true)
	if s.has("truck"):
		var road_pts = [[-300, 246], [-470, 364], [-600, 452]]
		var tc = W.ll(29.6280, -82.3650) if W.OSM else Vector3(-340, 0, 272)
		truck = g.ai._spawn_traffic(tc, 0.0, 1e9, "armored")
		var tries = 0
		while truck == null and tries < 200:
			tries += 1; truck = g.ai._spawn_traffic(tc + Vector3(randf_range(-60, 60), 0, randf_range(-60, 60)), 0.0, 160.0, "armored")
		if truck: truck.hp = 260.0; active.lock = true

func _race_cp() -> void:
	if checkpoint: checkpoint.queue_free()
	var p = st.pts[st.i]
	checkpoint = _marker(Vector3(float(p[0]), 0, float(p[1])), str(st.i + 1), Color(1, 0.85, 0.2) if st.i < st.pts.size() - 1 else Color(1, 1, 1))
	st.p = Vector3(float(p[0]), 0, float(p[1]))

func _spawn_rivals(pts: Array) -> void:
	var start = g.ppos()
	var ne: Dictionary = W.nearest_edge(start)
	for i in 3:
		var back: Vector3 = g.P.car.global_transform.basis.z if g.P.car else Vector3(0, 0, 1)
		var rt: Vector3 = g.P.car.global_transform.basis.x if g.P.car else Vector3(1, 0, 0)
		var c = g.spawn_car("sports", start + back * (7.0 * (i + 1)) + rt * (3.2 if i % 2 == 0 else -3.2), g.P.car.heading() if g.P.car else 0.0, [Color(0.1, 0.3, 0.9), Color(0.9, 0.85, 0.1), Color(0.05, 0.6, 0.3)][i])
		c.driver = "npc"; c.npc = true; c.ai = null
		rivals.append(c); c.set_meta("cp", 0); c.set_meta("skill", randf_range(0.88, 0.98)); c.set_meta("stuck", 0.0)

func _rivals_tick(dt: float) -> void:
	for c in rivals:
		if not is_instance_valid(c): continue
		var i: int = c.get_meta("cp")
		if i >= st.pts.size(): c.throttle = 0; c.brake = 1; continue
		var p = Vector3(float(st.pts[i][0]), 0, float(st.pts[i][1]))
		if c.global_position.distance_to(p) < 14.0: c.set_meta("cp", i + 1); continue
		var vmax: float = 60.0 * c.get_meta("skill")
		if i + 1 < st.pts.size():
			var n = Vector3(float(st.pts[i + 1][0]), 0, float(st.pts[i + 1][1]))
			var turn = (p - c.global_position).normalized().dot((n - p).normalized())
			var dd: float = c.global_position.distance_to(p)
			if turn < 0.7: vmax = min(vmax, sqrt(pow(12.0 + turn * 10.0, 2) + 2.0 * 9.0 * dd))
		g.ai._pursue(c, p, vmax, dt)
		# rubber band
		var lead: float = c.global_position.distance_to(g.ppos())
		if lead > 120.0: c.throttle *= 0.8
		if abs(c.speed) < 0.6 and c.throttle > 0.3: c.set_meta("stuck", c.get_meta("stuck") + dt)
		if c.get_meta("stuck") > 3.0: c.set_meta("stuck", 0.0); c.global_position += Vector3(0, 1.5, 0); c.linear_velocity = Vector3.ZERO

func tick(dt: float) -> void:
	# subtitles queue
	if say_q.size() > 0:
		say_t -= dt
		if say_t <= 0.0:
			var line = say_q.pop_front(); g.hud.say(line[0], line[1]); say_t = 2.2 + line[1].length() * 0.045
	if active == null:
		prompt_override = false
		for m in markers:
			if g.ppos().distance_to(m.p) < 3.2:
				if m.kind == "mission":
					if m.m.who != g.P.who: g.hud.help("This is a %s mission. Press [Q] to switch." % m.m.who.capitalize(), 1.0)
					elif g.wanted > 0: g.hud.help("Lose the cops first.", 1.0)
					else: start(m.m); return
				elif m.kind == "race":
					if g.wanted > 0: g.hud.help("Lose the cops first.", 1.0)
					else: start_race(m.m); return
				elif m.kind == "job":
					if g.wanted > 0: g.hud.help("Lose the cops first.", 1.0)
					else: start_job(m.m); return
		return
	var s: Dictionary = active.steps[step]
	if mcar and is_instance_valid(mcar) and mcar.wrecked and not s.has("say"): fail("The car was destroyed."); return
	if s.has("say"):
		if say_q.is_empty() and say_t <= 0.0: _next()
	elif s.has("car"):
		var ok: bool = g.P.car != null and (s.car is bool or g.P.car == mcar)
		if ok: _next()
	elif s.has("goto"):
		var need = s.get("in_car", false)
		var inside = true
		if need is String: inside = g.P.car != null and g.P.car == mcar
		elif need: inside = g.P.car != null
		if not inside and need is String and g.ppos().distance_to(mcar.global_position) > 6.0: g.hud.objective("Get back in the car.")
		elif not inside and need: g.hud.objective("Get a car.")
		else: g.hud.objective(s.text)
		if inside and Vector2(g.ppos().x - st.p.x, g.ppos().z - st.p.z).length() < s.r: _next()
	elif s.has("race"):
		st.t += dt
		var lim: float = s.time
		g.hud.set_timer(st.t if lim <= 0.0 else max(0.0, lim - st.t), lim > 0.0 and lim - st.t < 10.0)
		if lim > 0.0 and st.t > lim: fail("Out of time."); return
		if s.get("rivals", false): _rivals_tick(dt)
		if g.ppos().distance_to(st.p) < 13.0:
			g.au.sfx("pickup", g.ppos(), -2.0)
			st.i += 1
			if st.i >= st.pts.size():
				g.hud.timer(false)
				if s.get("rivals", false):
					var place = 1
					for c in rivals:
						if is_instance_valid(c) and c.get_meta("cp") >= st.pts.size(): place += 1
					if place > 1: fail("You finished %s." % ["", "1st", "2nd", "3rd", "4th"][place]); return
				_next()
			else: _race_cp()
	elif s.has("lose"):
		if g.wanted == 0: _next()
	elif s.has("followers"):
		st.t += dt
		g.hud.set_timer(max(0.0, s.time - st.t), s.time - st.t < 15.0)
		g.hud.objective("%s  —  %d / %d followers" % [s.text, g.followers, int(s.followers)])
		if g.followers >= int(s.followers): g.hud.timer(false); active.followers_goal = 0; _next()
		elif st.t > s.time: fail("Not enough followers.")
	elif s.has("truck"):
		if truck == null or not is_instance_valid(truck): fail("The truck got away."); return
		st.p = truck.global_position
		if truck.hp < 160.0 and truck.ai: truck.ai = null; truck.throttle = 0; truck.brake = 1; truck.handbrake = true; g.hud.center("", "The truck is stopped!", Color(1, 1, 1), 2.0); _next()
		elif truck.global_position.distance_to(g.ppos()) > 280.0: fail("The truck got away.")
	elif s.has("grab"):
		var back: Vector3 = truck.global_transform * Vector3(0, 0, truck.S.len * 0.5 + 1.0)
		st.p = back
		if g.P.car == null and g.body.global_position.distance_to(back) < 2.5:
			prompt_override = true; g.hud.prompt("Press [F] to grab the cash")
			if Input.is_action_just_pressed("enter"): prompt_override = false; g.add_money(0); active.lock = false; _next()
		else: prompt_override = false

func gps_target():
	if active == null or step < 0 or step >= active.steps.size(): return null
	if st.has("p"): return st.p
	var s: Dictionary = active.steps[step]
	if s.has("car") and s.car is String and mcar and is_instance_valid(mcar): return mcar.global_position
	return null

func pass_mission() -> void:
	var m = active; active = null
	if checkpoint: checkpoint.queue_free(); checkpoint = null
	g.hud.timer(false); g.hud.objective("")
	g.add_money(int(m.pay))
	if not m.get("race_only", false):
		if not g.save.done.has(m.id): g.save.done.append(m.id)
	elif not g.save.races.has(m.id): g.save.races.append(m.id)
	g.write_save()
	g.au.sfx("passed", null, 0.0)
	g.hud.center("JOB DONE" if m.get("job", false) else ("MISSION PASSED" if not m.get("race_only", false) else "RACE WON"), "+$%d" % int(m.pay), Color(1, 0.82, 0.25), 4.0, true)
	for c in rivals:
		if is_instance_valid(c): c.ai = null; c.driver = null
	rivals.clear(); mcar = null; truck = null
	refresh_markers()
	if m.id == "m6": g.hud.credits()

func fail(why: String) -> void:
	if active == null: return
	active = null
	if checkpoint: checkpoint.queue_free(); checkpoint = null
	g.hud.timer(false); g.hud.objective(""); say_q.clear()
	g.hud.center("MISSION FAILED", why, Color(1, 0.3, 0.3), 3.5, true)
	for c in rivals:
		if is_instance_valid(c): c.driver = null; c.ai = null
	rivals.clear(); mcar = null; truck = null
	g.passenger = null
	refresh_markers()
