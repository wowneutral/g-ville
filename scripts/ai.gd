extends Node
## Traffic (lane following, signals, gaps), pedestrians, police pursuit.

const HumanS = preload("res://scripts/person.gd")
var g   # game
var W
var peds: Array = []
var cops: Array = []        # police cars
var officers: Array = []    # peds with cop=true
var pop_t = 0.0
var frozen = false   # tests: no spawning/despawning
var TRAFFIC_N = 24
var PED_N = 26
const TYPES = ["sedan", "sedan", "sedan", "hatch", "hatch", "suv", "suv", "pickup", "taxi", "sports", "bus"]

func setup(game) -> void: g = game; W = game.W

# ------------------------------------------------------------------ population
func populate(near = false) -> void:
	var c = g.ppos()
	if c.y < -100.0: return
	var traffic = 0
	for car in g.cars:
		if car.driver == "npc" and not car.cop: traffic += 1
	var tries = 0
	var budget = 99 if near else 2   # spread spawning over time: no hitches while driving
	while traffic < TRAFFIC_N and tries < 60 and budget > 0:
		tries += 1
		if _spawn_traffic(c, 45.0 if near else 110.0, 260.0): traffic += 1; budget -= 1
	var parkedn = 0
	for car in g.cars:
		if car.driver == null and car != g.P.car and car.ai == null: parkedn += 1
	tries = 0
	budget = 99 if near else 1
	while parkedn < 12 and tries < 30 and budget > 0:
		tries += 1
		if _spawn_parked(c, 30.0 if near else 90.0, 200.0): parkedn += 1; budget -= 1
	var pn = 0
	for p in peds: if not p.cop: pn += 1
	tries = 0
	budget = 99 if near else 3
	while pn < PED_N and tries < 80 and budget > 0:
		tries += 1
		if _spawn_ped(c, 25.0 if near else 70.0, 140.0): pn += 1; budget -= 1

func _spawn_traffic(c: Vector3, rmin: float, rmax: float, type = "") -> Node:
	var ei = W.rand_edge_near(c, min(rmax, 400.0)); var e = W.edges[ei]
	var from = int(e.a) if randf() < 0.5 else int(e.b)
	var len = float(e.len); var tmin = float(W.nodes[from].w) * 0.5 + 4.0; var tmax = len - float(W.nodes[W.other(e, from)].w) * 0.5 - 6.0
	if tmax <= tmin: return null
	var t = randf_range(tmin, tmax); var lanes = int(W.roads[int(e.road)].lanes)
	var lane = randi() % lanes
	var p: Vector3 = W.lane_point(ei, from, t, lane)
	if W.solid_at(p): return null
	var d = p.distance_to(c)
	if d < rmin or d > rmax: return null
	if g.cam and d < 90.0:
		var to_p = (p - g.cam.global_position).normalized(); if to_p.dot(-g.cam.global_transform.basis.z) > 0.5: return null
	for o in g.cars:
		if o.global_position.distance_to(p) < 12.0: return null
	var dir = (W.node_pos(W.other(e, from)) - W.node_pos(from)).normalized()
	if type == "": type = TYPES[randi() % TYPES.size()]
	if W.roads[int(e.road)].kind == "local" and type == "bus": type = "sedan"
	var car = g.spawn_car(type, p, atan2(dir.x, dir.z))
	car.driver = "npc"; car.npc = true
	car.linear_velocity = dir * float(W.roads[int(e.road)].speed) * 0.7
	car.ai = {"e": ei, "from": from, "lane": lane, "next": -1, "turn": [], "ti": 0, "stuck": 0.0, "rev": 0.0, "mul": randf_range(0.82, 1.1), "honk": 0.0, "mode": "lane", "lost": 0.0}
	add_driver(car)
	return car

func add_driver(car, cop = false) -> void:
	# a real person at the wheel (you can see them through the glass)
	if car.has_meta("drv"): return
	var d = HumanS.new(); g.add_child(d); d.setup({"cop": cop or car.cop or car.type == "police"})
	d.sit_in(car); car.set_meta("drv", d)

func drop_driver(car) -> void:
	if car.has_meta("drv"):
		var d = car.get_meta("drv")
		if is_instance_valid(d): d.queue_free()
		car.remove_meta("drv")

func _drivers_tick(dt: float) -> void:
	var cp = g.cam.global_position
	for car in g.cars:
		if not car.has_meta("drv"): continue
		var d = car.get_meta("drv")
		if not is_instance_valid(d): car.remove_meta("drv"); continue
		if car.driver != "npc" or car.wrecked: drop_driver(car); continue
		if car.global_position.distance_squared_to(cp) < 70.0 * 70.0: d.hide_model(false); d.tick(dt, cp)
		else: d.hide_model(true)

