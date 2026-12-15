extends Node3D
## The Backrooms (Level 0): infinite procedural yellow maze reached by noclipping. Find the EXIT, avoid the entity.

const BASE = Vector3(0, -800, 0)
const CHUNK = 24.0
const CELL = 4.0
const H = 3.2
var g
var active = false
var chunks = {}
var mats = {}
var lights = []
var env: Environment
var exit_pos = Vector3.ZERO
var exit_node: Node3D
var entity = null
var ent_t = 0.0
var t = 0.0
var hum: AudioStreamPlayer
var return_pos = Vector3.ZERO
var overlay: ColorRect
var caught_t = 0.0

func setup(game) -> void:
	g = game
	var wall = ShaderMaterial.new(); wall.shader = Shader.new()
	wall.shader.code = """shader_type spatial;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 uv = vec2(wp.x + wp.z, wp.y);
	float stripe = step(0.5, fract(uv.x * 2.2));
	float diamond = smoothstep(0.42, 0.5, abs(fract(uv.x * 4.0 + uv.y * 4.0) - 0.5) + abs(fract(uv.x * 4.0 - uv.y * 4.0) - 0.5) - 0.45);
	vec3 base = mix(vec3(0.78, 0.72, 0.42), vec3(0.72, 0.66, 0.36), stripe * 0.6 + diamond * 0.3);
	float stain = smoothstep(0.55, 0.75, texture(noise_tex, wp.xz * 0.05 + wp.y * 0.08).r);
	base = mix(base, base * vec3(0.62, 0.55, 0.35), stain * smoothstep(1.6, 0.0, wp.y + 800.0));
	base *= mix(0.82, 1.0, smoothstep(0.0, 0.25, wp.y + 800.0));
	ALBEDO = base; ROUGHNESS = 0.92;
}"""
	wall.set_shader_parameter("noise_tex", g.W.noise_tex)
	mats.wall = wall
	var carpet = ShaderMaterial.new(); carpet.shader = Shader.new()
	carpet.shader.code = """shader_type spatial;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_nrm : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec3 wp;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	float n = texture(noise_tex, wp.xz * 1.7).r; float m = texture(noise_tex, wp.xz * 0.04).r;
	vec3 c = mix(vec3(0.5, 0.42, 0.24), vec3(0.42, 0.35, 0.2), n);
	c = mix(c, vec3(0.3, 0.25, 0.14), smoothstep(0.6, 0.8, m) * 0.7);
	ALBEDO = c; ROUGHNESS = 0.97; NORMAL_MAP = texture(noise_nrm, wp.xz * 2.0).rgb; NORMAL_MAP_DEPTH = 0.6;
}"""
	carpet.set_shader_parameter("noise_tex", g.W.noise_tex); carpet.set_shader_parameter("noise_nrm", g.W.noise_nrm)
	mats.carpet = carpet
	var ceil = ShaderMaterial.new(); ceil.shader = Shader.new()
	ceil.shader.code = """shader_type spatial;
global uniform float br_flicker;
varying vec3 wp;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 c = fract(wp.xz / 1.2); float grid = step(0.04, c.x) * step(0.04, c.y);
	vec2 big = fract(wp.xz / 4.8); vec2 id = floor(wp.xz / 4.8);
	float panel = step(0.25, big.x) * step(big.x, 0.75) * step(0.375, big.y) * step(big.y, 0.625);
	float hsh = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
	float on = step(0.12, hsh) * mix(1.0, br_flicker, step(0.9, hsh));
	ALBEDO = mix(vec3(0.62, 0.6, 0.5) * mix(0.75, 1.0, grid), vec3(1.0), panel);
	EMISSION = vec3(1.0, 0.97, 0.82) * panel * on * 3.5;
	ROUGHNESS = 0.9;
}"""
	mats.ceil = ceil
	RenderingServer.global_shader_parameter_add("br_flicker", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.05, 0.045, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.85, 0.78, 0.5); env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.05
	env.fog_enabled = true; env.fog_light_color = Color(0.62, 0.56, 0.32); env.fog_density = 0.035; env.fog_sky_affect = 0.0
	env.ssao_enabled = true; env.ssao_intensity = 2.5; env.ssao_radius = 1.2
	env.glow_enabled = true; env.glow_intensity = 0.6; env.glow_bloom = 0.0; env.glow_hdr_threshold = 1.0
	env.adjustment_enabled = true; env.adjustment_saturation = 0.85; env.adjustment_contrast = 1.05
	for i in 6:
		var l = OmniLight3D.new(); l.light_color = Color(1, 0.95, 0.78); l.omni_range = 9.0; l.light_energy = 1.6; l.shadow_enabled = i < 2; l.visible = false; add_child(l); lights.append(l)
	hum = AudioStreamPlayer.new(); hum.stream = g.au._stream("hum", true); hum.volume_db = -80; add_child(hum)
	overlay = ColorRect.new(); overlay.set_anchors_preset(Control.PRESET_FULL_RECT); overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm = ShaderMaterial.new(); sm.shader = Shader.new()
	sm.shader.code = """shader_type canvas_item;
uniform sampler2D s : hint_screen_texture, filter_linear;
uniform float amount = 0.0;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment(){
	vec2 uv = SCREEN_UV;
	float wob = sin(uv.y * 200.0 + TIME * 30.0) * 0.0007 * (1.0 + amount * 8.0);
	vec3 c = vec3(texture(s, uv + vec2(wob + 0.0015 + amount * 0.01, 0)).r, texture(s, uv + vec2(wob, 0)).g, texture(s, uv - vec2(0.0015 + amount * 0.01, 0)).b);
	float n = h(uv * vec2(800.0, 450.0) + TIME);
	c = mix(c, vec3(n), 0.06 + amount * 0.6);
	float vig = smoothstep(0.95, 0.35, length(uv - 0.5));
	c *= mix(0.55, 1.0, vig);
	COLOR = vec4(c, 1.0);
}"""
	overlay.material = sm; overlay.visible = false
	g.hud.add_child(overlay); g.hud.move_child(overlay, 0)

