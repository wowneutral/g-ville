extends RefCounted
## Backrooms entities (lore: backrooms-wiki). Each returns a dict {node, type, speed, ...}; update() -> "", "caught", "gone".

const HumanS = preload("res://scripts/human.gd")
const Kit = preload("res://scripts/br/kit.gd")
const Anim = preload("res://scripts/pz/animatronic.gd")

static func _glow(c: Color, e = 6.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new(); m.albedo_color = c; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; return m

static func _humanoid(br, robot: String, scl: float, skin = null) -> Node3D:
	var h = HumanS.new(); br.add_child(h); h.setup({"robot": robot, "scale": scl})
	if skin != null:
		var m = StandardMaterial3D.new(); m.albedo_color = skin; m.roughness = 0.6; m.rim_enabled = true; m.rim = 0.4
		for mi in h.find_children("*", "MeshInstance3D", true, false): mi.material_override = m
	return h

static func spawn(tp: String, br, p: Vector3, cfg: Dictionary):
	var a = randf() * TAU; var d = randf_range(22.0, 34.0)
	var pos = p + Vector3(sin(a) * d, 0, cos(a) * d)
	var e = {"type": tp, "speed": 3.8, "t": 0.0, "life": randf_range(50.0, 90.0), "warn": "Something is in here with you. RUN. (Shift)"}
	match tp:
		"shadow":
			e.node = _humanoid(br, "shadow", 1.22); e.speed = 3.9
		"smiler":
			var n = Node3D.new(); br.add_child(n)
			for s in [-1, 1]:
				var eye = MeshInstance3D.new(); var sm = SphereMesh.new(); sm.radius = 0.05; sm.height = 0.1; eye.mesh = sm; eye.material_override = _glow(Color(1, 1, 0.92), 8.0); eye.position = Vector3(s * 0.11, 1.95, 0); n.add_child(eye)
			var grin = MeshInstance3D.new(); var tm = TorusMesh.new(); tm.inner_radius = 0.17; tm.outer_radius = 0.2; grin.mesh = tm; grin.material_override = _glow(Color(1, 1, 0.9), 7.0)
			grin.position = Vector3(0, 1.72, 0); grin.rotation = Vector3(PI / 2, 0, 0); grin.scale = Vector3(1.4, 1, 0.45); n.add_child(grin)
			var teeth = Label3D.new(); teeth.text = "▀▀▀▀▀▀▀"; teeth.font_size = 48; teeth.pixel_size = 0.006; teeth.modulate = Color(2, 2, 1.8); teeth.position = Vector3(0, 1.67, 0.01); n.add_child(teeth)
			e.node = n; e.speed = 5.4; e.dark_only = true; e.warn = "Something is smiling at you in the dark. Find light."
		"hound":
			var h = _humanoid(br, "shadow", 1.1, Color(0.16, 0.14, 0.13)); h.body.rotation.x = 1.35; h.body.position = Vector3(0, -0.25, 0.4)
			e.node = h; e.speed = 6.1; e.crawl = true; e.warn = "A Hound caught your scent. Don't look away — back off slowly or RUN."
			br.g.au.sfx("growl", pos, 6.0, 0.8)
		"faceling":
			var h = _humanoid(br, "", 1.0, Color(0.88, 0.82, 0.76)); h.face_mi.visible = false
			e.node = h; e.speed = 1.8; e.warn = "A Faceling is wandering nearby. Don't let it touch you."
		"skinstealer":
			var h = Anim.new(); br.add_child(h); h.setup("laith", 1.1, true)
			for mi in h.find_children("*", "MeshInstance3D", true, false):
				for si in mi.get_surface_override_material_count():
					var m = mi.get_surface_override_material(si)
					if m is StandardMaterial3D: m.albedo_color = Color(1.0, 0.85, 0.7); m.roughness = 0.55
			h.set_eyes(0.0)
			e.node = h; e.speed = 4.9; e.warn = "A Skin-Stealer is hunting. Do NOT let it reach you."
		"mangled":
			var h = _humanoid(br, "shadow", 1.3, Color(0.07, 0.06, 0.06))
			for j in [h.sh[0], h.sh[1], h.th[0], h.th[1], h.neck]: j.rotation = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
			e.node = h; e.speed = 4.4; e.warn = "The Mangled stepped out of the fog."
		"spider":
			var n = Node3D.new(); br.add_child(n)
			var bm = MeshInstance3D.new(); var sm = SphereMesh.new(); sm.radius = 0.35; sm.height = 0.5; bm.mesh = sm; bm.material_override = Kit.flat(Color(0.05, 0.04, 0.04), 0.4); bm.position.y = 0.45; n.add_child(bm)
			for i in 8:
				var lg = MeshInstance3D.new(); var cm = CylinderMesh.new(); cm.top_radius = 0.025; cm.bottom_radius = 0.015; cm.height = 0.9; lg.mesh = cm; lg.material_override = bm.material_override
				var aa = (i % 4) * 0.45 - 0.7; var s = -1.0 if i < 4 else 1.0
				lg.position = Vector3(s * 0.45, 0.35, aa * 0.5); lg.rotation = Vector3(0, 0, s * 1.0); n.add_child(lg)
			for s in [-1, 1]:
				var ey = MeshInstance3D.new(); var es = SphereMesh.new(); es.radius = 0.04; es.height = 0.08; ey.mesh = es; ey.material_override = _glow(Color(1, 0.1, 0.1)); ey.position = Vector3(s * 0.1, 0.55, 0.32); n.add_child(ey)
			e.node = n; e.speed = 5.2; e.warn = "Clicking in the dark. Spiders."
		"thing":
			var n = Node3D.new(); br.add_child(n)
			var b = MeshInstance3D.new(); var cm = CapsuleMesh.new(); cm.radius = 3.5; cm.height = 40.0; b.mesh = cm; b.material_override = Kit.flat(Color(0.01, 0.012, 0.015), 0.3); b.rotation.x = PI / 2; n.add_child(b)
			for s in [-1, 1]:
				var ey = MeshInstance3D.new(); var es = SphereMesh.new(); es.radius = 0.6; es.height = 1.2; ey.mesh = es; ey.material_override = _glow(Color(0.7, 1, 0.9), 5.0); ey.position = Vector3(s * 1.6, 1.2, 17.5); n.add_child(ey)
			pos.y = br.BASE.y + br.cfg.get("water_y", 0.0) - 60.0
			e.node = n; e.speed = 7.5; e.swim = true; e.water_only = true; e.warn = "Something HUGE is rising from the abyss. Get out of the water."
		"lurker":
			var n = Node3D.new(); br.add_child(n)
			var hd = MeshInstance3D.new(); var sm = SphereMesh.new(); sm.radius = 0.7; sm.height = 1.8; hd.mesh = sm; hd.material_override = Kit.flat(Color(0.75, 0.55, 0.9), 0.3, 0.0, 0.6); n.add_child(hd)
			for i in 6:
				var tn = MeshInstance3D.new(); var cm = CylinderMesh.new(); cm.top_radius = 0.08; cm.bottom_radius = 0.02; cm.height = 1.8; tn.mesh = cm; tn.material_override = hd.material_override
				var aa = TAU * i / 6.0; tn.position = Vector3(sin(aa) * 0.4, -1.4, cos(aa) * 0.4); n.add_child(tn)
			pos.y = p.y + 4.0
			e.node = n; e.speed = 2.6; e.fly = true; e.sanity_only = true; e.warn = "A Memory Lurker drifts closer. It feeds on memories."
		"mimic":
			var n = AudioStreamPlayer3D.new(); br.add_child(n); n.stream = br.g.au._stream("laugh", false); n.unit_size = 6.0
			e.node = n; e.speed = 2.0; e.invisible = true; e.harmless = true; e.warn = "Someone is copying your footsteps..."
		_:
			return null
	e.node.global_position = pos
	return e

static func update(e: Dictionary, dt: float, br, p: Vector3) -> String:
	e.t += dt
	var n: Node3D = e.node
	var ep = n.global_position
	if e.t > e.life and ep.distance_to(p) > 20.0: return "gone"
	var to = p - ep
	if not e.get("fly", false) and not e.get("swim", false): to.y = 0
	var dist = to.length(); var dir = to.normalized() if dist > 0.01 else Vector3.ZERO
	var spd: float = e.speed
	if e.get("dark_only", false):
		var lit = br.flash.light_energy > 0.1 and (-br.g.cam.global_transform.basis.z).dot(-dir) > 0.85
		var fl = RenderingServer.global_shader_parameter_get("br_flicker")
		if lit or (fl > 0.5 and br.light_pts.size() > 0 and br.light_pts[0][0].distance_to(ep) < 7.0): spd = -2.5
	if e.get("water_only", false):
		var wy = br.BASE.y + br.cfg.get("water_y", 0.0)
		if p.y > wy - 1.0: spd = -3.0
	if e.get("mimic_phase", 0.0) == 0.0 and e.type == "mimic":
		var aa = e.t * 0.7; n.global_position = p + Vector3(sin(aa) * 9.0, 1.0, cos(aa) * 9.0)
		var nd: AudioStreamPlayer3D = n
		if not nd.playing and randf() < dt * 0.3: nd.pitch_scale = randf_range(0.6, 0.9); nd.play()
		return ""
	# stalk: wander until it sees or hears you, then hunt
	if not e.get("hunt", false) and e.type not in ["lurker", "thing"]:
		var los = false
		if dist < 22.0:
			var lq = PhysicsRayQueryParameters3D.create(ep + Vector3(0, 1.5, 0), p + Vector3(0, 1.5, 0)); lq.exclude = [br.g.body.get_rid()]
			los = br.g.get_world_3d().direct_space_state.intersect_ray(lq).is_empty()
		var loud = Input.is_action_pressed("sprint") and dist < 14.0
		if dist < 7.0 or (los and dist < 18.0) or loud or e.t > 45.0:
			e.hunt = true; br.g.au.sfx("sting", null, -3.0); br.g.au.sfx("growl", ep, 2.0, randf_range(0.6, 0.9))
		else:
			if not e.has("wdir") or fmod(e.t, 4.0) < dt: var wa = randf() * TAU; e.wdir = Vector3(sin(wa), 0, cos(wa)).lerp(dir, 0.35).normalized()
			dir = e.wdir; spd *= 0.4
	var np = ep + dir * spd * dt
	if not e.get("fly", false) and not e.get("swim", false):
		var q = PhysicsRayQueryParameters3D.create(ep + Vector3(0, 0.8, 0), ep + Vector3(0, 0.8, 0) + dir * 0.9); q.exclude = [br.g.body.get_rid()]
		var hit = br.g.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var side = Vector3(dir.z, 0, -dir.x) * (1.0 if int(e.t / 3.0) % 2 == 0 else -1.0)
			np = ep + side * abs(spd) * dt
		var dq = PhysicsRayQueryParameters3D.create(np + Vector3(0, 1.5, 0), np + Vector3(0, -6, 0)); dq.exclude = [br.g.body.get_rid()]
		var g2 = br.g.get_world_3d().direct_space_state.intersect_ray(dq)
		if not g2.is_empty(): np.y = g2.position.y
	n.global_position = np
	if dist > 0.1: n.rotation.y = atan2(dir.x, dir.z) if spd >= 0 else atan2(-dir.x, -dir.z)
	if n.has_method("tick"):
		n.speed = abs(spd) * (0.6 if e.get("crawl", false) else 1.0); n.yaw = n.rotation.y; n.tick(dt, br.g.cam.global_position)
	if e.type == "lurker":
		n.position.y += sin(e.t * 1.5) * dt
		if dist < 2.5: br.sanity = max(0.0, br.sanity - dt * 18.0)
		return ""
	if e.get("harmless", false): return ""
	var reach = 1.3 if e.type != "thing" else 9.0
	if dist < reach and spd > 0.0: return "caught"
	return ""