func _spawn_parked(c: Vector3, rmin: float, rmax: float) -> bool:
	var ei = W.rand_edge_near(c, rmax); var e = W.edges[ei]; var R = W.roads[int(e.road)]
	if R.kind == "hwy": return false
	var A = W.node_pos(int(e.a)); var d = W.edge_dir(e); var side = Vector3(-d.z, 0, d.x)
	var t = randf_range(float(W.nodes[int(e.a)].w) * 0.5 + 8.0, float(e.len) - float(W.nodes[int(e.b)].w) * 0.5 - 8.0)
	if t <= 0.0: return false
	var sg = 1.0 if randf() < 0.5 else -1.0
	var p = A + d * t + side * sg * (float(e.w) * 0.5 - 1.15)
	if W.solid_at(p) or W.solid_at(p + d * 2.5) or W.solid_at(p - d * 2.5): return false   # never inside a building
	var dist = p.distance_to(c)
	if dist < rmin or dist > rmax: return false
	if g.cam and dist < 80.0 and (p - g.cam.global_position).normalized().dot(-g.cam.global_transform.basis.z) > 0.5: return false
	for o in g.cars:
		if o.global_position.distance_to(p) < 8.0: return false
	var yaw = atan2(d.x, d.z) if sg > 0 else atan2(-d.x, -d.z)
	parked(["sedan", "sedan", "hatch", "suv", "pickup", "hatch", "sedan", "sports"][randi() % 8], p, yaw)
	return true

func parked(type: String, p: Vector3, yaw: float, col = null) -> Node:
	var car = g.spawn_car(type, p, yaw, col); car.driver = null; car.npc = false; car.handbrake = true; car.brake = 1.0
	return car

func release_car(c) -> void:
	c.ai = null
	if c.cop: cops.erase(c); c.siren_on = false

# ------------------------------------------------------------------ per frame
func tick(dt: float) -> void:
	if g.mode == "title" and g.cars.size() == 0: return
	if (g.br and g.br.active) or (g.pz and g.pz.mode != ""): return   # the city sleeps while you're in another dimension
	pop_t -= dt
	var c = g.ppos() if g.mode != "title" else g.cam.global_position
	if pop_t <= 0.0 and not frozen:
		pop_t = 0.35
		# despawn far
		for car in g.cars.duplicate():
			if car == g.P.car or car == g.CH.glenn.car or car == g.CH.laith.car: continue
			if g.mis.keeps(car): continue
			var d: float = car.global_position.distance_to(c)
			if d > 330.0 or (car.wrecked and d > 120.0): g.remove_car(car); cops.erase(car)
		for p in peds.duplicate():
			if p.h.global_position.distance_to(c) > 190.0: _remove_ped(p)
		if g.mode == "play" or g.mode == "title": populate(false)
		_police_population()
	for car in g.cars:
		if car.ai == null: continue
		if car.cop and car.ai.get("mode", "") == "chase": _cop_drive(car, dt)
		else: _traffic_drive(car, dt)
	_peds_tick(dt)
	_drivers_tick(dt)
	_car_vs_peds()

# ------------------------------------------------------------------ traffic driving
func _pursue(car, target: Vector3, vmax: float, dt: float) -> void:
	var lt: Vector3 = car.global_transform.affine_inverse() * target
	var ang = atan2(lt.x, -lt.z)
	var ms = lerpf(0.62, 0.14, clampf(abs(car.speed) / 45.0, 0.0, 1.0))
	car.steer_in = clampf(ang / ms * 0.9, -1.0, 1.0)
	var err: float = vmax - car.speed
	car.throttle = clampf(err * 0.35, 0.0, 1.0); car.brake = clampf(-err * 0.3, 0.0, 1.0); car.handbrake = false
	if lt.z > 2.0 and abs(lt.x) < 6.0 and car.speed < 3.0: car.throttle = 0.0; car.brake = 0.6  # target behind -> reverse