func enter(from: Vector3) -> void:
	if active: return
	active = true; return_pos = from; t = 0.0; ent_t = 0.0; caught_t = 0.0
	g.au.sfx("whoosh", null, 0.0, 0.6); g.au.sfx("static", null, -6.0)
	g.hud.flash(Color(1, 1, 0.8), 0.9)
	_clear_chunks()
	var start = BASE + Vector3(2, 0.1, 2)
	g.body.global_position = start; g.body.velocity = Vector3.ZERO
	var a = randf() * TAU; exit_pos = BASE + Vector3(round(sin(a) * 70.0 / CELL) * CELL + 2, 0, round(cos(a) * 70.0 / CELL) * CELL + 2)
	_update_chunks(start)
	g.cam.environment = env
	g.E.enter_interior()
	for l in lights: l.visible = true
	hum.volume_db = -8; hum.play()
	overlay.visible = true
	g.au.set_radio(false)
	g.hud.center("LEVEL 0", "You noclipped out of reality. Find the EXIT.", Color(0.95, 0.9, 0.6), 5.0, false)
	g.hud.feed("guys glenn just fell through the floor at %s and hasn't come back" % g.W.district_at(from).capitalize(), "laith")
	if g.wanted > 0: g.set_wanted(0)

func leave(caught := false) -> void:
	active = false
	_clear_chunks()
	if entity: entity.queue_free(); entity = null
	g.cam.environment = null
	g.E.exit_interior()
	for l in lights: l.visible = false
	hum.stop(); overlay.visible = false
	var p = return_pos
	var ne = g.W.nearest_edge(p, true)
	if not ne.is_empty():
		var e = g.W.edges[ne.e]; var A = g.W.node_pos(int(e.a)); var d = g.W.edge_dir(e)
		p = A + d * ne.t + Vector3(-d.z, 0, d.x) * (float(e.w) * 0.5 + 1.7) * (1.0 if ne.d > 0 else -1.0)
	g.body.global_position = p + Vector3(0, 1.0, 0); g.body.velocity = Vector3.ZERO
	g.hud.flash(Color(1, 1, 1), 0.9)
	if caught:
		g.P.hp = 20.0
		g.hud.center("YOU WOKE UP", "...on the sidewalk. What was that thing?", Color(1, 0.4, 0.3), 4.0, true)
	else:
		g.add_money(1000)
		g.hud.center("ESCAPED THE BACKROOMS", "+$1,000", Color(0.95, 0.9, 0.6), 4.0, true)
		if not g.save.has("backrooms"): g.save.backrooms = 0
		g.save.backrooms += 1; g.write_save()
	g.ai.populate(true)

