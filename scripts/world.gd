extends Node3D
## Builds Gainesville from assets/world.json (roads, buildings, trees, lights, landmarks).

const CH = 256.0
var D: Dictionary
var nodes: Array = []
var edges: Array = []
var roads: Array = []
var spot: Dictionary = {}
var waters: Array = []
var sigs: Array = []
var lamps: Array = []
var noise_tex: NoiseTexture2D
var noise_nrm: NoiseTexture2D
var M = {}
var lamp_head_mat: StandardMaterial3D
var sig_lens_mm: Array = []   # [MultiMesh, [sig indices]]
var landmarks = []
var clock_hands = []
var ramps = []
var body_static: StaticBody3D
var _sb = {}
func _sbody(p: Vector3) -> StaticBody3D:
	if not OSM: return body_static
	var k = Vector2i(floori(p.x / 256.0), floori(p.z / 256.0))
	if not _sb.has(k): var b = StaticBody3D.new(); b.name = "S_%d_%d" % [k.x, k.y]; _sb[k] = b
	return _sb[k]
var rng = RandomNumberGenerator.new()
var _last_night = -1.0
var OSM = false
var loading_cb: Callable
var tower_pos = Vector3(-330, 49.5, 110)
var BX0 = -900.0
var BZ0 = -790.0
var BX1 = 790.0
var BZ1 = 980.0
var _eh = {}
const EHC = 64.0
var astar: AStar2D

func _mk_noise(normal: bool, freq: float) -> NoiseTexture2D:
	var t = NoiseTexture2D.new(); t.width = 512; t.height = 512; t.seamless = true
	var n = FastNoiseLite.new(); n.frequency = freq; n.fractal_octaves = 5; n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	t.noise = n
	if normal: t.as_normal_map = true; t.bump_strength = 6.0
	t.generate_mipmaps = true
	return t

func _smat(shader_path: String, params = {}) -> ShaderMaterial:
	var m = ShaderMaterial.new(); m.shader = load(shader_path)
	for k in params: m.set_shader_parameter(k, params[k])
	return m

func build() -> void:
	rng.seed = 7
	D = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world.json"))
	nodes = D.nodes; edges = D.edges; roads = D.roads; spot = D.spot; waters = D.waters; sigs = D.sigs; lamps = D.lamps
	noise_tex = _mk_noise(false, 0.02); noise_nrm = _mk_noise(true, 0.03)
	RenderingServer.global_shader_parameter_add("night", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	RenderingServer.global_shader_parameter_add("wetness", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.4)
	M.road = _smat("res://shaders/road.gdshader", {noise_tex = noise_tex, noise_nrm = noise_nrm})
	M.concrete = _smat("res://shaders/concrete.gdshader", {cement_tex = load("res://tex/cement.webp"), noise_tex = noise_tex})
	M.facade = _smat("res://shaders/facade.gdshader", {brick_albedo = load("res://tex/brick_albedo.jpg"), brick_normal = load("res://tex/brick_normal.jpg"), noise_tex = noise_tex})
	M.ground = _smat("res://shaders/ground.gdshader", {grass_tex = load("res://tex/pbr/Grass004/albedo.jpg") if ResourceLoader.exists("res://tex/pbr/Grass004/albedo.jpg") else load("res://tex/grass.webp"), grass_nrm = load("res://tex/pbr/Grass004/normal.jpg"), litter_tex = load("res://tex/pbr/Ground037/albedo.jpg"), sand_tex = load("res://tex/sand.jpg"), noise_tex = noise_tex, noise_nrm = noise_nrm})
	M.water = _smat("res://shaders/water.gdshader", {noise_nrm = noise_nrm})
	M.metal = _std(Color(0.32, 0.34, 0.36), 0.45, 0.7)
	M.dark = _std(Color(0.06, 0.06, 0.07), 0.6, 0.3)
	M.bark = _std(Color(0.28, 0.22, 0.17), 0.95, 0.0); M.bark.normal_enabled = true; M.bark.normal_texture = noise_nrm; M.bark.uv1_scale = Vector3(1, 4, 1)
	M.palmbark = _std(Color(0.42, 0.36, 0.28), 0.95, 0.0); M.palmbark.normal_enabled = true; M.palmbark.normal_texture = noise_nrm; M.palmbark.uv1_scale = Vector3(2, 10, 1)
	M.shingle = _std(Color(0.3, 0.27, 0.26), 0.9, 0.0); M.shingle.normal_enabled = true; M.shingle.normal_texture = noise_nrm; M.shingle.uv1_triplanar = true; M.shingle.uv1_scale = Vector3(0.5, 2, 0.5)
	if ResourceLoader.exists("res://tex/pbr/RoofingTiles013A/albedo.jpg"):
		M.shingle.albedo_texture = load("res://tex/pbr/RoofingTiles013A/albedo.jpg"); M.shingle.normal_texture = load("res://tex/pbr/RoofingTiles013A/normal.jpg"); M.shingle.normal_scale = 0.8
		M.shingle.albedo_color = Color(1.35, 1.25, 1.2); M.shingle.uv1_scale = Vector3(0.3, 0.3, 0.3); M.shingle.roughness = 0.85
	M.white = _std(Color(0.93, 0.91, 0.86), 0.7, 0.0)
	M.brick = _std(Color(1, 1, 1), 0.9, 0.0); M.brick.albedo_texture = load("res://tex/brick_albedo.jpg"); M.brick.normal_enabled = true; M.brick.normal_texture = load("res://tex/brick_normal.jpg"); M.brick.uv1_triplanar = true; M.brick.uv1_scale = Vector3(0.28, 0.28, 0.28); M.brick.albedo_color = Color(1.15, 0.9, 0.82); M.brick.normal_scale = 0.6
	body_static = StaticBody3D.new(); body_static.name = "Static"
	OSM = D.get("osm", false)
	if D.has("bounds"): BX0 = float(D.bounds[0]); BZ0 = float(D.bounds[1]); BX1 = float(D.bounds[2]); BZ1 = float(D.bounds[3])
	_edge_hash_init()
	if D.get("osm", false): M.ground.set_shader_parameter("prairie_z", 99999.0)
	var t0 = Time.get_ticks_msec()
	var stages = [_ground, _roads, _grid_init]
	if OSM: stages.append(_osm_buildings)
	else: stages.append_array([_frontage, _buildings, _houses])
	stages.append_array([_props, _parking, _water])
	if not OSM: stages.append(_street_trees)
	stages.append_array([_trees, _lamps, _signals, _landmarks, _ramps, _boundary])
	for f in stages:
		await get_tree().process_frame   # keep the window responsive while the city builds
		if loading_cb.is_valid(): loading_cb.call(f.get_method())
		var ts = Time.get_ticks_msec(); f.call()
		if OS.is_debug_build(): print("  world.", f.get_method(), " ", Time.get_ticks_msec() - ts, " ms")
	add_child(body_static)
	for k in _sb: add_child(_sb[k])
	print("world built in ", Time.get_ticks_msec() - t0, " ms")

func _std(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m = StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal; return m

func _col_box(pos: Vector3, size: Vector3, rot = 0.0) -> void:
	var cs = CollisionShape3D.new(); var b = BoxShape3D.new(); b.size = size; cs.shape = b
	cs.position = pos; cs.rotation.y = rot; _sbody(pos).add_child(cs)

# ---------------------------------------------------------------- ground
func _ground() -> void:
	var c = Vector3((BX0 + BX1) * 0.5, 0, (BZ0 + BZ1) * 0.5); var sz = max(BX1 - BX0, BZ1 - BZ0) + 3000.0
	var mi = MeshInstance3D.new(); var pm = PlaneMesh.new(); pm.size = Vector2(sz, sz); pm.subdivide_width = 16; pm.subdivide_depth = 16
	mi.mesh = pm; mi.material_override = M.ground; mi.position = c; add_child(mi)
	_col_box(c + Vector3(0, -1, 0), Vector3(sz, 2, sz))

# ---------------------------------------------------------------- roads
func node_pos(i: int) -> Vector3: return Vector3(nodes[i].x, 0, nodes[i].z)

func _quad(st: SurfaceTool, p: Array, uv: Array, uv2: Vector2, col: Color, n = Vector3.UP) -> void:
	for k in [0, 2, 1, 0, 3, 2]:
		st.set_color(col); st.set_uv(uv[k]); st.set_uv2(uv2); st.set_normal(n); st.add_vertex(p[k])

func _roads() -> void:
	var st: SurfaceTool; var sw: SurfaceTool
	for e in edges:
		var R = roads[int(e.road)]
		var A = node_pos(int(e.a)); var B = node_pos(int(e.b))
		var cm = (A + B) * 0.5; st = _stk("road", cm.x, cm.z); sw = _stk("walk", cm.x, cm.z)
		var d = (B - A).normalized(); var side = Vector3(-d.z, 0, d.x)
		var ta = float(nodes[int(e.a)].w) * 0.5; var tb = float(nodes[int(e.b)].w) * 0.5
		var p0 = A + d * ta; var p1 = B - d * tb; var L = p0.distance_to(p1)
		if L < 0.5: continue
		var hw = float(e.w) * 0.5; var lanes = float(R.lanes)
		var kind = 0.0
		if R.kind == "local": kind = 0.25
		elif R.kind == "hwy": kind = 0.5
		var col = Color(kind, 1.0 if nodes[int(e.a)].light else 0.0, 1.0 if nodes[int(e.b)].light else 0.0)
		var y = 0.03
		_quad(st, [p0 - side * hw + Vector3(0, y, 0), p0 + side * hw + Vector3(0, y, 0), p1 + side * hw + Vector3(0, y, 0), p1 - side * hw + Vector3(0, y, 0)],
			[Vector2(-hw, 0), Vector2(hw, 0), Vector2(hw, L), Vector2(-hw, L)], Vector2(lanes, L), col)
		if R.kind == "hwy": continue
		# sidewalks + curbs on both sides
		for s in [-1.0, 1.0]:
			var o0 = side * s * hw; var o1 = side * s * (hw + 3.4)
			var h = Vector3(0, 0.16, 0)
			var q0 = p0 + o0; var q1 = p1 + o0; var r0 = p0 + o1; var r1 = p1 + o1
			_quad(sw, [q0 + h, r0 + h, r1 + h, q1 + h] if s > 0 else [r0 + h, q0 + h, q1 + h, r1 + h], [Vector2(0, 0), Vector2(3.4, 0), Vector2(3.4, L), Vector2(0, L)], Vector2.ZERO, Color.WHITE)
			_quad(sw, [q0, q0 + h, q1 + h, q1] if s < 0 else [q1, q1 + h, q0 + h, q0], [Vector2(0, 0), Vector2(0, 0.16), Vector2(L, 0.16), Vector2(L, 0)], Vector2.ZERO, Color.WHITE, -side * s)
			var mid = (p0 + p1) * 0.5 + side * s * (hw + 1.7)
			_col_box(mid + Vector3(0, 0.08, 0), Vector3(3.4, 0.16, L), atan2(d.x, d.z))
	# intersections
	for i in nodes.size():
		var n = nodes[i]; var w = float(n.w)
		if w < 1.0: continue
		var c = node_pos(i) + Vector3(0, 0.035, 0); var dir = Vector3(1, 0, 0)
		st = _stk("road", c.x, c.z); sw = _stk("walk", c.x, c.z)
		if n.e.size() > 0:
			var e0 = edges[int(n.e[0])]; dir = Vector3(float(e0.dx), 0, float(e0.dz)).normalized()
		var sd = Vector3(-dir.z, 0, dir.x); var h = w * 0.5
		_quad(st, [c - dir * h - sd * h, c - dir * h + sd * h, c + dir * h + sd * h, c + dir * h - sd * h], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector2(1, 1), Color(0.75, 0, 0))
		if n.get("bend", false): continue
		# corner sidewalk pads
		for a in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			var cc = node_pos(i) + dir * a.x * (h + 1.7) + sd * a.y * (h + 1.7) + Vector3(0, 0.16, 0)
			_quad(sw, [cc - dir * 1.7 - sd * 1.7, cc - dir * 1.7 + sd * 1.7, cc + dir * 1.7 + sd * 1.7, cc + dir * 1.7 - sd * 1.7], [Vector2(0, 0), Vector2(3.4, 0), Vector2(3.4, 3.4), Vector2(0, 3.4)], Vector2.ZERO, Color.WHITE)
	_flush("road", M.road, 1300.0, false)
	_flush("walk", M.concrete, 800.0, false, false)

# ---------------------------------------------------------------- buildings
const STYLE = {"brick": 0, "brick2": 1, "glass": 2, "glass2": 3, "stucco": 4, "stucco2": 5, "apt": 6, "store": 7, "house": 8, "house2": 8, "house3": 8}
const SCOL = {"brick": Color(0.8, 0.62, 0.55), "brick2": Color(1.0, 0.78, 0.6), "glass": Color(0.22, 0.32, 0.4), "glass2": Color(0.42, 0.5, 0.55), "stucco": Color(0.9, 0.86, 0.76), "stucco2": Color(0.86, 0.72, 0.6), "apt": Color(0.78, 0.76, 0.72), "store": Color(0.84, 0.82, 0.78), "house": Color(0.92, 0.9, 0.85), "house2": Color(0.72, 0.8, 0.87), "house3": Color(0.94, 0.87, 0.68)}
var _chunks = {}

func _chunk(x: float, z: float) -> SurfaceTool:
	var k = Vector2i(floori(x / CH), floori(z / CH))
	if not _chunks.has(k):
		var s = SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); _chunks[k] = s
	return _chunks[k]

# generic per-chunk surface tools so everything gets frustum/distance culled instead of one city-wide mesh
var _stc = {}
func _stk(name: String, x: float, z: float) -> SurfaceTool:
	var k = "%s|%d|%d" % [name, floori(x / CH), floori(z / CH)]
	if not _stc.has(k):
		var s = SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); _stc[k] = s
	return _stc[k]