func _traffic_drive(car, dt: float) -> void:
	var a: Dictionary = car.ai
	if car.wrecked: car.throttle = 0; car.brake = 1; return
	var pos: Vector3 = car.global_position
	# reversing out of trouble
	if a.rev > 0.0:
		a.rev -= dt; car.throttle = 0.0; car.brake = 1.0; car.steer_in = -a.get("rsteer", 0.5); return
	var e = W.edges[a.e]; var to = W.other(e, a.from)
	var A: Vector3 = W.node_pos(a.from); var B: Vector3 = W.node_pos(to); var d = (B - A).normalized()
	var len = float(e.len); var along = (pos - A).dot(d)
	var trimB = float(W.nodes[to].w) * 0.5
	var R = W.roads[int(e.road)]
	var vmax = float(R.speed) * a.mul
	var target: Vector3
	if a.mode == "turn":
		var pts: Array = a.turn
		while a.ti < pts.size() - 1 and pos.distance_to(pts[a.ti]) < 4.0: a.ti += 1
		target = pts[min(a.ti + 1, pts.size() - 1)]
		vmax = min(vmax, a.get("vturn", 8.0))
		if a.ti >= pts.size() - 1 or pos.distance_to(pts[pts.size() - 1]) < 3.5:
			a.from = a.turn_to_from; a.e = a.next; a.next = -1; a.mode = "lane"; a.lane = min(a.lane, int(W.roads[int(W.edges[a.e].road)].lanes) - 1)
	else:
		var look = 7.0 + abs(car.speed) * 0.5
		target = W.lane_point(a.e, a.from, min(along + look, len - trimB), a.lane)
		var lateral = (pos - W.lane_point(a.e, a.from, clampf(along, 0.0, len), a.lane)).length()
		if lateral > 14.0:
			a.lost += dt
			if a.lost > 3.0: _reroute(car); return
		else: a.lost = 0.0
		var remain = len - along
		if a.next == -1 and remain < trimB + 30.0: a.next = _choose_next(a.e, to, R.kind == "hwy")
		# slow for the turn
		if a.next >= 0:
			var e2 = W.edges[a.next]; var d2 = (W.node_pos(W.other(e2, to)) - W.node_pos(to)).normalized()
			var turn = d.dot(d2)
			var vt = 18.0 if turn > 0.9 else (8.5 if turn > -0.2 else 6.0)
			a.vturn = vt
			vmax = min(vmax, sqrt(vt * vt + 2.0 * 3.5 * max(0.0, remain - trimB)))
		# traffic light
		if W.nodes[to].light:
			var axis = 0 if abs(d.x) > abs(d.z) else 1
			var st: String = W.light_state(to, axis, g.gt)
			var stop = remain - trimB - 5.8
			if st != "g" and stop > -1.0:
				if not (st == "y" and stop < car.speed * 1.1):
					vmax = min(vmax, sqrt(max(0.0, 2.0 * 4.0 * stop)) - 0.5)
		if remain < trimB + 1.5 and a.next >= 0:
			var p0: Vector3 = W.lane_point(a.e, a.from, len - trimB, a.lane)
			var e2 = W.edges[a.next]; var lanes2 = int(W.roads[int(e2.road)].lanes)
			var l2: int = min(a.lane, lanes2 - 1)
			var p2: Vector3 = W.lane_point(a.next, to, float(W.nodes[to].w) * 0.5 + 2.0, l2)
			var d2 = (W.node_pos(W.other(e2, to)) - W.node_pos(to)).normalized()
			var cpt = _line_x(p0, d, p2, -d2)
			var pts = []
			for i in 7:
				var t = (i + 1) / 7.0; pts.append(p0.lerp(cpt, t).lerp(cpt.lerp(p2, t), t))
			pts.append(p2 + d2 * 6.0)
			a.turn = pts; a.ti = 0; a.mode = "turn"; a.turn_to_from = to; a.lane = l2
	# gap keeping: cars, player, peds ahead
	var fwd = -car.global_transform.basis.z; var right: Vector3 = car.global_transform.basis.x
	for o in g.cars:
		if o == car: continue
		var rel: Vector3 = o.global_position - pos
		if rel.length_squared() > 1600.0: continue
		var ah = rel.dot(fwd); var lat: float = abs(rel.dot(right))
		if ah > 0.0 and ah < 32.0 and lat < 2.4:
			var gap = ah - (car.S.len + o.S.len) * 0.5 - 2.5
			var ov: float = max(0.0, o.linear_velocity.dot(fwd))
			vmax = min(vmax, max(0.0, ov + gap * 0.55))
			if gap < 3.0 and o == g.P.car and car.speed < 1.0: _honk(car, dt)
	if not g.P.car and g.mode == "play":
		var rel: Vector3 = g.body.global_position - pos; var ah = rel.dot(fwd)
		if ah > 0 and ah < 14.0 and abs(rel.dot(right)) < 1.8: vmax = min(vmax, max(0.0, (ah - 4.0) * 0.8)); _honk(car, dt)
	for p in peds:
		if p.state == "down": continue
		var rel: Vector3 = p.h.global_position - pos; var ah = rel.dot(fwd)
		if ah > 0 and ah < 12.0 and abs(rel.dot(right)) < 1.6: vmax = min(vmax, max(0.0, (ah - 4.0) * 0.8))
	_pursue(car, target, vmax, dt)
	# stuck detection
	if car.throttle > 0.4 and abs(car.speed) < 0.6: a.stuck += dt
	else: a.stuck = max(0.0, a.stuck - dt)
	if a.stuck > 3.0: a.stuck = 0.0; a.rev = 1.6; a.rsteer = car.steer_in