func _clear_chunks() -> void:
	for k in chunks: chunks[k].queue_free()
	chunks.clear()
	if exit_node: exit_node.queue_free(); exit_node = null

func _wall_at(i: int, j: int, horizontal: bool) -> bool:
	# deterministic maze edges; keep the start room open
	if abs(i) <= 1 and abs(j) <= 1: return false
	var h = hash(Vector3i(i, j, 1 if horizontal else 0))
	return (h % 100) < 34

func _update_chunks(p: Vector3) -> void:
	var cx = floori((p.x - BASE.x) / CHUNK); var cz = floori((p.z - BASE.z) / CHUNK)
	var want = {}
	for dx in range(-2, 3):
		for dz in range(-2, 3): want[Vector2i(cx + dx, cz + dz)] = true
	for k in chunks.keys():
		if not want.has(k): chunks[k].queue_free(); chunks.erase(k)
	for k in want:
		if not chunks.has(k): chunks[k] = _build_chunk(k)
	if exit_node == null and p.distance_to(exit_pos) < 60.0: _build_exit()

func _build_chunk(k: Vector2i) -> Node3D:
	var n = StaticBody3D.new(); add_child(n)
	var o = BASE + Vector3(k.x * CHUNK, 0, k.y * CHUNK)
	var fl = MeshInstance3D.new(); var pm = PlaneMesh.new(); pm.size = Vector2(CHUNK, CHUNK); fl.mesh = pm; fl.material_override = mats.carpet; fl.position = o + Vector3(CHUNK * 0.5, 0, CHUNK * 0.5); n.add_child(fl)
	var ce = MeshInstance3D.new(); var cm = PlaneMesh.new(); cm.size = Vector2(CHUNK, CHUNK); cm.flip_faces = true; ce.mesh = cm; ce.material_override = mats.ceil; ce.position = o + Vector3(CHUNK * 0.5, H, CHUNK * 0.5); n.add_child(ce)
	var cs = CollisionShape3D.new(); var bx = BoxShape3D.new(); bx.size = Vector3(CHUNK, 1, CHUNK); cs.shape = bx; cs.position = o + Vector3(CHUNK * 0.5, -0.5, CHUNK * 0.5); n.add_child(cs)
	var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cells = int(CHUNK / CELL)
	for a in cells:
		for b in cells:
			var i = k.x * cells + a; var j = k.y * cells + b
			var c0 = o + Vector3(a * CELL, 0, b * CELL)
			if _wall_at(i, j, true): _wall(st, n, c0, c0 + Vector3(CELL, 0, 0))
			if _wall_at(i, j, false): _wall(st, n, c0, c0 + Vector3(0, 0, CELL))
			if hash(Vector3i(i, j, 7)) % 100 < 6: _pillar(st, n, c0 + Vector3(CELL * 0.5, 0, CELL * 0.5))
	st.generate_normals()
	var wm = MeshInstance3D.new(); wm.mesh = st.commit(); wm.material_override = mats.wall; n.add_child(wm)
	return n

func _wall(st: SurfaceTool, body: StaticBody3D, a: Vector3, b: Vector3) -> void:
	var d = (b - a).normalized(); var nrm = Vector3(-d.z, 0, d.x) * 0.1
	var pts = [a - nrm, b - nrm, b + nrm, a + nrm]
	for q in [[0, 1], [2, 3], [1, 2], [3, 0]]:
		var p0 = pts[q[0]]; var p1 = pts[q[1]]
		for v in [p0, p1, p1 + Vector3(0, H, 0), p0, p1 + Vector3(0, H, 0), p0 + Vector3(0, H, 0)]: st.add_vertex(v)
	var cs = CollisionShape3D.new(); var bx = BoxShape3D.new(); bx.size = Vector3(a.distance_to(b) + 0.2, H, 0.2)
	cs.shape = bx; cs.position = (a + b) * 0.5 + Vector3(0, H * 0.5, 0); cs.rotation.y = atan2(d.x, d.z) + PI / 2; body.add_child(cs)