func _flush(name: String, mat: Material, vis = 0.0, shadow = true, tangents = true, normals = false, collide = false) -> void:
	for k in _stc.keys():
		if not k.begins_with(name + "|"): continue
		var st: SurfaceTool = _stc[k]; _stc.erase(k)
		if normals: st.generate_normals(false)
		if tangents: st.generate_tangents()
		var mesh = st.commit()
		if mesh.get_surface_count() == 0: continue
		var m = MeshInstance3D.new(); m.mesh = mesh; m.material_override = mat
		if vis > 0.0: m.visibility_range_end = vis; m.visibility_range_end_margin = 60.0; m.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		if not shadow: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		if collide: _trimesh(mesh)

func _trimesh(mesh: Mesh) -> void:
	var sh: ConcavePolygonShape3D = mesh.create_trimesh_shape()
	if sh == null: return
	sh.backface_collision = true
	var cs = CollisionShape3D.new(); cs.shape = sh
	var c = mesh.get_aabb().get_center(); _sbody(c).add_child(cs)

func _box_faces(st: SurfaceTool, c: Vector3, w: float, d: float, h: float, col: Color, seed: float) -> void:
	var x0 = c.x - w * 0.5; var x1 = c.x + w * 0.5; var z0 = c.z - d * 0.5; var z1 = c.z + d * 0.5; var y0 = c.y; var y1 = c.y + h
	var u2 = Vector2(seed, h)
	_quad(st, [Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1)], [Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)], u2, col, Vector3(0, 0, 1))
	_quad(st, [Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0)], [Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)], u2, col, Vector3(0, 0, -1))
	_quad(st, [Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1)], [Vector2(0, 0), Vector2(d, 0), Vector2(d, h), Vector2(0, h)], u2, col, Vector3(1, 0, 0))
	_quad(st, [Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0)], [Vector2(0, 0), Vector2(d, 0), Vector2(d, h), Vector2(0, h)], u2, col, Vector3(-1, 0, 0))
	_quad(st, [Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0)], [Vector2(0, 0), Vector2(w, 0), Vector2(w, d), Vector2(0, d)], u2, col, Vector3.UP)

func _buildings() -> void:
	for b in D.bld:
		var x = float(b[0]); var z = float(b[1]); var w = float(b[2]); var d = float(b[3]); var h = float(b[4]); var s: String = b[5]
		var col: Color = SCOL[s]; col = col * rng.randf_range(0.88, 1.08); col.a = STYLE[s] / 10.0
		var st = _chunk(x, z)
		_box_faces(st, Vector3(x, 0, z), w, d, h, col, rng.randf())
		# parapet + rooftop units
		var pc = Color(0.55, 0.55, 0.56, 0.4)
		_box_faces(st, Vector3(x, h, z - d * 0.5 + 0.2), w, 0.4, 0.9, pc, 0.0)
		_box_faces(st, Vector3(x, h, z + d * 0.5 - 0.2), w, 0.4, 0.9, pc, 0.0)
		_box_faces(st, Vector3(x - w * 0.5 + 0.2, h, z), 0.4, d, 0.9, pc, 0.0)
		_box_faces(st, Vector3(x + w * 0.5 - 0.2, h, z), 0.4, d, 0.9, pc, 0.0)
		if w > 14 and d > 12:
			for i in rng.randi_range(1, 3):
				_box_faces(st, Vector3(x + rng.randf_range(-w / 4, w / 4), h, z + rng.randf_range(-d / 4, d / 4)), rng.randf_range(2, 4), rng.randf_range(2, 4), rng.randf_range(1.2, 2.4), Color(0.6, 0.6, 0.6, 0.4), 0.0)
		_col_box(Vector3(x, h * 0.5, z), Vector3(w, h, d))

func _houses() -> void:
	var roof = SurfaceTool.new(); roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in D.houses:
		var x = float(b[0]); var z = float(b[1]); var w = float(b[2]); var d = float(b[3]); var h = float(b[4]); var s: String = b[5]
		var col: Color = SCOL[s] * rng.randf_range(0.9, 1.05); col.a = 0.8
		_box_faces(_chunk(x, z), Vector3(x, 0, z), w, d, h, col, rng.randf())
		# gable roof along the longer side
		var rh = rng.randf_range(2.2, 3.4); var ov = 0.6
		var along_x = w >= d
		var L = (w if along_x else d) * 0.5 + ov; var S = (d if along_x else w) * 0.5 + ov
		var ax = Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1); var sx = Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
		var c = Vector3(x, h, z); var top = Vector3(0, rh, 0)
		var a0 = c - ax * L - sx * S; var a1 = c + ax * L - sx * S; var b0 = c - ax * L + sx * S; var b1 = c + ax * L + sx * S
		var r0 = c - ax * L + top; var r1 = c + ax * L + top
		var n1 = (top - (-sx * S)).cross(ax).normalized()
		if n1.y < 0: n1 = -n1
		var n2 = Vector3(-n1.x, n1.y, -n1.z) if along_x else Vector3(-n1.x, n1.y, -n1.z)
		_tri(roof, a0, a1, r1, n1); _tri(roof, a0, r1, r0, n1); _tri(roof, b1, b0, r0, n2); _tri(roof, b1, r0, r1, n2)
		var g = Vector3.UP.cross(ax).normalized()
		_tri(roof, c - ax * (L - ov) - sx * (S - ov), c - ax * (L - ov) + sx * (S - ov), c - ax * (L - ov) + top, -ax); _tri(roof, c + ax * (L - ov) + sx * (S - ov), c + ax * (L - ov) - sx * (S - ov), c + ax * (L - ov) + top, ax)
		_col_box(Vector3(x, (h + rh) * 0.5, z), Vector3(w, h + rh, d))
	roof.generate_normals(false)
	var mi = MeshInstance3D.new(); mi.mesh = roof.commit(); mi.material_override = M.shingle; add_child(mi)
	# commit all facade chunks
	for k in _chunks:
		var st: SurfaceTool = _chunks[k]; st.generate_tangents()
		var m = MeshInstance3D.new(); m.mesh = st.commit(); m.material_override = M.facade; add_child(m)

# ---------------------------------------------------------------- real OSM building footprints
func _osm_buildings() -> void:
	var roof: SurfaceTool
	var nb = 0
	for b in D.bldp:
		var P: Array = b.p; var h = float(b.h); var s: String = b.s
		var col: Color = SCOL.get(s, SCOL.store) * rng.randf_range(0.86, 1.08); col.a = STYLE.get(s, 7) / 10.0
		if s == "store" or s == "stucco" or s == "stucco2" or s == "apt":
			col = [Color(0.86, 0.8, 0.68), Color(0.74, 0.7, 0.64), Color(0.82, 0.66, 0.52), Color(0.62, 0.66, 0.7), Color(0.9, 0.86, 0.78), Color(0.7, 0.58, 0.46), Color(0.78, 0.82, 0.76), Color(0.56, 0.52, 0.5)][rng.randi() % 8] * rng.randf_range(0.9, 1.05); col.a = STYLE.get(s, 7) / 10.0
		if s == "house": col = [Color(0.93, 0.91, 0.86), Color(0.72, 0.8, 0.87), Color(0.94, 0.87, 0.68), Color(0.82, 0.86, 0.78), Color(0.9, 0.8, 0.75)][rng.randi() % 5] * rng.randf_range(0.9, 1.04); col.a = 0.8
		var n = P.size() / 2
		var poly = PackedVector2Array()
		for i in n: poly.append(Vector2(float(P[i * 2]), float(P[i * 2 + 1])))
		var c2 = Vector2.ZERO
		for q in poly: c2 += q
		c2 /= float(n)
		var st = _chunk(c2.x, c2.y); var seed = rng.randf(); var u = 0.0
		roof = _stk("roof", c2.x, c2.y)
		for i in n:
			var a = poly[i]; var bq = poly[(i + 1) % n]; var L = a.distance_to(bq)
			if L < 0.05: continue
			var d = (bq - a) / L; var nrm = Vector3(-d.y, 0, d.x)
			_quad(st, [Vector3(a.x, 0, a.y), Vector3(bq.x, 0, bq.y), Vector3(bq.x, h, bq.y), Vector3(a.x, h, a.y)], [Vector2(u, 0), Vector2(u + L, 0), Vector2(u + L, h), Vector2(u, h)], Vector2(seed, h), col, nrm)
			u += L
		if b.r == "hip":
			var apex = Vector3(c2.x, h + clampf(sqrt(abs(_area(poly))) * 0.28, 1.6, 3.4), c2.y)
			for i in n:
				var a = Vector3(poly[i].x, h, poly[i].y); var bq = Vector3(poly[(i + 1) % n].x, h, poly[(i + 1) % n].y)
				var o1 = (a - apex) * 0.06; var o2 = (bq - apex) * 0.06
				var A = a + Vector3(o1.x, -0.15, o1.z); var B = bq + Vector3(o2.x, -0.15, o2.z)
				var nn = (B - A).cross(apex - A)
				if nn.y < 0: _tri(roof, B, A, apex, -nn.normalized())
				else: _tri(roof, A, B, apex, nn.normalized())
		else:
			var tri = Geometry2D.triangulate_polygon(poly)
			for i in range(0, tri.size(), 3):
				var A = Vector3(poly[tri[i]].x, h, poly[tri[i]].y); var B = Vector3(poly[tri[i + 1]].x, h, poly[tri[i + 1]].y); var C = Vector3(poly[tri[i + 2]].x, h, poly[tri[i + 2]].y)
				var order = [A, C, B] if (B - A).cross(C - A).y > 0.0 else [A, B, C]
				for q in order: st.set_color(col); st.set_uv(Vector2(q.x, q.z)); st.set_uv2(Vector2(seed, h)); st.set_normal(Vector3.UP); st.add_vertex(q)
			var o: Array = b.o
			if float(o[2]) > 16 and float(o[3]) > 16:
				for k in rng.randi_range(1, 3):
					var bp = Vector3(float(o[0]), h, float(o[1])) + Basis(Vector3.UP, float(o[4])) * Vector3(rng.randf_range(-float(o[2]) * 0.25, float(o[2]) * 0.25), 0, rng.randf_range(-float(o[3]) * 0.25, float(o[3]) * 0.25))
					_box_faces(st, bp, rng.randf_range(2, 4), rng.randf_range(2, 4), rng.randf_range(1.2, 2.4), Color(0.6, 0.6, 0.6, 0.4), 0.0)
		if s == "store" and h < 14.0 and rng.randf() < 0.75:
			# a canvas awning over the storefront on the longest wall
			var bi = 0; var bl2 = 0.0
			for i in n:
				var L2 = poly[i].distance_to(poly[(i + 1) % n])
				if L2 > bl2: bl2 = L2; bi = i
			if bl2 > 6.0:
				var a2 = poly[bi]; var b2 = poly[(bi + 1) % n]; var dd = (b2 - a2) / bl2; var nrm2 = Vector2(-dd.y, dd.x)
				if (c2 - a2).dot(nrm2) > 0: nrm2 = -nrm2   # outward
				var ac = [Color(0.6, 0.08, 0.08), Color(0.08, 0.3, 0.16), Color(0.1, 0.16, 0.42), Color(0.85, 0.55, 0.1), Color(0.15, 0.15, 0.16)][rng.randi() % 5]
				var aw = _stk("awning", c2.x, c2.y); var y0 = 3.3; var dep = 1.8; var drop = 0.6
				var pA = a2 + dd * bl2 * 0.08; var pB = a2 + dd * bl2 * 0.92
				var q0 = Vector3(pA.x, y0, pA.y); var q1 = Vector3(pB.x, y0, pB.y)
				var q2 = Vector3(pB.x + nrm2.x * dep, y0 - drop, pB.y + nrm2.y * dep); var q3 = Vector3(pA.x + nrm2.x * dep, y0 - drop, pA.y + nrm2.y * dep)
				var up = (q1 - q0).cross(q3 - q0).normalized()
				if up.y < 0: up = -up
				for qq in [[q0, q1, q2], [q0, q2, q3], [q0, q2, q1], [q0, q3, q2]]:
					for v in qq: aw.set_color(ac); aw.set_normal(up); aw.set_uv(Vector2(v.x + v.z, v.y)); aw.add_vertex(v)
				var vt = Vector3(0, -0.35, 0)
				for qq in [[q3, q2, q2 + vt], [q3, q2 + vt, q3 + vt], [q3, q2 + vt, q2], [q3, q3 + vt, q2 + vt]]:
					for v in qq: aw.set_color(ac * 0.85); aw.set_normal(Vector3(nrm2.x, 0, nrm2.y)); aw.set_uv(Vector2(v.x + v.z, v.y)); aw.add_vertex(v)
		nb += 1
	var awm = StandardMaterial3D.new(); awm.vertex_color_use_as_albedo = true; awm.roughness = 0.85
	_flush("awning", awm, 450.0, true, false)
	# colliders are the exact building geometry (walls + roofs), so there are no invisible walls
	_flush("roof", M.shingle, 900.0, true, false, true, true)
	for k in _chunks:
		var st: SurfaceTool = _chunks[k]; st.generate_tangents()
		var m = MeshInstance3D.new(); m.mesh = st.commit(); m.material_override = M.facade; m.visibility_range_end = 1400.0; add_child(m)
		_trimesh(m.mesh)
	print("osm buildings ", nb)