func _honk(car, dt: float) -> void:
	car.ai.honk = car.ai.get("honk", 0.0) - dt
	if car.ai.honk <= 0.0 and car.global_position.distance_to(g.ppos()) < 50.0:
		car.ai.honk = randf_range(4.0, 8.0); g.au.sfx("horn", car.global_position, -6.0, randf_range(0.9, 1.15))

func honked(_by) -> void:
	for p in peds:
		if p.h.global_position.distance_to(g.ppos()) < 14.0 and p.state == "walk" and randf() < 0.5: _startle(p, g.ppos())

func _line_x(p: Vector3, d: Vector3, q: Vector3, e: Vector3) -> Vector3:
	var den = d.x * e.z - d.z * e.x
	if abs(den) < 0.05: return (p + q) * 0.5
	var t = ((q.x - p.x) * e.z - (q.z - p.z) * e.x) / den
	if t < 0.0 or t > 40.0: return (p + q) * 0.5
	return p + d * t

func _choose_next(ei: int, node: int, hwy: bool) -> int:
	var opts = []
	for x in W.nodes[node].e:
		var xi = int(x)
		if xi == ei: continue
		if hwy and W.roads[int(W.edges[xi].road)].kind != "hwy" and randf() < 0.85: continue
		opts.append(xi)
	if opts.is_empty(): return ei
	return opts[randi() % opts.size()]

func _reroute(car) -> void:
	var ne: Dictionary = W.nearest_edge(car.global_position)
	if ne.is_empty(): return
	var e = W.edges[ne.e]
	var fwd = -car.global_transform.basis.z
	var from = int(e.a) if fwd.dot(W.edge_dir(e)) > 0.0 else int(e.b)
	car.ai.e = ne.e; car.ai.from = from; car.ai.mode = "lane"; car.ai.next = -1; car.ai.lost = 0.0; car.ai.lane = 0

# ------------------------------------------------------------------ police
func _police_population() -> void:
	var want = 0 if g.wanted == 0 else [0, 2, 3, 5, 7, 9][g.wanted]
	cops = cops.filter(func(c): return is_instance_valid(c) and g.cars.has(c))
	if g.wanted == 0:
		for c in cops:
			c.siren_on = false; c.ai.mode = "lane"
			if not c.ai.has("e"): _reroute(c)
		return
	for c in cops:
		if c.ai and c.ai.get("mode", "") != "chase": c.ai.mode = "chase"
		c.siren_on = true
		var d: float = c.global_position.distance_to(g.ppos())
		if d > 260.0 or (c.ai.get("stuck_far", 0.0) > 6.0 and d > 90.0): g.remove_car(c)
	cops = cops.filter(func(c): return g.cars.has(c))
	var tries = 0
	while cops.size() < want and tries < 20:
		tries += 1
		var c = _spawn_traffic(g.ppos(), 90.0, 200.0, "police")
		if c == null: continue
		c.cop = true; c.siren_on = true; c.ai.mode = "chase"; c.ai.path = []; c.ai.pt = 0.0; c.ai.cops_out = false
		cops.append(c)

func _cop_drive(car, dt: float) -> void:
	var a: Dictionary = car.ai
	if car.wrecked: car.throttle = 0; car.brake = 1; return
	var pos: Vector3 = car.global_position; var tp = g.ppos()
	var d = pos.distance_to(tp)
	if a.get("rev", 0.0) > 0.0:
		a.rev -= dt; car.throttle = 0.0; car.brake = 1.0; car.steer_in = -a.get("rsteer", 0.5); return
	var los = d < 140.0 and _los(pos + Vector3(0, 1, 0), tp + Vector3(0, 1, 0))
	var target = tp
	if g.P.car: target += g.P.car.linear_velocity * clampf(d / 40.0, 0.0, 1.2)
	if not los:
		a.pt = a.get("pt", 0.0) - dt
		if a.pt <= 0.0 or a.path.is_empty():
			a.pt = 2.0; a.path = W.graph_path(W.nearest_node(pos), W.nearest_node(tp))
		while a.path.size() > 1 and pos.distance_to(W.node_pos(a.path[0])) < 12.0: a.path.pop_front()
		if a.path.size() > 0: target = W.node_pos(a.path[0])
	var vmax = 50.0 if d > 30.0 else max(6.0, d * 0.8)
	if not g.P.car:
		vmax = clampf((d - 9.0) * 1.2, 0.0, 40.0)
		if d < 22.0 and not a.get("cops_out", false): a.cops_out = true; _cops_exit(car)
	_pursue(car, target, vmax, dt)
	if car.throttle > 0.4 and abs(car.speed) < 0.8: a.stuck = a.get("stuck", 0.0) + dt
	else: a.stuck = max(0.0, a.get("stuck", 0.0) - dt)
	if a.stuck > 2.5: a.stuck = 0.0; a.rev = 1.4; a.rsteer = car.steer_in
	a.stuck_far = a.get("stuck_far", 0.0) + dt if abs(car.speed) < 2.0 else 0.0