func _pillar(st: SurfaceTool, body: StaticBody3D, c: Vector3) -> void:
	var s = 0.35
	var P = [c + Vector3(-s, 0, -s), c + Vector3(s, 0, -s), c + Vector3(s, 0, s), c + Vector3(-s, 0, s)]
	for i in 4:
		var p0 = P[i]; var p1 = P[(i + 1) % 4]
		for v in [p0, p1 + Vector3(0, H, 0), p1, p0, p0 + Vector3(0, H, 0), p1 + Vector3(0, H, 0)]: st.add_vertex(v)
	var cs = CollisionShape3D.new(); var bx = BoxShape3D.new(); bx.size = Vector3(s * 2, H, s * 2); cs.shape = bx; cs.position = c + Vector3(0, H * 0.5, 0); body.add_child(cs)

func _build_exit() -> void:
	exit_node = Node3D.new(); add_child(exit_node); exit_node.global_position = exit_pos
	var door = MeshInstance3D.new(); var bm = BoxMesh.new(); bm.size = Vector3(1.2, 2.2, 0.12); door.mesh = bm; door.position.y = 1.1
	var m = StandardMaterial3D.new(); m.albedo_color = Color(0.35, 0.3, 0.25); m.roughness = 0.6; door.material_override = m; exit_node.add_child(door)
	var l = Label3D.new(); l.text = "EXIT"; l.font_size = 64; l.pixel_size = 0.006; l.modulate = Color(0.3, 1.6, 0.4); l.position = Vector3(0, 2.55, 0); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; exit_node.add_child(l)
	var lt = OmniLight3D.new(); lt.light_color = Color(0.3, 1, 0.4); lt.light_energy = 2.0; lt.omni_range = 6.0; lt.position.y = 2.3; exit_node.add_child(lt)

func _spawn_entity() -> void:
	var HumanS = preload("res://scripts/human.gd")
	entity = HumanS.new(); add_child(entity)
	entity.setup({"robot": "shadow", "scale": 1.25})
	var p = g.body.global_position; var a = randf() * TAU
	entity.global_position = Vector3(p.x + sin(a) * 30.0, BASE.y, p.z + cos(a) * 30.0)
	g.au.sfx("growl", entity.global_position, 4.0)
	g.hud.help("Something is in here with you. RUN. (Shift)", 3.0)

func tick(dt: float) -> void:
	if not active: return
	t += dt
	var p = g.body.global_position
	_update_chunks(p)
	# flicker
	var fl = 1.0 if fmod(t * 7.3, 1.0) > 0.08 else 0.2
	RenderingServer.global_shader_parameter_set("br_flicker", fl)
	# nearest light panels
	var base = Vector3(floor((p.x) / 4.8) * 4.8 + 2.4, BASE.y + H - 0.3, floor((p.z) / 4.8) * 4.8 + 2.4)
	var idx = 0
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			if idx >= lights.size(): break
			if abs(dx) + abs(dz) > 1 and idx >= 4: continue
			lights[idx].global_position = base + Vector3(dx * 4.8, 0, dz * 4.8); lights[idx].light_energy = 1.4 * (fl if idx == 5 else 1.0); idx += 1
	if p.y < BASE.y - 20.0: g.body.global_position = BASE + Vector3(2, 1, 2)
	if p.distance_to(exit_pos) < 1.6: leave(false); return
	ent_t += dt
	if entity == null and ent_t > 35.0: _spawn_entity()
	if entity:
		var ep = entity.global_position; var dir = p - ep; dir.y = 0
		var d = dir.length()
		dir = dir.normalized()
		var spd = 4.3
		var np = ep + dir * spd * dt
		# crude wall avoidance: slide
		var q = PhysicsRayQueryParameters3D.create(ep + Vector3(0, 1, 0), np + dir * 0.6 + Vector3(0, 1, 0)); q.exclude = [g.body.get_rid()]
		var hit = g.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty(): np = ep + Vector3(dir.z, 0, -dir.x) * spd * dt * (1.0 if hash(int(t)) % 2 == 0 else -1.0)
		entity.global_position = np; entity.yaw = atan2(dir.x, dir.z); entity.speed = spd
		entity.tick(dt, g.cam.global_position)
		overlay.material.set_shader_parameter("amount", clampf(1.0 - d / 14.0, 0.0, 1.0) * 0.6)
		if d < 1.3:
			caught_t += dt
			if caught_t > 0.2:
				g.au.sfx("scream1", null, 6.0); g.shake = 1.2
				leave(true)
	else:
		overlay.material.set_shader_parameter("amount", 0.0)