func _area(poly: PackedVector2Array) -> float:
	var a = 0.0
	for i in poly.size(): var p = poly[i]; var q = poly[(i + 1) % poly.size()]; a += p.x * q.y - q.x * p.y
	return a * 0.5

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	for p in [a, c, b]: st.set_normal(n); st.set_uv(Vector2(p.x + p.z, p.y)); st.add_vertex(p)

func _parking() -> void:
	var st: SurfaceTool
	for lp in D.get("lots", []):
		var poly = PackedVector2Array()
		for i in range(0, lp.size(), 2): poly.append(Vector2(float(lp[i]), float(lp[i + 1])))
		st = _stk("lot", poly[0].x, poly[0].y)
		var tri = Geometry2D.triangulate_polygon(poly)
		for i in range(0, tri.size(), 3):
			var a = poly[tri[i]]; var b = poly[tri[i + 1]]; var c = poly[tri[i + 2]]
			var A = Vector3(a.x, 0.025, a.y); var B = Vector3(b.x, 0.025, b.y); var C = Vector3(c.x, 0.025, c.y)
			if (B - A).cross(C - A).y > 0.0: var tmp = B; B = C; C = tmp
			for q in [A, B, C]: st.set_color(Color(1, 0, 0)); st.set_uv(Vector2(q.x, q.z)); st.set_uv2(Vector2(1, 1)); st.set_normal(Vector3.UP); st.add_vertex(q)
	for p in D.parks:
		var x = float(p[0]); var z = float(p[1]); var w = float(p[2]) * 0.5; var d = float(p[3]) * 0.5
		st = _stk("lot", x, z)
		_quad(st, [Vector3(x - w, 0.025, z - d), Vector3(x + w, 0.025, z - d), Vector3(x + w, 0.025, z + d), Vector3(x - w, 0.025, z + d)], [Vector2(-w, -d), Vector2(w, -d), Vector2(w, d), Vector2(-w, d)], Vector2(1, 1), Color(1, 0, 0))
	_flush("lot", M.road, 900.0, false)

func in_water(x: float, z: float) -> bool:
	for w in waters:
		if w.has("pts"):
			if abs(x - float(w.x)) > float(w.rx) + 2 or abs(z - float(w.z)) > float(w.rz) + 2: continue
			if not w.has("_poly"):
				var pp = PackedVector2Array()
				for i in range(0, w.pts.size(), 2): pp.append(Vector2(float(w.pts[i]), float(w.pts[i + 1])))
				w["_poly"] = pp
			if Geometry2D.is_point_in_polygon(Vector2(x, z), w._poly): return true
			continue
		if pow((x - float(w.x)) / float(w.rx), 2) + pow((z - float(w.z)) / float(w.rz), 2) < 1.0: return true
	return false

func _water() -> void:
	var wst = SurfaceTool.new(); wst.begin(Mesh.PRIMITIVE_TRIANGLES); var shore = SurfaceTool.new(); shore.begin(Mesh.PRIMITIVE_TRIANGLES); var anyp = false
	for w in waters:
		if not w.has("pts"): continue
		anyp = true
		var poly = PackedVector2Array()
		for i in range(0, w.pts.size(), 2): poly.append(Vector2(float(w.pts[i]), float(w.pts[i + 1])))
		for pass_ in 2:
			var pl = poly if pass_ == 0 else Geometry2D.offset_polygon(poly, 3.0)
			if pass_ == 1:
				if pl.size() == 0: continue
				pl = pl[0]
			var tri = Geometry2D.triangulate_polygon(pl)
			var y = 0.07 if pass_ == 0 else 0.03
			for i in range(0, tri.size(), 3):
				var A = Vector3(pl[tri[i]].x, y, pl[tri[i]].y); var B = Vector3(pl[tri[i + 1]].x, y, pl[tri[i + 1]].y); var C = Vector3(pl[tri[i + 2]].x, y, pl[tri[i + 2]].y)
				if (B - A).cross(C - A).y > 0.0: var tmp = B; B = C; C = tmp
				for q in [A, B, C]: (wst if pass_ == 0 else shore).set_normal(Vector3.UP); (wst if pass_ == 0 else shore).add_vertex(q)
	if anyp:
		var mi = MeshInstance3D.new(); mi.mesh = wst.commit(); mi.material_override = M.water; add_child(mi)
		var sh = MeshInstance3D.new(); sh.mesh = shore.commit(); sh.material_override = _std(Color(0.18, 0.16, 0.1), 0.6, 0.0); add_child(sh)
	for w in waters:
		if w.has("pts"): continue
		var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var c = Vector3(float(w.x), 0.07, float(w.z)); var N = 64
		for i in N:
			var a0 = TAU * i / N; var a1 = TAU * (i + 1) / N
			for p in [c, c + Vector3(sin(a0) * float(w.rx), 0, cos(a0) * float(w.rz)), c + Vector3(sin(a1) * float(w.rx), 0, cos(a1) * float(w.rz))]:
				st.set_normal(Vector3.UP); st.add_vertex(p)
		var mi = MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = M.water; add_child(mi)
		# muddy shore ring
		var sh = MeshInstance3D.new(); var cm = CylinderMesh.new(); cm.top_radius = 1.0; cm.bottom_radius = 1.0; cm.height = 0.02; cm.radial_segments = 48
		sh.mesh = cm; sh.scale = Vector3(float(w.rx) + 3, 1, float(w.rz) + 3); sh.position = Vector3(float(w.x), 0.03, float(w.z)); sh.material_override = _std(Color(0.18, 0.16, 0.1), 0.6, 0.0); add_child(sh)

# ---------------------------------------------------------------- trees
func _street_trees() -> void:
	var r = RandomNumberGenerator.new(); r.seed = 11
	var added = 0
	for e in edges:
		var R = roads[int(e.road)]
		if R.kind == "hwy": continue
		var A = node_pos(int(e.a)); var d = edge_dir(e); var side = Vector3(-d.z, 0, d.x)
		var hw = float(e.w) * 0.5
		var t = float(nodes[int(e.a)].w) * 0.5 + 8.0
		while t < float(e.len) - float(nodes[int(e.b)].w) * 0.5 - 8.0:
			for s in [-1.0, 1.0]:
				if r.randf() < 0.35: continue
				var p = A + d * t + side * s * (hw + 3.4 + r.randf_range(2.0, 4.0))
				var gi = _gi(p.x, p.z)
				if gi < 0 or grid[gi] != 0: continue
				grid[gi] = 2
				var dd = district_at(p)
				var type = "oak"
				if dd == "DOWNTOWN" or dd == "BUTLER PLAZA" or dd == "OAKS MALL": type = "palm" if r.randf() < 0.7 else "oak"
				elif r.randf() < 0.18: type = "palm"
				D.trees.append([p.x, p.z, type, r.randf_range(0.7, 1.05), r.randf() * TAU]); added += 1
			t += r.randf_range(14.0, 22.0)
	print("street trees ", added)

func _card_tex_fan() -> ImageTexture:
	var S = 256; var img = Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var dx = (x - S * 0.5) / (S * 0.5); var dy = 1.0 - y / float(S)
			var r = sqrt(dx * dx + dy * dy); var a = atan2(dx, dy)
			var leaf: float = abs(fmod(a * 9.0 + 20.0, 1.0) - 0.5)
			var inside = r < 0.98 and r > 0.06 and abs(a) < 1.35 and leaf < 0.36 - r * 0.12
			var gcol = Color(0.24 + 0.1 * r, 0.36 + 0.08 * r, 0.14, 1.0 if inside else 0.0)
			if leaf < 0.05: gcol = gcol.darkened(0.3)
			img.set_pixel(x, y, gcol)
	img.generate_mipmaps(); return ImageTexture.create_from_image(img)

func _card_tex_moss() -> ImageTexture:
	var W = 64; var H = 256; var img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	var r = RandomNumberGenerator.new(); r.seed = 3
	img.fill(Color(0, 0, 0, 0))
	for s in 26:
		var x0 = r.randf_range(4, W - 4); var len = r.randf_range(0.4, 1.0) * H
		for y in int(len):
			var xx = int(x0 + sin(y * 0.08 + s) * 3.0)
			for k in 2:
				if xx + k < W: img.set_pixel(xx + k, y, Color(0.55, 0.58, 0.48, 1.0 - y / len * 0.4))
	img.generate_mipmaps(); return ImageTexture.create_from_image(img)

func _card_tex_needles() -> ImageTexture:
	var S = 256; var img = Image.create(S, S, false, Image.FORMAT_RGBA8); img.fill(Color(0, 0, 0, 0))
	var r = RandomNumberGenerator.new(); r.seed = 9
	for t in 900:
		var c = Vector2(r.randf_range(30, 226), r.randf_range(30, 226)); var a = r.randf() * TAU; var l = r.randf_range(10, 26)
		var col = Color(0.16, 0.26 + r.randf() * 0.08, 0.1)
		for k in int(l):
			var p = c + Vector2(cos(a), sin(a)) * k
			if p.x >= 0 and p.y >= 0 and p.x < S and p.y < S and (p - Vector2(128, 128)).length() < 110: img.set_pixelv(p, col)
	img.generate_mipmaps(); return ImageTexture.create_from_image(img)