func _cops_exit(car) -> void:
	drop_driver(car)
	for i in 2:
		var side: Vector3 = car.global_transform.basis.x * (-1.0 if i == 0 else 1.0) * (car.S.W * 0.5 + 0.9)
		var p: Vector3 = car.global_position + side
		var o = _make_ped(p, {"cop": true, "state": "chase"})
		officers.append(o)

func _los(a: Vector3, b: Vector3) -> bool:
	var q = PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1
	var ex = [g.body.get_rid()]
	if g.P.car: ex.append(g.P.car.get_rid())
	q.exclude = ex
	var hit = g.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty(): return true
	return hit.collider is RigidBody3D

func cop_sees(p: Vector3) -> bool:
	for c in cops:
		if c.global_position.distance_to(p) < 110.0 and _los(c.global_position + Vector3(0, 1.4, 0), p + Vector3(0, 1.0, 0)): return true
	for o in officers:
		if o.h.global_position.distance_to(p) < 50.0: return true
	return false

func nearest_cop_dist(p: Vector3) -> float:
	var best = 1e9
	if g.P.car:
		for c in cops: best = min(best, c.global_position.distance_to(p))
	for o in officers:
		if o.state != "down": best = min(best, o.h.global_position.distance_to(p))
	return best

func clear_cops() -> void:
	for c in cops.duplicate(): g.remove_car(c)
	cops.clear()
	for o in officers.duplicate(): _remove_ped(o)
	officers.clear()

func crime(level: int, why: String, chance: float) -> void:
	if g.wanted >= level: return
	var witnessed = randf() < chance or cop_sees(g.ppos())
	if witnessed: g.set_wanted(level, why)

func player_car_hit(c, dv: float) -> void:
	for cop in cops:
		if cop.global_position.distance_to(c.global_position) < c.S.len + 3.0: crime(max(2, g.wanted), "rammed a cop car", 1.0); return
	if dv > 12.0:
		for o in g.cars:
			if o != c and o.driver == "npc" and o.global_position.distance_to(c.global_position) < 7.0: crime(1, "crashed into someone", 0.25); return

# ------------------------------------------------------------------ pedestrians
func _spawn_ped(c: Vector3, rmin: float, rmax: float) -> bool:
	var ei = W.rand_edge_near(c, 200.0); var e = W.edges[ei]
	if W.roads[int(e.road)].kind == "hwy": return false
	var from = int(e.a) if randf() < 0.5 else int(e.b)
	var t = randf_range(4.0, float(e.len) - 4.0); var side = -1.0 if randf() < 0.5 else 1.0
	var p = _walk_point(ei, from, t, side)
	var d = p.distance_to(c)
	if d < rmin or d > rmax: return false
	if g.cam and d < 50.0:
		var to_p = (p - g.cam.global_position).normalized(); if to_p.dot(-g.cam.global_transform.basis.z) > 0.6: return false
	var pd = _make_ped(p, {"e": ei, "from": from, "t": t, "side": side})
	return pd != null

func _walk_point(ei: int, from: int, t: float, side: float) -> Vector3:
	var e = W.edges[ei]; var A: Vector3 = W.node_pos(from); var B: Vector3 = W.node_pos(W.other(e, from))
	var d = (B - A).normalized(); var right = Vector3(-d.z, 0, d.x)
	return A + d * t + right * side * (float(e.w) * 0.5 + 1.7) + Vector3(0, 0.16, 0)

func _make_ped(p: Vector3, o: Dictionary) -> Dictionary:
	var hm = HumanS.new(); g.add_child(hm)
	if o.get("cop", false): hm.setup({"cop": true}); hm.set_weapon("pistol")
	else: hm.setup({})
	hm.global_position = p
	var pd = {"h": hm, "state": o.get("state", "walk"), "sp": randf_range(1.15, 1.6), "brave": randf() < 0.45, "timer": 0.0, "cop": o.get("cop", false), "e": o.get("e", -1), "from": o.get("from", -1), "t": o.get("t", 0.0), "side": o.get("side", 1.0), "flee": Vector3.ZERO, "hit_cd": 0.0, "fly": Vector3.ZERO, "hp": 100.0, "shoot_cd": randf_range(0.8, 2.0)}
	peds.append(pd)
	return pd

func _remove_ped(p) -> void:
	peds.erase(p); officers.erase(p)
	if is_instance_valid(p.h): p.h.queue_free()

func eject_driver(car) -> void:
	drop_driver(car)
	var side: Vector3 = car.global_transform.basis.x * -(car.S.W * 0.5 + 0.8)
	var p = _make_ped(car.global_position + side, {"state": "down"})
	p.h.knock(2.5); p.timer = 2.5; p.flee = g.ppos()
	g.hud.feed(["my car just got STOLEN on %s", "some guy just yanked me out of my car on %s"][randi() % 2] % (W.road_name_at(car.global_position) if W.road_name_at(car.global_position) != "" else "the road"), ["realtor_rick", "nurse_nat", "uberdriver_dee"][randi() % 3])

func _startle(p, from: Vector3) -> void:
	if p.cop: return
	if p.brave and g.P.car == null: p.state = "fight"; p.timer = 12.0; return
	p.state = "flee"; p.timer = randf_range(5.0, 8.0); p.flee = from

func knock(p, dir: Vector3, power: float) -> void:
	if p.state == "dead": p.fly = dir * power; return
	p.state = "down"; p.timer = randf_range(3.5, 5.0); p.h.knock(p.timer); p.fly = dir * power
	if randf() < 0.3 and not p.cop: g.drop_cash(p.h.global_position)

func melee_hit(p, f: Vector3, dmg: float, heavy: bool) -> void:
	g.au.sfx("punch", p.h.global_position, 2.0, 1.2 if not heavy else 0.85)
	p.hp -= dmg
	if p.hp <= 0.0 or (heavy and p.state != "down" and randf() < 0.6): knock(p, f, 4.5 if heavy else 2.5)
	else: p.h.flinch(); p.h.global_position += f * (0.45 if heavy else 0.25)
	if p.hp <= 0.0: _kill(p)
	elif p.state == "walk" or p.state == "flee": _startle(p, g.ppos())
	if p.cop: crime(max(2, g.wanted + 1), "punched a cop", 1.0)
	else: crime(1, "started a fight", 0.3)
	# their friends get involved
	for q in peds:
		if q != p and q.h.global_position.distance_to(p.h.global_position) < 18.0 and q.state == "walk": _startle(q, p.h.global_position)

func melee_at(at: Vector3, f: Vector3, dmg: float, heavy: bool) -> void:
	if g.pz and g.pz.mode == "boss":
		var bh = g.pz.boss_ray(at - f * 1.2, at + f * 0.6)
		if not bh.is_empty(): g.pz.boss_hit(bh.node, dmg); g.au.sfx("punch", at, 0.0); return
	var best = null; var bd = 1.35
	for p in peds:
		if p.state == "dead": continue
		var d = (p.h.global_position + Vector3(0, 1.0, 0)).distance_to(at)
		if d < bd: bd = d; best = p
	if best == null: return
	var p = best
	g.au.sfx("punch", at, 0.0, 1.2 if not heavy else 0.85)
	p.hp -= dmg
	if p.hp <= 0.0 or heavy and p.state != "down": knock(p, f, 3.5 if heavy else 2.0)
	else: p.h.flinch(); p.h.global_position += f * 0.25
	if p.hp <= 0.0: _kill(p)
	elif p.state == "walk" or p.state == "flee": _startle(p, g.ppos())
	if p.cop: crime(max(2, g.wanted + 1), "punched a cop", 1.0)
	else: crime(1, "started a fight", 0.3)
	for q in peds:
		if q != p and q.h.global_position.distance_to(at) < 18.0 and q.state == "walk": _startle(q, at)

func ray_ped(a: Vector3, b: Vector3) -> Dictionary:
	var best = {}; var bt = 1e9
	var d = (b - a); var L = d.length(); d = d / max(L, 0.001)
	for p in peds:
		if p.state == "dead": continue
		var feet = p.h.global_position; var top = feet + Vector3(0, 1.75 if p.state != "down" else 0.4, 0)
		var c = feet.lerp(top, 0.5); var tt = (c - a).dot(d)
		if tt < 0.0 or tt > L or tt > bt: continue
		var q = a + d * tt
		# closest point on the body segment
		var seg = top - feet; var u = clampf((q - feet).dot(seg) / seg.length_squared(), 0.0, 1.0)
		var bp = feet + seg * u
		if bp.distance_to(q) < (0.32 if p.state != "down" else 0.5): bt = tt; best = {"ped": p, "pos": q}
	return best

func shoot_ped(p, dmg: float, dir: Vector3) -> void:
	p.hp -= dmg
	if p.hp <= 0.0:
		knock(p, dir, 2.0); _kill(p)
		if p.cop: crime(max(4, g.wanted + 1), "killed a cop", 1.0)
		else: crime(max(3, g.wanted), "shot someone", 0.8)
	else:
		p.h.flinch()
		if p.cop: crime(max(3, g.wanted + 1), "shot a cop", 1.0)
		else: crime(2, "shot someone", 0.7); _startle(p, g.ppos())