func _cylinder(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, seg = 7) -> void:
	var ax = (b - a).normalized(); var u = ax.cross(Vector3(0.3, 0, 1).normalized()).normalized(); var v = ax.cross(u)
	var L = a.distance_to(b)
	for i in seg:
		var t0 = TAU * i / seg; var t1 = TAU * (i + 1) / seg
		var d0 = u * cos(t0) + v * sin(t0); var d1 = u * cos(t1) + v * sin(t1)
		var P = [a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb]; var Nn = [d0, d1, d1, d0]
		var U = [Vector2(i / float(seg), 0), Vector2((i + 1) / float(seg), 0), Vector2((i + 1) / float(seg), L), Vector2(i / float(seg), L)]
		for k in [0, 1, 2, 0, 2, 3]: st.set_normal(Nn[k]); st.set_uv(U[k]); st.add_vertex(P[k])

func _cards(st: SurfaceTool, center: Vector3, radius: Vector3, count: int, size: float, r: RandomNumberGenerator, tint_var = 0.15, up_bias = 0.0, normal_center = Vector3.INF) -> void:
	var nc = center if normal_center == Vector3.INF else normal_center
	for i in count:
		var dir = Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1))
		if dir.length() > 1.0: dir = dir.normalized()
		var p = center + dir * radius
		var nrm = (p - nc).normalized()
		var ax = Vector3(r.randf_range(-1, 1), r.randf_range(-0.2, 0.2) + up_bias, r.randf_range(-1, 1)).normalized()
		var ay = ax.cross(Vector3(r.randf_range(-1, 1), 1.5, r.randf_range(-1, 1))).normalized()
		var tv = 1.0 + r.randf_range(-tint_var, tint_var)
		var col = Color(tv, tv * r.randf_range(0.95, 1.05), tv * 0.9)
		var ao = clamp(0.35 + 0.65 * (dir.y * 0.5 + 0.5) * dir.length(), 0.0, 1.0)
		var corners = [p - ax * size - ay * size, p + ax * size - ay * size, p + ax * size + ay * size, p - ax * size + ay * size]
		var U = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(col); st.set_uv(U[k]); st.set_uv2(Vector2(ao, clamp((corners[k].y - 2.0) / 10.0, 0.0, 1.0))); st.set_normal(nrm.lerp(Vector3.UP, 0.25).normalized()); st.add_vertex(corners[k])

func _tree_mesh(type: String) -> ArrayMesh:
	var r = RandomNumberGenerator.new(); r.seed = hash(type)
	var trunk = SurfaceTool.new(); trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf = SurfaceTool.new(); leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var moss = SurfaceTool.new(); moss.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf_mat: ShaderMaterial; var bark: Material = M.bark
	if type == "oak":
		_cylinder(trunk, Vector3.ZERO, Vector3(0, 3.2, 0), 0.55, 0.42)
		var tips = []
		for i in 5:
			var a = TAU * i / 5.0 + r.randf() * 0.5; var tip = Vector3(sin(a) * r.randf_range(4.5, 6.5), r.randf_range(5.0, 6.5), cos(a) * r.randf_range(4.5, 6.5))
			_cylinder(trunk, Vector3(0, 3.0, 0), tip, 0.34, 0.12); tips.append(tip)
		_cards(leaf, Vector3(0, 6.6, 0), Vector3(6.8, 2.2, 6.8), 70, 1.9, r, 0.18, 0.0, Vector3(0, 4.0, 0))
		for t in tips: _cards(leaf, t + Vector3(0, 0.6, 0), Vector3(2.4, 1.3, 2.4), 12, 1.6, r, 0.18, 0.0, Vector3(0, 4.0, 0))
		# Spanish moss strands
		for i in 22:
			var a = r.randf() * TAU; var rr = r.randf_range(2.5, 6.0); var top = Vector3(sin(a) * rr, r.randf_range(4.6, 5.8), cos(a) * rr)
			var ln = r.randf_range(1.4, 2.6); var side = Vector3(cos(a), 0, -sin(a)) * 0.35
			var P = [top - side, top + side, top + side - Vector3(0, ln, 0), top - side - Vector3(0, ln, 0)]
			var U = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			for k in [0, 1, 2, 0, 2, 3]: moss.set_color(Color.WHITE); moss.set_uv(U[k]); moss.set_uv2(Vector2(0.8, 0.6)); moss.set_normal(Vector3(sin(a), 0.3, cos(a))); moss.add_vertex(P[k])
		leaf_mat = _smat("res://shaders/foliage.gdshader", {leaf_tex = load("res://tex/leaf.png"), tint = Color(0.62, 0.72, 0.5), sway = 0.06})
	elif type == "palm":
		var lean = Vector3(r.randf_range(-0.6, 0.6), 0, r.randf_range(-0.6, 0.6)); var H = 8.5
		var prev = Vector3.ZERO
		for i in 6:
			var t = (i + 1) / 6.0; var p = Vector3(lean.x * t * t, H * t, lean.z * t * t)
			_cylinder(trunk, prev, p, 0.3 - i * 0.015, 0.29 - (i + 1) * 0.015); prev = p
		var top = prev
		_cards(trunk, top, Vector3(0.5, 0.4, 0.5), 0, 0.1, r)
		for i in 16:
			var a = TAU * i / 16.0 + r.randf() * 0.3; var droop = r.randf_range(-0.3, 0.5)
			var d = Vector3(sin(a), droop, cos(a)).normalized(); var side = Vector3(cos(a), 0, -sin(a))
			var len = r.randf_range(2.4, 3.2)
			var base = top + Vector3(0, 0.3, 0); var tip = base + d * len + Vector3(0, -0.4, 0)
			var mid = base + d * len * 0.5 + Vector3(0, 0.25, 0)
			var P = [base - side * 0.1, base + side * 0.1, tip + side * 1.6, tip - side * 1.6]
			var U = [Vector2(0.45, 1), Vector2(0.55, 1), Vector2(1.0, 0.0), Vector2(0.0, 0.0)]
			var nn = (side.cross(tip - base)).normalized()
			if nn.y < 0: nn = -nn
			for k in [0, 1, 2, 0, 2, 3]: leaf.set_color(Color.WHITE); leaf.set_uv(U[k]); leaf.set_uv2(Vector2(0.9, 0.8)); leaf.set_normal(nn); leaf.add_vertex(P[k])
		leaf_mat = _smat("res://shaders/foliage.gdshader", {leaf_tex = _card_tex_fan(), tint = Color(1.0, 1.0, 1.0), sway = 0.12, alpha_cut = 0.5})
		bark = M.palmbark
	else: # slash pine
		_cylinder(trunk, Vector3.ZERO, Vector3(0, 15.0, 0), 0.32, 0.12)
		for i in 7:
			var a = r.randf() * TAU; var y = r.randf_range(9.5, 14.5); var tip = Vector3(sin(a) * r.randf_range(1.8, 3.0), y + 0.6, cos(a) * r.randf_range(1.8, 3.0))
			_cylinder(trunk, Vector3(0, y, 0), tip, 0.1, 0.04, 5)
			_cards(leaf, tip, Vector3(1.5, 0.7, 1.5), 9, 1.2, r, 0.12, 0.0, Vector3(0, 12, 0))
		_cards(leaf, Vector3(0, 15.2, 0), Vector3(1.6, 1.0, 1.6), 12, 1.2, r, 0.12, 0.0, Vector3(0, 12, 0))
		leaf_mat = _smat("res://shaders/foliage.gdshader", {leaf_tex = _card_tex_needles(), tint = Color(1.1, 1.1, 1.0), sway = 0.08, alpha_cut = 0.3})
	var am = ArrayMesh.new()
	trunk.generate_tangents(); am = trunk.commit(am); am.surface_set_material(0, bark)
	am = leaf.commit(am); am.surface_set_material(1, leaf_mat)
	if type == "oak":
		am = moss.commit(am); am.surface_set_material(2, _smat("res://shaders/foliage.gdshader", {leaf_tex = _card_tex_moss(), tint = Color(1, 1, 1), sway = 0.25, alpha_cut = 0.3}))
	return am

func _trees() -> void:
	var meshes = {"oak": _tree_mesh("oak"), "palm": _tree_mesh("palm"), "pine": _tree_mesh("pine")}
	var groups = {}
	for t in D.trees:
		var key = "%s_%d_%d" % [t[2], floori(float(t[0]) / CH), floori(float(t[1]) / CH)]
		if not groups.has(key): groups[key] = []
		groups[key].append(t)
		var cs = CollisionShape3D.new(); var cy = CylinderShape3D.new(); cy.radius = {"oak": 0.5, "palm": 0.24, "pine": 0.3}.get(t[2], 0.35) * float(t[3]); cy.height = 6.0; cs.shape = cy
		cs.position = Vector3(float(t[0]), 3.0, float(t[1])); _sbody(cs.position).add_child(cs)
	for key in groups:
		var L: Array = groups[key]; var type: String = L[0][2]
		var mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = meshes[type]; mm.instance_count = L.size()
		for i in L.size():
			var t = L[i]; var s = float(t[3]) * (1.15 if type == "oak" else 1.0)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(t[4])).scaled(Vector3(s, s, s)), Vector3(float(t[0]), 0, float(t[1]))))
		var mmi = MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.visibility_range_end = 900.0 if not OSM else 650.0; add_child(mmi)

# ---------------------------------------------------------------- street lights & signals
func _lamps() -> void:
	var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cylinder(st, Vector3.ZERO, Vector3(0, 8, 0), 0.13, 0.09)
	_cylinder(st, Vector3(0, 7.9, 0), Vector3(-2.3, 8.05, 0), 0.06, 0.05, 5)
	var am = st.commit()
	var hs = SurfaceTool.new(); hs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bm = BoxMesh.new(); bm.size = Vector3(0.9, 0.16, 0.38)
	hs.create_from(bm, 0); var head = hs.commit_to_arrays()
	var verts: PackedVector3Array = head[Mesh.ARRAY_VERTEX]
	for i in verts.size(): verts[i] += Vector3(-2.35, 7.95, 0)
	head[Mesh.ARRAY_VERTEX] = verts
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, head)
	am.surface_set_material(0, M.metal)
	lamp_head_mat = StandardMaterial3D.new(); lamp_head_mat.albedo_color = Color(0.85, 0.85, 0.8); lamp_head_mat.emission_enabled = true; lamp_head_mat.emission = Color(1.0, 0.78, 0.5); lamp_head_mat.emission_energy_multiplier = 0.0
	am.surface_set_material(1, lamp_head_mat)
	var LX = []
	for i in lamps.size():
		var l = lamps[i]; LX.append(Transform3D(Basis(Vector3.UP, float(l[2])), Vector3(float(l[0]), 0.16, float(l[1]))))
	_mm(am, LX, 700.0, true, 256.0)

# real light pools under the street lights closest to the camera (a fixed pool of lights, re-assigned as you move)
var _lamp_lights = []
var _lamp_t = 0.0
func update_lamp_lights(cam_pos: Vector3, night: float, dt: float) -> void:
	if _lamp_lights.is_empty():
		for i in 18:
			var l = OmniLight3D.new(); l.light_color = Color(1.0, 0.76, 0.48); l.omni_range = 17.0; l.omni_attenuation = 1.3; l.shadow_enabled = false
			l.light_energy = 0.0; l.light_specular = 0.4; l.visible = false; add_child(l); _lamp_lights.append(l)
	_lamp_t -= dt
	for l in _lamp_lights: l.light_energy = night * 2.6; l.visible = night > 0.05
	if _lamp_t > 0.0 or night < 0.05: return
	_lamp_t = 0.35
	var best = []
	for i in lamps.size():
		var l = lamps[i]; var dx = float(l[0]) - cam_pos.x; var dz = float(l[1]) - cam_pos.z
		var d2 = dx * dx + dz * dz
		if d2 < 140.0 * 140.0: best.append([d2, i])
	best.sort_custom(func(a, b): return a[0] < b[0])
	for k in _lamp_lights.size():
		var L: OmniLight3D = _lamp_lights[k]
		if k < best.size(): L.global_position = lamp_head_pos(best[k][1]) + Vector3(0, -0.5, 0)
		else: L.visible = false

func lamp_head_pos(i: int) -> Vector3:
	var l = lamps[i]; return Vector3(float(l[0]), 7.6, float(l[1])) + Basis(Vector3.UP, float(l[2])) * Vector3(-2.35, 0, 0)