func _kill(p) -> void:
	p.state = "dead"; p.timer = 25.0; p.h.knock(999.0)
	if p.cop:
		if randf() < 0.6: g.drop_pickup("ammo", p.h.global_position + Vector3(0.6, 0, 0))
		if randf() < 0.2: g.drop_pickup("armor", p.h.global_position + Vector3(-0.6, 0, 0))
	elif randf() < 0.4: g.drop_cash(p.h.global_position)

func gunshot(at: Vector3) -> void:
	for q in peds:
		if not q.cop and q.state in ["walk", "fight"] and q.h.global_position.distance_to(at) < 45.0:
			q.state = "flee"; q.timer = randf_range(6.0, 10.0); q.flee = at
	crime(1, "fired a gun", 0.35)

func _cop_shoot(p, dist: float) -> void:
	p.shoot_cd = randf_range(0.9, 1.6)
	var tp = g.ppos() + Vector3(0, 1.1, 0)
	var mz = p.h.muzzle_pos()
	if not _los(mz, tp): return
	p.h.aim = true; p.h.fire()
	var acc = clampf(1.0 - dist / 45.0, 0.15, 0.75) * (0.55 if g.P.car else 1.0) * (0.5 if g.P.car and abs(g.P.car.speed) > 15.0 else 1.0)
	var hit = randf() < acc
	var end = tp if hit else tp + Vector3(randf_range(-2, 2), randf_range(-1, 1), randf_range(-2, 2))
	g._tracer(mz, end); g._flash_light(mz, Color(1, 0.75, 0.4), 5.0, 0.06); g.au.sfx("gun_pistol", mz, -2.0)
	if hit:
		if g.P.car: g.P.car.damage(3.0); g._emit("sparks", end, 4)
		else: g.hurt_player(7.0); g.P.h.flinch()

func explosion(p: Vector3) -> void:
	for q in peds:
		var d: float = q.h.global_position.distance_to(p)
		if d < 12.0: knock(q, (q.h.global_position - p).normalized(), 8.0)
		elif d < 45.0 and q.state == "walk": _startle(q, p)
	crime(max(3, g.wanted), "blew up a car", 0.6)

func shockwave(p: Vector3) -> void:
	for q in peds:
		var d: float = q.h.global_position.distance_to(p)
		if d < 24.0: knock(q, (q.h.global_position - p).normalized(), 6.0)

func _car_vs_peds() -> void:
	for car in g.cars:
		var spd: float = car.linear_velocity.length()
		if spd < 3.5: continue
		for p in peds:
			if p.state == "down" or p.state == "dead": continue
			var hp: Vector3 = p.h.global_position
			if hp.distance_squared_to(car.global_position) > 64.0: continue
			var lp: Vector3 = car.global_transform.affine_inverse() * hp
			if abs(lp.x) < car.S.W * 0.5 + 0.35 and abs(lp.z) < car.S.len * 0.5 + 0.35:
				knock(p, car.linear_velocity.normalized() + Vector3(0, 0.3, 0), spd * 0.6)
				p.hp -= spd * 6.0
				if p.hp <= 0.0: _kill(p)
				g.au.sfx("punch", hp, 4.0, 0.7)
				if car == g.P.car:
					g.followers_add(30.0, "hit")
					if p.cop: crime(max(3, g.wanted + 1), "ran over a cop", 1.0)
					else: crime(2, "ran someone over", 0.6)
				for q in peds:
					if q != p and q.state == "walk" and q.h.global_position.distance_to(hp) < 25.0: _startle(q, hp)
	# player on foot hit by a car
	if g.P.car == null and g.mode == "play":
		var pp: Vector3 = g.body.global_position
		for car in g.cars:
			var spd: float = car.linear_velocity.length()
			if spd < 5.0 or car.global_position.distance_squared_to(pp) > 64.0: continue
			var lp: Vector3 = car.global_transform.affine_inverse() * pp
			if abs(lp.x) < car.S.W * 0.5 + 0.3 and abs(lp.z) < car.S.len * 0.5 + 0.3:
				g.P.h.knock(2.0); g.body.velocity = car.linear_velocity * 0.7 + Vector3(0, 4, 0); g.hurt_player(spd * 2.2); g.au.sfx("punch", pp, 4.0, 0.7)

func _peds_tick(dt: float) -> void:
	var cam_pos: Vector3 = g.cam.global_position
	for p in peds.duplicate():
		var h = p.h
		if not is_instance_valid(h): peds.erase(p); continue
		p.timer -= dt; p.hit_cd = max(0.0, p.hit_cd - dt)
		var pos: Vector3 = h.global_position
		match p.state:
			"walk":
				if p.e < 0: _attach(p)
				var e = W.edges[p.e]; var len = float(e.len)
				p.t += p.sp * dt
				var to = W.other(e, p.from)
				if p.t > len - float(W.nodes[to].w) * 0.5 - 1.7:
					var nxt = _choose_next(p.e, to, false)
					if W.roads[int(W.edges[nxt].road)].kind == "hwy": nxt = p.e
					p.from = to if nxt != p.e else to
					if nxt == p.e: p.from = to
					p.e = nxt; p.t = float(W.nodes[p.from].w) * 0.5 + 1.7
				var target = _walk_point(p.e, p.from, p.t, p.side)
				var mv = target - pos; mv.y = 0
				if mv.length() > 6.0: h.global_position = target
				else: h.global_position = pos + mv.limit_length(p.sp * dt * 3.0)
				if mv.length() > 0.02: h.yaw = lerp_angle(h.yaw, atan2(mv.x, mv.z), dt * 8.0)
				h.speed = p.sp
				h.global_position.y = 0.16
			"flee", "chase", "fight":
				var tgt: Vector3 = g.ppos()
				var dir: Vector3
				if p.state == "flee": dir = (pos - p.flee); dir.y = 0; dir = dir.normalized()
				else: dir = (tgt - pos); dir.y = 0
				var dist = dir.length()
				dir = dir.normalized()
				var spd = 5.2 if p.state == "flee" else 4.6
				if p.state != "flee" and dist < 1.2: spd = 0.0
				if p.state == "fight" and dist < 3.0: spd = 2.2 if dist > 1.3 else 0.0   # square up instead of running into you
				var np = pos + dir * spd * dt
				if W.solid_at(np): np = pos + Vector3(dir.z, 0, -dir.x) * spd * dt
				h.global_position = Vector3(np.x, _ground_y(np), np.z); h.speed = spd
				h.yaw = lerp_angle(h.yaw, atan2(dir.x, dir.z), dt * 10.0)
				if p.cop and g.wanted >= 3:
					p.shoot_cd -= dt
					if dist < 14.0: spd = 0.0
					h.yaw = atan2(dir.x, dir.z)
					if p.shoot_cd <= 0.0 and dist < 45.0: _cop_shoot(p, dist)
				elif p.cop: h.aim = false
				if p.state == "fight" and dist < 1.6 and p.hit_cd <= 0.0 and g.P.car == null:
					# wind up, then swing: you can see it coming and back off
					p.hit_cd = randf_range(0.9, 1.5); h.do_punch()
					get_tree().create_timer(0.28).timeout.connect(func():
						if is_instance_valid(h) and p.state == "fight" and h.global_position.distance_to(g.body.global_position) < 1.9:
							g.au.sfx("punch", h.global_position, -2.0); g.hurt_player(8.0); g.shake = max(g.shake, 0.15))
				if p.state == "flee" and p.timer <= 0.0: p.state = "walk"; p.e = -1
				if p.state == "fight" and (p.timer <= 0.0 or dist > 40.0): p.state = "walk"; p.e = -1
				if p.cop and g.wanted == 0: p.state = "flee"; p.flee = tgt; p.timer = 3.0
			"dead":
				if p.fly.length() > 0.1:
					h.global_position += p.fly * dt; p.fly = p.fly.lerp(Vector3.ZERO, clampf(dt * 3.0, 0.0, 1.0))
				h.speed = 0.0; h.down_t = 999.0
				if p.timer <= 0.0: _remove_ped(p); continue
			"down":
				if p.fly.length() > 0.1:
					h.global_position += p.fly * dt; p.fly = p.fly.lerp(Vector3.ZERO, clampf(dt * 3.0, 0.0, 1.0))
					h.global_position.y = max(_ground_y(h.global_position), h.global_position.y + p.fly.y * dt - 4.0 * dt)
				h.speed = 0.0
				if p.timer <= 0.0:
					if p.cop: p.state = "chase"
					else: _startle(p, g.ppos())
		h.tick(dt, cam_pos)

func _ground_y(p: Vector3) -> float:
	var ne: Dictionary = W.nearest_edge(p, true)
	if ne.is_empty(): return 0.0
	var hw = float(W.edges[ne.e].w) * 0.5
	return 0.16 if ne.dist > hw and ne.dist < hw + 3.4 else 0.02

func _attach(p) -> void:
	var ne: Dictionary = W.nearest_edge(p.h.global_position, true)
	if ne.is_empty(): p.e = 0; p.from = int(W.edges[0].a); return
	var e = W.edges[ne.e]
	p.e = ne.e; p.from = int(e.a); p.t = ne.t; p.side = 1.0 if ne.d > 0.0 else -1.0