var _lens_mm: MultiMesh
func _signals() -> void:
	var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cylinder(st, Vector3.ZERO, Vector3(0, 5.6, 0), 0.12, 0.1)
	var am = st.commit(); am.surface_set_material(0, M.metal)
	var hs = SurfaceTool.new(); var bm = BoxMesh.new(); bm.size = Vector3(0.5, 1.45, 0.42); hs.create_from(bm, 0)
	var arr = hs.commit_to_arrays(); var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in vv.size(): vv[i] += Vector3(0, 5.25, 0)
	arr[Mesh.ARRAY_VERTEX] = vv; am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); am.surface_set_material(1, M.dark)
	var mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = am; mm.instance_count = sigs.size()
	_lens_mm = MultiMesh.new(); _lens_mm.transform_format = MultiMesh.TRANSFORM_3D; _lens_mm.use_colors = true
	var sm = SphereMesh.new(); sm.radius = 0.16; sm.height = 0.32; sm.radial_segments = 10; sm.rings = 6
	var lm = ShaderMaterial.new(); lm.shader = Shader.new(); lm.shader.code = "shader_type spatial; render_mode unshaded; void fragment(){ ALBEDO = COLOR.rgb * 3.0; }"
	sm.material = lm; _lens_mm.mesh = sm; _lens_mm.instance_count = sigs.size()
	for i in sigs.size():
		var s = sigs[i]; var t = Transform3D(Basis(Vector3.UP, float(s[4])), Vector3(float(s[0]), 0.16, float(s[1])))
		mm.set_instance_transform(i, t); _lens_mm.set_instance_transform(i, t.translated_local(Vector3(0, 5.7, 0.22))); _lens_mm.set_instance_color(i, Color(0, 1, 0))
	var a = MultiMeshInstance3D.new(); a.multimesh = mm; add_child(a)
	var b = MultiMeshInstance3D.new(); b.multimesh = _lens_mm; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(b)

# green = which axis may go: 0 = edges mostly along x, 1 = along z
func light_state(n: int, axis: int, t: float) -> String:
	var c = fmod(t + float(nodes[n].off), 22.0)
	var ph = 0 if c < 10.0 else (2 if c < 11.0 else (1 if c < 21.0 else 3))
	if ph == 2 or ph == 3: return "y" if (0 if ph == 2 else 1) == axis else "r"
	return "g" if ph == axis else "r"

func update_signals(t: float) -> void:
	for i in sigs.size():
		var s = sigs[i]; var st = light_state(int(s[2]), int(s[3]), t)
		var y = 4.85 if st == "g" else (5.25 if st == "y" else 5.65)
		var base = Transform3D(Basis(Vector3.UP, float(s[4])), Vector3(float(s[0]), 0.16, float(s[1])))
		_lens_mm.set_instance_transform(i, base.translated_local(Vector3(0, y, 0.22)))
		_lens_mm.set_instance_color(i, Color(0.1, 1.0, 0.3) if st == "g" else (Color(1.0, 0.7, 0.0) if st == "y" else Color(1.0, 0.08, 0.05)))

# ---------------------------------------------------------------- landmarks
func _mesh(mesh: Mesh, mat: Material, pos: Vector3, rot = Vector3.ZERO, scl = Vector3.ONE) -> MeshInstance3D:
	var mi = MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat; mi.position = pos; mi.rotation = rot; mi.scale = scl; add_child(mi); return mi

func _box(size: Vector3) -> BoxMesh:
	var b = BoxMesh.new(); b.size = size; return b

func _label(text: String, pos: Vector3, size: int, col: Color, rot_y = 0.0, px = 0.05) -> Label3D:
	var l = Label3D.new(); l.text = text; l.font_size = size; l.pixel_size = px; l.modulate = col; l.outline_size = int(size / 8.0); l.outline_modulate = Color(0, 0, 0, 0.8)
	l.position = pos; l.rotation.y = rot_y; l.shaded = false; l.double_sided = true; add_child(l); return l

func _tower_mat() -> ShaderMaterial:
	# brick that fades to flat colour with distance (the triplanar standard brick shimmered badly from afar)
	var m = ShaderMaterial.new(); var sh = Shader.new()
	sh.code = "shader_type spatial; uniform sampler2D a : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable; varying vec3 wp; varying vec3 wn; void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; wn = (MODEL_MATRIX * vec4(NORMAL,0.0)).xyz; } void fragment(){ vec2 uv = (abs(wn.x) > 0.5 ? wp.zy : wp.xy) * 0.42; float fd = smoothstep(30.0, 110.0, length(wp - CAMERA_POSITION_WORLD)); ALBEDO = mix(texture(a, uv).rgb, vec3(0.42, 0.25, 0.2), fd * 0.85) * vec3(1.15, 0.88, 0.8) * 1.6; NORMAL_MAP = mix(texture(n, uv).rgb, vec3(0.5,0.5,1.0), fd); ROUGHNESS = 0.9; }"
	m.shader = sh; m.set_shader_parameter("a", load("res://tex/brick_albedo.jpg")); m.set_shader_parameter("n", load("res://tex/brick_normal.jpg"))
	return m

func _landmarks() -> void:
	# Century Tower
	var tx = float(spot.tower[0]) if OSM else -330.0; var tz = float(spot.tower[1]) if OSM else 110.0
	tower_pos = Vector3(tx, 49.5, tz)
	var tower_box = _mesh(_box(Vector3(8, 46, 8)), M.brick, Vector3(tx, 23, tz))
	tower_box.material_override = _tower_mat()
	_mesh(_box(Vector3(9.6, 7, 9.6)), M.white, Vector3(tx, 49.5, tz))
	var cone = CylinderMesh.new(); cone.top_radius = 0.0; cone.bottom_radius = 6.2; cone.height = 12; cone.radial_segments = 4
	_mesh(cone, _std(Color(0.35, 0.42, 0.45), 0.5, 0.4), Vector3(tx, 59, tz), Vector3(0, PI / 4, 0))
	var face_mat = _std(Color(0.96, 0.94, 0.88), 0.6, 0.0); face_mat.emission_enabled = true; face_mat.emission = Color(1, 0.93, 0.75); face_mat.emission_energy_multiplier = 0.0
	landmarks.append(face_mat)
	for i in 4:
		var a = i * PI / 2.0; var off = Vector3(sin(a), 0, cos(a)) * 4.85
		var disc = CylinderMesh.new(); disc.top_radius = 3.0; disc.bottom_radius = 3.0; disc.height = 0.1
		_mesh(disc, face_mat, Vector3(tx, 49.5, tz) + off, Vector3(PI / 2, a, 0))
		for hl in [[2.4, 0.22], [1.6, 0.32]]:
			var hand = _mesh(_box(Vector3(hl[1], hl[0], 0.08)), M.dark, Vector3(tx, 49.5, tz) + off * 1.03)
			hand.rotation.y = a; clock_hands.append([hand, hl[0], a, off])
	_col_box(Vector3(tx, 30, tz), Vector3(9, 60, 9))
	_label("CENTURY TOWER", Vector3(tx, 3.5, tz + 10), 96, Color(1, 0.95, 0.85), 0.0, 0.02)
	# The Swamp (Ben Hill Griffin Stadium)
	var sx = float(spot.swamp[0]) if OSM else -300.0; var sz = float(spot.swamp[1]) if OSM else -190.0
	var bowl = SurfaceTool.new(); bowl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var N = 64
	for i in N:
		var a0 = TAU * i / N; var a1 = TAU * (i + 1) / N
		for k in 8:
			var r0 = 44.0 + k * 3.4; var r1 = r0 + 3.4; var y0 = k * 3.2; var y1 = y0 + 3.2
			var P = [Vector3(sin(a0) * r0, y0, cos(a0) * r0 * 1.28), Vector3(sin(a1) * r0, y0, cos(a1) * r0 * 1.28), Vector3(sin(a1) * r1, y1, cos(a1) * r1 * 1.28), Vector3(sin(a0) * r1, y1, cos(a0) * r1 * 1.28)]
			var c = Color(0.1, 0.22, 0.6) if (i / 4) % 2 == 0 else Color(0.12, 0.25, 0.66)
			if k == 7: c = Color(0.85, 0.35, 0.05)
			var nn = Vector3(-sin(a0) * 0.7, 0.7, -cos(a0) * 0.7).normalized()
			for q in [0, 2, 1, 0, 3, 2]: bowl.set_color(c); bowl.set_normal(nn); bowl.add_vertex(P[q])
	var bm = _std(Color.WHITE, 0.8, 0.0); bm.vertex_color_use_as_albedo = true; bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(bowl.commit(), bm, Vector3(sx, 0, sz))
	var outer = CylinderMesh.new(); outer.top_radius = 72.0; outer.bottom_radius = 72.0; outer.height = 26.0; outer.radial_segments = 64; outer.cap_top = false; outer.cap_bottom = false
	var om = M.brick.duplicate(); om.cull_mode = BaseMaterial3D.CULL_DISABLED; om.albedo_color = Color(1.3, 0.85, 0.65)
	_mesh(outer, om, Vector3(sx, 13, sz), Vector3.ZERO, Vector3(1, 1, 1.28))
	var band = CylinderMesh.new(); band.top_radius = 72.4; band.bottom_radius = 72.4; band.height = 3.0; band.radial_segments = 64; band.cap_top = false; band.cap_bottom = false
	var bandm = _std(Color(1.0, 0.42, 0.07), 0.5, 0.0); bandm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(band, bandm, Vector3(sx, 24.5, sz), Vector3.ZERO, Vector3(1, 1, 1.28))
	var fimg = Image.create(64, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 64:
			var g = Color(0.2, 0.45, 0.18) if (y / 26) % 2 == 0 else Color(0.24, 0.52, 0.21)
			if y % 26 == 0 or x < 2 or x > 61: g = Color(0.95, 0.95, 0.95)
			if (y < 26 or y > 230): g = Color(0.1, 0.25, 0.6) if (y / 4) % 2 == 0 else Color(0.95, 0.45, 0.1)
			fimg.set_pixel(x, y, g)
	fimg.generate_mipmaps()
	var fm = _std(Color.WHITE, 0.9, 0.0); fm.albedo_texture = ImageTexture.create_from_image(fimg)
	var fp = PlaneMesh.new(); fp.size = Vector2(52, 110); _mesh(fp, fm, Vector3(sx, 0.08, sz))
	var swamp = _label("THE SWAMP", Vector3(sx, 31, sz + 93.5), 256, Color(1.0, 0.45, 0.08), 0.0, 0.05)
	_label("THE SWAMP", Vector3(sx, 31, sz - 93.5), 256, Color(1.0, 0.45, 0.08), PI, 0.05)
	for i in 4:
		var a = i * PI / 2 + PI / 4; var lp = Vector3(sx + sin(a) * 74, 0, sz + cos(a) * 94)
		_mesh(_box(Vector3(1.2, 44, 1.2)), M.metal, lp + Vector3(0, 22, 0))
		var lb = _std(Color(1, 1, 0.95), 0.4, 0.0); lb.emission_enabled = true; lb.emission = Color(1, 0.98, 0.9); lb.emission_energy_multiplier = 0.0; landmarks.append(lb)
		_mesh(_box(Vector3(8, 4, 1)), lb, lp + Vector3(0, 45, 0), Vector3(0, a, 0))
	var a2 = 0.0
	while a2 < TAU:
		if abs(sin(a2)) <= 0.98: _col_box(Vector3(sx + sin(a2) * 70, 13, sz + cos(a2) * 70 * 1.28), Vector3(8, 26, 8), a2)
		a2 += 0.06
	# Bo Diddley Plaza, Hippodrome
	var PX = float(spot.plaza[0]) if OSM else 250.0; var PZ = float(spot.plaza[1]) + 10.0 if OSM else 40.0
	var pl = PlaneMesh.new(); pl.size = Vector2(56, 40); _mesh(pl, M.concrete, Vector3(PX, 0.14, PZ))
	_mesh(_box(Vector3(18, 0.6, 10)), M.white, Vector3(PX, 7, PZ - 12))
	for o in [Vector2(-8, -4), Vector2(8, -4), Vector2(-8, 4), Vector2(8, 4)]: _mesh(_box(Vector3(0.4, 7, 0.4)), M.metal, Vector3(PX + o.x, 3.5, PZ - 12 + o.y))
	_label("BO DIDDLEY PLAZA", Vector3(PX, 8.2, PZ - 6.8), 80, Color(1, 1, 1), 0.0, 0.025)
	if not OSM:
		for i in 6:
			var col = CylinderMesh.new(); col.top_radius = 0.85; col.bottom_radius = 1.0; col.height = 12
			_mesh(col, M.white, Vector3(230 + i * 4, 6, 123.5))
		_mesh(_box(Vector3(26, 3, 2)), M.white, Vector3(240, 13.5, 123.5))
		_label("HIPPODROME", Vector3(240, 13.6, 122.4), 90, Color(0.2, 0.2, 0.2), PI, 0.03)
	# signs
	var mall = Vector3(float(spot.mall[0]), 0, float(spot.mall[1])) if OSM else Vector3(-778, 0, -70)
	_mesh(_box(Vector3(14, 0.8, 1.2)), M.dark, mall + Vector3(0, 7.5, 18)); for o in [-6.0, 6.0]: _mesh(_box(Vector3(0.6, 7.5, 0.6)), M.metal, mall + Vector3(o, 3.75, 18))
	_label("OAKS MALL", mall + Vector3(0, 9.5, 18.7) if OSM else Vector3(-778, 16, -121.8), 200, Color(1, 0.9, 0.6), 0.0, 0.05)
	if spot.has("butler"):
		var bp = spot.butler
		_mesh(_box(Vector3(1.2, 12, 1.2)), M.metal, Vector3(float(bp[0]) - 30, 6, float(bp[1]) + 4))
		_label("BUTLER PLAZA", Vector3(float(bp[0]) - 30, 13, float(bp[1]) + 4), 140, Color(1, 0.4, 0.3), 0.0, 0.04)
	var ufp = Vector3(float(spot.uf[0]), 2.5, float(spot.uf[1])) if OSM else Vector3(-380, 2.5, -10)
	_mesh(_box(Vector3(12, 2.0, 1.0)), M.brick, ufp + Vector3(0, -1.5, -0.6))
	_label("UNIVERSITY OF FLORIDA", ufp, 120, Color(1, 0.55, 0.15), 0.0, 0.03)
	var dp = Vector3(float(spot.depot[0]), 8.5, float(spot.depot[1])) if OSM else Vector3(350, 8.5, 295.2)
	_label("DEPOT PARK", dp, 110, Color(1, 1, 1), 0.0, 0.03)
	# Prairie overlook tower
	var ov = Vector3(float(spot.overlook[0]), 0, float(spot.overlook[1])) if OSM else Vector3(80, 0, 800)
	for o in [Vector2(-3, -3), Vector2(3, -3), Vector2(-3, 3), Vector2(3, 3)]: _mesh(_box(Vector3(0.6, 14, 0.6)), M.bark, ov + Vector3(o.x, 7, o.y))
	_mesh(_box(Vector3(9, 0.5, 9)), M.bark, ov + Vector3(0, 14, 0))
	_label("PAYNES PRAIRIE", ov + Vector3(0, 16, 5), 120, Color(1, 1, 0.85), 0.0, 0.03)

func _ramps() -> void:
	var rm = _std(Color(0.75, 0.6, 0.1), 0.6, 0.3)
	for j in D.jumps:
		var len = 9.0; var w = 4.6; var h = float(j.h)
		var ang = atan2(h, len)
		var c = Vector3(float(j.x), h * 0.5 - 0.1, float(j.z))
		var mi = _mesh(_box(Vector3(w, 0.25, len / cos(ang))), rm, c)
		mi.rotation = Vector3(ang, float(j.a), 0)
		var cs = CollisionShape3D.new(); var b = BoxShape3D.new(); b.size = Vector3(w, 0.25, len / cos(ang)); cs.shape = b
		cs.transform = mi.transform; body_static.add_child(cs)
		ramps.append(j)

func _boundary() -> void:
	# dense pines past the edge of town so the world feels endless
	var pm = _tree_mesh("pine"); var L = []
	var r = RandomNumberGenerator.new(); r.seed = 5
	for i in 1400:
		var x = r.randf_range(BX0 - 400, BX1 + 400); var z = r.randf_range(BZ0 - 400, BZ1 + 400)
		if x > BX0 and x < BX1 and z > BZ0 and z < BZ1: continue
		L.append(Vector3(x, 0, z))
	var BX = []
	for i in L.size(): var s = r.randf_range(0.9, 1.4); BX.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s, s)), L[i]))
	_mm(pm, BX, 2000.0, false, 400.0)
	var cx = (BX0 + BX1) * 0.5; var cz = (BZ0 + BZ1) * 0.5; var wx = BX1 - BX0 + 40; var wz = BZ1 - BZ0 + 40
	for wall in [[Vector3(cx, 20, BZ0 - 10), Vector3(wx, 40, 2)], [Vector3(cx, 20, BZ1 + 10), Vector3(wx, 40, 2)], [Vector3(BX0 - 10, 20, cz), Vector3(2, 40, wz)], [Vector3(BX1 + 10, 20, cz), Vector3(2, 40, wz)]]:
		_col_box(wall[0], wall[1])

func update_time(night: float, t: float) -> void:
	RenderingServer.global_shader_parameter_set("night", night)
	if abs(night - _last_night) > 0.02: _last_night = night; update_signs(night)
	lamp_head_mat.emission_energy_multiplier = night * 6.0
	for m in landmarks: m.emission_energy_multiplier = night * 3.0
	var hours = fmod(t, 12.0)
	for h in clock_hands:
		var mi: MeshInstance3D = h[0]; var ln: float = h[1]
		var ang = (hours / 12.0 * TAU) if ln < 2.0 else (fmod(t, 1.0) * TAU)
		mi.basis = Basis(Vector3.UP, h[2]) * Basis(Vector3(0, 0, 1), -ang)
		mi.position = tower_pos + h[3] * 1.03 + (Basis(Vector3.UP, h[2]) * Basis(Vector3(0, 0, 1), -ang)) * Vector3(0, ln * 0.4, 0)

# ---------------------------------------------------------------- navigation helpers
func edge_dir(e) -> Vector3: return Vector3(float(e.dx), 0, float(e.dz))
func other(e, n: int) -> int: return int(e.b) if int(e.a) == n else int(e.a)

func nearest_node(p: Vector3) -> int:
	if astar != null and nodes.size() > 0: return astar.get_closest_point(Vector2(p.x, p.z))
	var best = -1; var bd = 1e18
	for i in nodes.size():
		var d = pow(float(nodes[i].x) - p.x, 2) + pow(float(nodes[i].z) - p.z, 2)
		if d < bd: bd = d; best = i
	return best

## returns {e: edge index, t: meters from a, d: lateral distance (signed, + = right of a->b), dist: abs}
func _edge_hash_init() -> void:
	_eh.clear()
	for i in edges.size():
		var e = edges[i]; var A = node_pos(int(e.a)); var B = node_pos(int(e.b)); var pad = float(e.w) * 0.5 + 8.0
		var i0 = floori((min(A.x, B.x) - pad) / EHC); var i1 = floori((max(A.x, B.x) + pad) / EHC)
		var j0 = floori((min(A.z, B.z) - pad) / EHC); var j1 = floori((max(A.z, B.z) + pad) / EHC)
		for a in range(i0, i1 + 1):
			for b in range(j0, j1 + 1):
				var k = Vector2i(a, b)
				if not _eh.has(k): _eh[k] = []
				_eh[k].append(i)
	astar = AStar2D.new(); astar.reserve_space(nodes.size())
	for i in nodes.size(): astar.add_point(i, Vector2(float(nodes[i].x), float(nodes[i].z)))
	for e in edges:
		if int(e.a) != int(e.b) and not astar.are_points_connected(int(e.a), int(e.b)): astar.connect_points(int(e.a), int(e.b))

## real lat/lon -> game coords (same projection as tools/osm_to_world.py)
func ll(lat: float, lon: float) -> Vector3:
	if not D.has("proj"): return Vector3.ZERO
	var pr = D.proj; var x = (lon - float(pr[1])) * float(pr[2]); var xw = (float(pr[4]) - float(pr[1])) * float(pr[2])
	if x < xw: x = xw + (x - xw) / float(pr[5])
	return Vector3(x, 0, -(lat - float(pr[0])) * float(pr[3]))

## nearest point beside a road (parking lane), facing along it: returns [pos, yaw]
func curb(p: Vector3, side = 1.0) -> Array:
	var ne = nearest_edge(p, true)
	if ne.is_empty(): return [p, 0.0]
	var e = edges[ne.e]; var A = node_pos(int(e.a)); var d = edge_dir(e); var sd = Vector3(-d.z, 0, d.x)
	var t = clampf(ne.t, float(nodes[int(e.a)].w) * 0.5 + 4.0, max(float(nodes[int(e.a)].w) * 0.5 + 4.0, float(e.len) - float(nodes[int(e.b)].w) * 0.5 - 4.0))
	return [A + d * t + sd * side * (float(e.w) * 0.5 - 1.3), atan2(d.x, d.z)]

## nearest free sidewalk point to p
func sidewalk(p: Vector3) -> Vector3:
	var ne = nearest_edge(p, true)
	if ne.is_empty(): return p
	var e = edges[ne.e]; var A = node_pos(int(e.a)); var d = edge_dir(e); var sd = Vector3(-d.z, 0, d.x)
	var t = clampf(ne.t, 2.0, max(2.0, float(e.len) - 2.0))
	return A + d * t + sd * signf(ne.d if ne.d != 0.0 else 1.0) * (float(e.w) * 0.5 + 1.7) + Vector3(0, 0.2, 0)

func road_at(lat: float, lon: float) -> Vector3:
	var ne = nearest_edge(ll(lat, lon))
	if ne.is_empty(): return ll(lat, lon)
	var e = edges[ne.e]; return node_pos(int(e.a)) + edge_dir(e) * ne.t

func edges_near(p: Vector3, r: float) -> Array:
	var out = []; var seen = {}
	for a in range(floori((p.x - r) / EHC), floori((p.x + r) / EHC) + 1):
		for b in range(floori((p.z - r) / EHC), floori((p.z + r) / EHC) + 1):
			for i in _eh.get(Vector2i(a, b), []):
				if not seen.has(i): seen[i] = true; out.append(i)
	return out

func rand_edge_near(p: Vector3, r: float) -> int:
	if edges.size() < 400: return randi() % edges.size()
	var L = edges_near(p, r)
	if L.is_empty(): return randi() % edges.size()
	return L[randi() % L.size()]

func nearest_edge(p: Vector3, skip_hwy = false) -> Dictionary:
	var best = {}; var bd = 1e18
	var cand = edges_near(p, 40.0) if edges.size() >= 400 else range(edges.size())
	if cand.is_empty() and edges.size() >= 400: cand = edges_near(p, 300.0)
	for i in cand:
		var e = edges[i]
		if skip_hwy and roads[int(e.road)].kind == "hwy": continue
		var A = node_pos(int(e.a)); var d = edge_dir(e)
		var rel = p - A; var tt = clampf(rel.dot(d), 0.0, float(e.len))
		var q = A + d * tt; var dist = Vector2(p.x - q.x, p.z - q.z).length()
		if dist < bd:
			bd = dist; var side = Vector3(-d.z, 0, d.x)
			best = {"e": i, "t": tt, "d": rel.dot(side), "dist": dist}
	return best

## point on lane: driving from node `from` along edge, lane offset to the right
func lane_point(ei: int, from: int, t: float, lane = 0) -> Vector3:
	var e = edges[ei]; var A = node_pos(from); var B = node_pos(other(e, from))
	var d = (B - A).normalized(); var right = Vector3(-d.z, 0, d.x)
	return A + d * t + right * (1.8 + lane * 3.6)

func road_name_at(p: Vector3) -> String:
	var ne = nearest_edge(p)
	if ne.is_empty() or ne.dist > float(edges[ne.e].w) * 0.5 + 6.0: return ""
	return roads[int(edges[ne.e].road)].name

func graph_path(a: int, b: int) -> Array:
	if astar != null:
		var ids = astar.get_id_path(a, b)
		var out = []
		for i in ids: out.append(int(i))
		return out
	var N = nodes.size(); var dist = []; var prev = []; var done = []
	dist.resize(N); prev.resize(N); done.resize(N)
	for i in N: dist[i] = 1e18; prev[i] = -1; done[i] = false
	dist[a] = 0.0
	for _k in N:
		var u = -1; var bd = 1e18
		for i in N:
			if not done[i] and dist[i] < bd: bd = dist[i]; u = i
		if u < 0 or u == b: break
		done[u] = true
		for ei in nodes[u].e:
			var e = edges[int(ei)]; var v = other(e, u)
			var w = float(e.len) * (0.8 if roads[int(e.road)].kind == "hwy" else 1.0)
			if dist[u] + w < dist[v]: dist[v] = dist[u] + w; prev[v] = u
	var path = []; var c = b
	while c >= 0: path.push_front(c); c = prev[c]
	return path if path.size() > 0 and path[0] == a else []

func edge_between(a: int, b: int) -> int:
	for ei in nodes[a].e:
		if other(edges[int(ei)], a) == b: return int(ei)
	return -1

func district_at(p: Vector3) -> String:
	for d in D.dist:
		if p.x >= float(d.x0) and p.x < float(d.x1) and p.z >= float(d.z0) and p.z < float(d.z1): return d.n
	return "GAINESVILLE"

func solid_at(p: Vector3) -> bool:
	var gi = _gi(p.x, p.z)
	return gi >= 0 and grid[gi] == 3


# ---------------------------------------------------------------- occupancy grid + street frontage
var GX0 = -930.0
var GZ0 = -810.0
const GC = 2.0
var GW = 880
var GH = 910
var grid = PackedByteArray()
var signs_lit = []

func _gi(x: float, z: float) -> int:
	var i = int((x - GX0) / GC); var j = int((z - GZ0) / GC)
	if i < 0 or j < 0 or i >= GW or j >= GH: return -1
	return j * GW + i

func _stamp_rect(x0: float, z0: float, x1: float, z1: float, v: int) -> void:
	var i0 = max(0, int((x0 - GX0) / GC)); var i1 = min(GW - 1, int((x1 - GX0) / GC))
	var j0 = max(0, int((z0 - GZ0) / GC)); var j1 = min(GH - 1, int((z1 - GZ0) / GC))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1): grid[j * GW + i] = max(grid[j * GW + i], v)

func _rect_free(x0: float, z0: float, x1: float, z1: float) -> bool:
	var i0 = int((x0 - GX0) / GC); var i1 = int((x1 - GX0) / GC); var j0 = int((z0 - GZ0) / GC); var j1 = int((z1 - GZ0) / GC)
	if i0 < 0 or j0 < 0 or i1 >= GW or j1 >= GH: return false
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			if grid[j * GW + i] != 0: return false
	return true

func _grid_init() -> void:
	if D.has("grid"):
		GX0 = BX0; GZ0 = BZ0; GW = int(D.grid[0]); GH = int(D.grid[1])
		var raw = FileAccess.get_file_as_bytes("res://assets/grid.bin")
		grid = raw.decompress(int(D.grid[3]), FileAccess.COMPRESSION_DEFLATE)
		for k in spot:
			if spot[k] is Array: _stamp_rect(float(spot[k][0]) - 8, float(spot[k][1]) - 8, float(spot[k][0]) + 8, float(spot[k][1]) + 8, 6)
		return
	grid.resize(GW * GH); grid.fill(0)
	for e in edges:
		var A = node_pos(int(e.a)); var d = edge_dir(e); var side = Vector3(-d.z, 0, d.x)
		var hw = float(e.w) * 0.5 + 3.6
		var k = 0.0
		while k <= float(e.len):
			var p = A + d * k; var o = 0.0
			while o <= hw:
				for sg in [-1.0, 1.0]:
					var q = p + side * o * sg; var gi = _gi(q.x, q.z)
					if gi >= 0: grid[gi] = 1
				o += 1.5
			k += 1.5
	for n in nodes:
		var w = float(n.w) * 0.5 + 4.0
		_stamp_rect(float(n.x) - w, float(n.z) - w, float(n.x) + w, float(n.z) + w, 1)
	for b in D.bld + D.houses: _stamp_rect(float(b[0]) - float(b[2]) * 0.5 - 1.5, float(b[1]) - float(b[3]) * 0.5 - 1.5, float(b[0]) + float(b[2]) * 0.5 + 1.5, float(b[1]) + float(b[3]) * 0.5 + 1.5, 3)
	for w in waters: _stamp_rect(float(w.x) - float(w.rx) - 4, float(w.z) - float(w.rz) - 4, float(w.x) + float(w.rx) + 4, float(w.z) + float(w.rz) + 4, 4)
	for p in D.parks: _stamp_rect(float(p[0]) - float(p[2]) * 0.5, float(p[1]) - float(p[3]) * 0.5, float(p[0]) + float(p[2]) * 0.5, float(p[1]) + float(p[3]) * 0.5, 5)
	# landmarks / mission spots
	for r in [[-330, 110, 26], [-300, -190, 100], [250, 40, 34], [240, 134, 20], [80, 800, 14]]:
		_stamp_rect(r[0] - r[2], r[1] - r[2] * (1.3 if r[2] == 100 else 1.0), r[0] + r[2], r[1] + r[2] * (1.3 if r[2] == 100 else 1.0), 6)
	for k in spot:
		if spot[k] is Array: _stamp_rect(float(spot[k][0]) - 8, float(spot[k][1]) - 8, float(spot[k][0]) + 8, float(spot[k][1]) + 8, 6)
	for k in [[-150, -110], [-60, 14], [-232, 214], [211, -130], [318, 300], [560, -80], [-140, -96], [-188, -268], [-205, -150], [262, 44], [318, 300], [-330, 262], [250, 55]]:
		_stamp_rect(k[0] - 10, k[1] - 10, k[0] + 10, k[1] + 10, 6)

const SHOPS = ["GATOR WINGS", "MIDTOWN PIZZA", "BOBA BAY", "PHO 13", "TACO LOCO", "SWAMP MART", "GLENN'S LAPTOP REPAIR", "LAITH'S BARBER", "CELL FIX", "LAUNDROMAT", "PAWN & GOLD", "COFFEE CULTURE", "VINYL VAULT", "GAINESVILLE GYM", "BOOKS & BREWS", "THE SPOT", "ORANGE & BLUE", "HAIR STUDIO", "DOLLAR+", "SUSHI 352"]

func _frontage() -> void:
	var r = RandomNumberGenerator.new(); r.seed = 77
	var nb = 0; var nh = 0
	for e in edges:
		var R = roads[int(e.road)]
		if R.kind == "hwy": continue
		var A = node_pos(int(e.a)); var d = edge_dir(e); var side = Vector3(-d.z, 0, d.x)
		var axis_x = abs(d.x) > 0.9; var axis_z = abs(d.z) > 0.9
		if not (axis_x or axis_z): continue
		var hw = float(e.w) * 0.5 + 3.4
		for sg in [-1.0, 1.0]:
			var t = float(nodes[int(e.a)].w) * 0.5 + 6.0
			while t < float(e.len) - float(nodes[int(e.b)].w) * 0.5 - 6.0:
				var p0 = A + d * t + side * sg * hw
				var dist = district_at(p0)
				var kind = "houses"
				for dd in D.dist:
					if dd.n == dist: kind = dd.kind
				if kind == "prairie" or kind == "mall": t += 30.0; continue
				var wlen; var dep; var setback; var h; var style
				match kind:
					"downtown": wlen = r.randf_range(14, 26); dep = r.randf_range(16, 26); setback = 0.6; h = r.randf_range(9, 30) if r.randf() < 0.85 else r.randf_range(34, 60); style = ["brick2", "stucco", "apt", "store", "glass2", "brick"][r.randi() % 6] if h < 32 else ["glass", "glass2"][r.randi() % 2]
					"midtown": wlen = r.randf_range(14, 24); dep = r.randf_range(14, 22); setback = 1.5; h = r.randf_range(7, 22); style = ["apt", "store", "stucco", "brick2", "stucco2"][r.randi() % 5]
					"campus": wlen = r.randf_range(20, 36); dep = r.randf_range(14, 22); setback = 7.0; h = r.randf_range(10, 20); style = ["brick", "brick", "brick2"][r.randi() % 3]
					"retail": wlen = r.randf_range(18, 30); dep = r.randf_range(16, 24); setback = 4.0; h = r.randf_range(6, 10); style = ["store", "stucco2", "stucco"][r.randi() % 3]
					_: wlen = r.randf_range(10, 13); dep = r.randf_range(9, 12); setback = r.randf_range(5, 8); h = r.randf_range(4.5, 6.5); style = ["house", "house2", "house3"][r.randi() % 3]
				var c = p0 + d * (wlen * 0.5) + side * sg * (setback + dep * 0.5)
				var sx = wlen if axis_x else dep; var sz = dep if axis_x else wlen
				if _rect_free(c.x - sx * 0.5 - 1, c.z - sz * 0.5 - 1, c.x + sx * 0.5 + 1, c.z + sz * 0.5 + 1):
					_stamp_rect(c.x - sx * 0.5 - 1.5, c.z - sz * 0.5 - 1.5, c.x + sx * 0.5 + 1.5, c.z + sz * 0.5 + 1.5, 3)
					if style.begins_with("house"): D.houses.append([c.x, c.z, sx, sz, h, style]); nh += 1
					else:
						D.bld.append([c.x, c.z, sx, sz, h, style]); nb += 1
						if (kind == "downtown" or kind == "midtown" or kind == "retail") and r.randf() < 0.7:
							var face = c - side * sg * (dep * 0.5 + 0.08)
							_shop_sign(SHOPS[r.randi() % SHOPS.size()], face + Vector3(0, 4.6, 0), atan2(-side.x * sg, -side.z * sg), r)
					t += wlen + r.randf_range(1.5, 5.0)
				else:
					t += 4.0
	print("frontage buildings ", nb, " houses ", nh)

func _shop_sign(text: String, pos: Vector3, rot: float, r: RandomNumberGenerator) -> void:
	var cols = [Color(1, 0.3, 0.3), Color(0.3, 0.9, 1.0), Color(1, 0.85, 0.3), Color(0.5, 1, 0.5), Color(1, 0.45, 0.9), Color(1, 1, 1)]
	var l = Label3D.new(); l.text = text; l.font_size = 72; l.pixel_size = 0.012; l.outline_size = 10; l.outline_modulate = Color(0, 0, 0, 0.9)
	var c = cols[r.randi() % cols.size()]; l.modulate = c; l.set_meta("base", c)
	l.position = pos; l.rotation.y = rot; l.double_sided = false; l.shaded = false
	add_child(l); signs_lit.append(l)
	var back = MeshInstance3D.new(); var bm = BoxMesh.new(); bm.size = Vector3(text.length() * 0.5 + 0.8, 1.1, 0.12); back.mesh = bm
	back.material_override = M.dark; back.position = pos - Vector3(sin(rot), 0, cos(rot)) * 0.07; back.rotation.y = rot; add_child(back)

# ---------------------------------------------------------------- street props
func _mm(mesh: Mesh, xforms: Array, vis = 350.0, shadow = false, cell = 128.0) -> void:
	# one MultiMesh per 128 m cell so far-away props are culled (a city-wide MultiMesh is always drawn)
	if xforms.is_empty(): return
	var groups = {}
	for x in xforms:
		var t: Transform3D = x; var k = Vector2i(floori(t.origin.x / cell), floori(t.origin.z / cell))
		if not groups.has(k): groups[k] = []
		groups[k].append(t)
	for k in groups:
		var L: Array = groups[k]
		var mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = L.size()
		for i in L.size(): mm.set_instance_transform(i, L[i])
		var mi = MultiMeshInstance3D.new(); mi.multimesh = mm; mi.visibility_range_end = vis; mi.visibility_range_end_margin = 30.0
		if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _prop_mesh(parts: Array) -> ArrayMesh:
	# parts: [mesh, material, Transform3D]
	var am = ArrayMesh.new(); var si = 0
	for p in parts:
		var st = SurfaceTool.new(); st.create_from(p[0], 0)
		var arr = st.commit_to_arrays(); var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for i in vv.size(): vv[i] = p[2] * vv[i]; nn[i] = (p[2].basis * nn[i]).normalized()
		arr[Mesh.ARRAY_VERTEX] = vv; arr[Mesh.ARRAY_NORMAL] = nn; arr[Mesh.ARRAY_TANGENT] = null
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); am.surface_set_material(si, p[1]); si += 1
	return am

func _cyl(r: float, h: float, seg = 10) -> CylinderMesh:
	var c = CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = h; c.radial_segments = seg; return c

func _props() -> void:
	var r = RandomNumberGenerator.new(); r.seed = 99
	var red = _std(Color(0.75, 0.1, 0.08), 0.5, 0.2); var green = _std(Color(0.1, 0.22, 0.14), 0.7, 0.1); var blue = _std(Color(0.08, 0.2, 0.5), 0.5, 0.3); var wood = _std(Color(0.32, 0.22, 0.13), 0.9, 0.0)
	var glass = _std(Color(0.6, 0.7, 0.75), 0.05, 0.0); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glass.albedo_color.a = 0.35
	var hydrant = _prop_mesh([[_cyl(0.13, 0.6), red, Transform3D(Basis(), Vector3(0, 0.3, 0))], [_cyl(0.16, 0.08), red, Transform3D(Basis(), Vector3(0, 0.62, 0))], [_cyl(0.06, 0.32), red, Transform3D(Basis(Vector3(0, 0, 1), PI / 2), Vector3(0, 0.42, 0))]])
	var trash = _prop_mesh([[_cyl(0.28, 0.95, 12), green, Transform3D(Basis(), Vector3(0, 0.475, 0))], [_cyl(0.3, 0.05, 12), M.metal, Transform3D(Basis(), Vector3(0, 0.97, 0))]])
	var bench = _prop_mesh([[_box(Vector3(1.8, 0.06, 0.45)), wood, Transform3D(Basis(), Vector3(0, 0.45, 0))], [_box(Vector3(1.8, 0.4, 0.05)), wood, Transform3D(Basis(Vector3(1, 0, 0), -0.15), Vector3(0, 0.72, -0.22))], [_box(Vector3(0.06, 0.45, 0.4)), M.metal, Transform3D(Basis(), Vector3(-0.8, 0.22, 0))], [_box(Vector3(0.06, 0.45, 0.4)), M.metal, Transform3D(Basis(), Vector3(0.8, 0.22, 0))]])
	var mailbox = _prop_mesh([[_box(Vector3(0.5, 0.9, 0.5)), blue, Transform3D(Basis(), Vector3(0, 0.75, 0))], [_cyl(0.25, 0.5, 12), blue, Transform3D(Basis(Vector3(1, 0, 0), PI / 2), Vector3(0, 1.2, 0))], [_box(Vector3(0.08, 0.3, 0.08)), M.dark, Transform3D(Basis(), Vector3(0.18, 0.15, 0.18))], [_box(Vector3(0.08, 0.3, 0.08)), M.dark, Transform3D(Basis(), Vector3(-0.18, 0.15, -0.18))]])
	var shelter = _prop_mesh([[_box(Vector3(3.6, 0.1, 1.6)), M.metal, Transform3D(Basis(), Vector3(0, 2.6, 0))], [_box(Vector3(3.6, 2.4, 0.04)), glass, Transform3D(Basis(), Vector3(0, 1.3, -0.75))], [_box(Vector3(0.04, 2.4, 1.5)), glass, Transform3D(Basis(), Vector3(-1.78, 1.3, 0))], [_box(Vector3(0.08, 2.6, 0.08)), M.metal, Transform3D(Basis(), Vector3(1.78, 1.3, 0.75))], [_box(Vector3(0.08, 2.6, 0.08)), M.metal, Transform3D(Basis(), Vector3(-1.78, 1.3, 0.75))], [_box(Vector3(2.8, 0.05, 0.45)), M.metal, Transform3D(Basis(), Vector3(0, 0.5, -0.45))], [_box(Vector3(1.0, 1.6, 0.1)), _std(Color(0.95, 0.5, 0.1), 0.5, 0.0), Transform3D(Basis(), Vector3(1.4, 1.5, -0.7))]])
	var pole = _prop_mesh([[_cyl(0.13, 10.0, 8), wood, Transform3D(Basis(), Vector3(0, 5.0, 0))], [_box(Vector3(2.2, 0.12, 0.12)), wood, Transform3D(Basis(), Vector3(0, 9.4, 0))], [_cyl(0.25, 0.7, 8), M.metal, Transform3D(Basis(), Vector3(0.6, 8.6, 0))]])
	var bush_mesh = _bush_mesh()
	var X = {"h": [], "t": [], "b": [], "m": [], "s": [], "p": [], "bush": []}
	var poles = []
	for e in edges:
		var R = roads[int(e.road)]
		if R.kind == "hwy": continue
		var A = node_pos(int(e.a)); var d = edge_dir(e); var side = Vector3(-d.z, 0, d.x); var hw = float(e.w) * 0.5
		var yaw = atan2(d.x, d.z)
		var L = float(e.len); var t0 = float(nodes[int(e.a)].w) * 0.5 + 3.0; var t1 = L - float(nodes[int(e.b)].w) * 0.5 - 3.0
		for sg in [-1.0, 1.0]:
			var face = Basis(Vector3.UP, yaw + (PI / 2 if sg > 0 else -PI / 2))
			var curb = hw + 0.55; var back = hw + 3.0
			if t1 - t0 > 10.0: X.h.append(Transform3D(Basis(), A + d * (t0 + 2.0) + side * sg * curb + Vector3(0, 0.16, 0)))
			var tt = t0 + r.randf_range(8, 20)
			while tt < t1 - 4.0:
				var p = A + d * tt + Vector3(0, 0.16, 0)
				var roll = r.randf()
				if roll < 0.25: X.t.append(Transform3D(Basis(), p + side * sg * curb))
				elif roll < 0.45: X.b.append(Transform3D(face.rotated(Vector3.UP, PI), p + side * sg * back))
				elif roll < 0.52: X.m.append(Transform3D(face, p + side * sg * curb))
				elif roll < 0.6 and R.kind != "local": X.s.append(Transform3D(face.rotated(Vector3.UP, PI), p + side * sg * (hw + 2.4)))
				tt += r.randf_range(18, 40)
		if R.kind == "local" and r.randf() < 0.7:
			var tt = t0
			var sg = 1.0 if r.randf() < 0.5 else -1.0
			while tt < t1:
				var p = A + d * tt + side * sg * (hw + 3.8)
				if not solid_at(p): X.p.append(Transform3D(Basis(Vector3.UP, yaw), p)); poles.append(p)
				tt += 36.0
	# bushes around buildings
	for b in D.get("bldp", []):
		if b.s != "house" or r.randf() < 0.5: continue
		var o: Array = b.o; var bs = Basis(Vector3.UP, float(o[4]))
		for k in r.randi_range(2, 4):
			var sidei = r.randi() % 4; var uu = r.randf_range(-0.9, 0.9); var hx = float(o[2]) * 0.5 + 0.8; var hz = float(o[3]) * 0.5 + 0.8
			var loc = Vector3(hx * (1 if sidei == 0 else -1), 0, uu * hz) if sidei < 2 else Vector3(uu * hx, 0, hz * (1 if sidei == 2 else -1))
			var sc = r.randf_range(0.7, 1.3)
			X.bush.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(sc, sc * r.randf_range(0.8, 1.1), sc)), Vector3(float(o[0]), 0, float(o[1])) + bs * loc))
	for b in D.bld + D.houses:
		if r.randf() < 0.45: continue
		var x = float(b[0]); var z = float(b[1]); var w = float(b[2]) * 0.5; var dd = float(b[3]) * 0.5
		for k in r.randi_range(2, 5):
			var sidei = r.randi() % 4; var u = r.randf_range(-0.9, 0.9)
			var p = Vector3(x + (w + 0.8) * (1 if sidei == 0 else -1) if sidei < 2 else x + u * w, 0, z + u * dd if sidei < 2 else z + (dd + 0.8) * (1 if sidei == 2 else -1))
			var sc = r.randf_range(0.7, 1.3)
			X.bush.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(sc, sc * r.randf_range(0.8, 1.1), sc)), p))
	_mm(hydrant, X.h, 160.0); _mm(trash, X.t, 200.0); _mm(bench, X.b, 220.0); _mm(mailbox, X.m, 180.0); _mm(shelter, X.s, 350.0, true); _mm(pole, X.p, 500.0, true); _mm(bush_mesh, X.bush, 260.0)
	# power lines between consecutive poles
	var wire = _std(Color(0.05, 0.05, 0.05), 0.6, 0.2); var st: SurfaceTool
	for i in poles.size() - 1:
		var a = poles[i]; var b = poles[i + 1]
		if a.distance_to(b) > 40.0: continue
		st = _stk("wire", a.x, a.z)
		for off in [-0.9, 0.9]:
			var dir = (b - a).normalized(); var sd = Vector3(-dir.z, 0, dir.x) * off
			var prev = a + sd + Vector3(0, 9.45, 0)
			for k in range(1, 9):
				var u = k / 8.0; var pt = a.lerp(b, u) + sd + Vector3(0, 9.45 - sin(u * PI) * 0.7, 0)
				_cylinder(st, prev, pt, 0.022, 0.022, 3); prev = pt
	_flush("wire", wire, 140.0, false, false)
	# rooftop billboards
	var ads = ["GLENNGRAM — POST YOUR CHAOS", "PHONK 104.9 FM", "GO GATORS", "GATOR WINGS · MIDTOWN", "VOTE NOBODY", "SUNSET WAVE 88.3", "SHANDS: WE FIX GLENN"]
	var cnt = 0
	var bl = D.bld.duplicate()
	for b in D.get("bldp", []):
		if float(b.h) >= 14.0: bl.append([b.o[0], b.o[1], b.o[2], b.o[3], b.h, b.s])
	for b in bl:
		if cnt >= 22 or float(b[4]) < 14.0 or r.randf() < 0.82: continue
		cnt += 1
		var x = float(b[0]); var z = float(b[1]); var h = float(b[4])
		var face_x = r.randf() < 0.5; var yaw2 = (PI / 2 if r.randf() < 0.5 else -PI / 2) if face_x else (0.0 if r.randf() < 0.5 else PI)
		var bb = MeshInstance3D.new(); var bm = BoxMesh.new(); bm.size = Vector3(9, 4, 0.3); bb.mesh = bm; bb.material_override = _std(Color(0.08, 0.08, 0.1), 0.6, 0.1)
		bb.position = Vector3(x, h + 4.5, z); bb.rotation.y = yaw2; add_child(bb)
		for o in [-3.0, 3.0]: _mesh(_box(Vector3(0.2, 3, 0.2)), M.metal, Vector3(x, h + 1.5, z) + Basis(Vector3.UP, yaw2) * Vector3(o, 0, 0))
		var l = Label3D.new(); l.text = ads[r.randi() % ads.size()]; l.font_size = 96; l.pixel_size = 0.012; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.width = 700
		l.modulate = [Color(1, 0.5, 0.2), Color(0.4, 0.9, 1), Color(1, 0.9, 0.4), Color(1, 0.4, 0.8)][r.randi() % 4]; l.set_meta("base", l.modulate); l.outline_size = 8
		l.position = bb.position + Basis(Vector3.UP, yaw2) * Vector3(0, 0, 0.17); l.rotation.y = yaw2; l.shaded = false; add_child(l); signs_lit.append(l)
	print("props: hydrants ", X.h.size(), " benches ", X.b.size(), " poles ", X.p.size(), " bushes ", X.bush.size())

func _bush_mesh() -> ArrayMesh:
	var r = RandomNumberGenerator.new(); r.seed = 3
	var leaf = SurfaceTool.new(); leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cards(leaf, Vector3(0, 0.55, 0), Vector3(0.9, 0.45, 0.9), 16, 0.6, r, 0.2, 0.0, Vector3(0, 0.0, 0))
	var am = leaf.commit()
	am.surface_set_material(0, _smat("res://shaders/foliage.gdshader", {leaf_tex = load("res://tex/leaf.png"), tint = Color(0.45, 0.6, 0.35), sway = 0.02, alpha_cut = 0.4}))
	return am

func update_signs(night: float) -> void:
	for l in signs_lit:
		var b: Color = l.get_meta("base"); l.modulate = b * (1.0 + night * 1.6)
