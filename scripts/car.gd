extends RigidBody3D
## Raycast-suspension car with tyre slip model. Local -Z is forward.

const SPECS = {
	"sports": {"m": 1350.0, "eng": 11500.0, "top": 72.0, "grip": 1.35, "L": 2.62, "W": 1.66, "len": 4.53, "rad": 0.34, "h": 1.2, "awd": false},
	"sedan": {"m": 1500.0, "eng": 8600.0, "top": 50.0, "grip": 1.1, "L": 2.75, "W": 1.58, "len": 4.75, "rad": 0.35, "h": 1.45},
	"hatch": {"m": 1200.0, "eng": 7200.0, "top": 46.0, "grip": 1.05, "L": 2.5, "W": 1.52, "len": 4.05, "rad": 0.33, "h": 1.5},
	"suv": {"m": 2100.0, "eng": 11000.0, "top": 48.0, "grip": 1.0, "L": 2.9, "W": 1.7, "len": 4.9, "rad": 0.4, "h": 1.85, "awd": true},
	"pickup": {"m": 2200.0, "eng": 11200.0, "top": 50.0, "grip": 1.0, "L": 3.25, "W": 1.72, "len": 5.4, "rad": 0.41, "h": 1.9},
	"police": {"m": 1650.0, "eng": 11800.0, "top": 66.0, "grip": 1.25, "L": 2.85, "W": 1.62, "len": 5.0, "rad": 0.36, "h": 1.5},
	"taxi": {"m": 1500.0, "eng": 8600.0, "top": 50.0, "grip": 1.1, "L": 2.75, "W": 1.58, "len": 4.75, "rad": 0.35, "h": 1.45},
	"bus": {"m": 9000.0, "eng": 22000.0, "top": 28.0, "grip": 0.95, "L": 6.5, "W": 2.2, "len": 11.5, "rad": 0.5, "h": 3.1},
	"armored": {"m": 6000.0, "eng": 17000.0, "top": 38.0, "grip": 1.0, "L": 4.0, "W": 2.0, "len": 6.4, "rad": 0.48, "h": 2.7},
}
# side profile of the body top [z (rear->front, meters), y]; greenhouse [z, y]
const PROFILES = {
	"sedan": {"body": [[-2.37, 0.78], [-2.25, 0.98], [-1.35, 1.0], [1.15, 0.97], [2.3, 0.8], [2.38, 0.55]], "cab": [[-1.45, 0.98], [-0.95, 1.43], [0.45, 1.46], [1.2, 0.97]]},
	"hatch": {"body": [[-2.02, 0.92], [-1.95, 0.97], [1.0, 0.96], [1.98, 0.8], [2.03, 0.55]], "cab": [[-2.0, 0.95], [-1.85, 1.47], [0.3, 1.5], [1.05, 0.96]]},
	"suv": {"body": [[-2.47, 1.1], [-2.4, 1.13], [1.5, 1.12], [2.45, 0.97], [2.5, 0.65]], "cab": [[-2.44, 1.12], [-2.32, 1.84], [0.95, 1.87], [1.55, 1.12]]},
	"pickup": {"body": [[-2.72, 1.08], [0.0, 1.1], [1.6, 1.08], [2.7, 0.97], [2.72, 0.62]], "cab": [[-0.6, 1.1], [-0.5, 1.88], [0.9, 1.9], [1.6, 1.08]]},
	"bus": {"body": [[-5.75, 2.9], [5.6, 2.9], [5.75, 2.5]], "cab": [[-5.6, 1.4], [-5.6, 2.75], [5.6, 2.75], [5.7, 1.4]]},
	"armored": {"body": [[-3.2, 2.5], [1.4, 2.5], [1.5, 1.4], [3.15, 1.3], [3.2, 0.8]], "cab": [[1.4, 1.35], [1.5, 2.05], [2.3, 2.0], [2.6, 1.35]]},
}
const PAINT = [Color(0.78, 0.78, 0.8), Color(0.05, 0.05, 0.06), Color(0.93, 0.93, 0.92), Color(0.45, 0.04, 0.05), Color(0.07, 0.16, 0.4), Color(0.14, 0.14, 0.15), Color(0.38, 0.39, 0.42), Color(0.06, 0.22, 0.14), Color(0.55, 0.38, 0.14), Color(0.2, 0.3, 0.48), Color(0.82, 0.78, 0.7), Color(0.3, 0.08, 0.2)]

var type = "sedan"
var S: Dictionary
var throttle = 0.0
var brake = 0.0
var steer_in = 0.0
var handbrake = false
var steer = 0.0
var wheels: Array = []
var grounded = 0
var speed = 0.0      # forward speed m/s (signed)
var hp = 100.0
var wrecked = false
var npc = true
var driver = null     # "glenn"/"laith"/null
var ai = null         # Dictionary for AI controller
var cop = false
var paint_mat: StandardMaterial3D
var brake_mat: StandardMaterial3D
var head_mat: StandardMaterial3D
var siren_mats: Array = []
var headlights: Array = []
var visual: Node3D
var prev_vel = Vector3.ZERO
var slip_amount = 0.0
var airtime = 0.0
var flip_t = 0.0
var siren_on = false
var game = null
var color = Color.WHITE
var body_root: Node3D
var _excl: Array = []

static var _ferrari: PackedScene
static var _mat_cache = {}

func setup(t: String, col = null) -> void:
	type = t; S = SPECS[t]
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON   # smooth motion at any frame rate
	mass = S.m; continuous_cd = true
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM; center_of_mass = Vector3(0, 0.28, 0.05)
	can_sleep = false; contact_monitor = false
	var pm = PhysicsMaterial.new(); pm.friction = 0.35; pm.bounce = 0.05; physics_material_override = pm
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE; linear_damp = 0.0; angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE; angular_damp = 0.6
	var cs = CollisionShape3D.new(); var bx = BoxShape3D.new()
	bx.size = Vector3(S.W + 0.2, S.h - 0.35, S.len); cs.shape = bx; cs.position = Vector3(0, 0.35 + (S.h - 0.35) * 0.5, 0); add_child(cs)
	var I = mass / 12.0
	inertia = Vector3(I * (S.h * S.h + S.len * S.len), I * (S.W * S.W + S.len * S.len) * 1.1, I * (S.W * S.W + S.h * S.h))
	color = col if col != null else PAINT[randi() % PAINT.size()]
	if t == "police": color = Color(0.92, 0.92, 0.92)
	if t == "taxi": color = Color(0.95, 0.68, 0.05)
	if t == "bus": color = Color(0.9, 0.9, 0.88)
	if t == "armored": color = Color(0.55, 0.56, 0.55)
	visual = Node3D.new(); add_child(visual)
	if t == "sports": _build_ferrari()
	else: _build_body()
	for i in 4:
		var front = i < 2; var sx = -1.0 if i % 2 == 0 else 1.0
		var p = Vector3(sx * S.W * 0.5, S.rad + 0.25, (-S.L * 0.5) if front else (S.L * 0.5))
		var w = {"pos": p, "front": front, "comp": 0.0, "spin": 0.0, "node": null, "contact": false, "slip": 0.0}
		wheels.append(w)
	if t != "sports":
		_build_wheels()
		for w in wheels: _merge_into(w.spin_node, [], 140.0, true)
	else:
		# match wheel nodes to physics wheels by position, not by name
		var wnodes = []
		for nm in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]:
			var wn0 = body_root.find_child(nm, true, false)
			if wn0: wnodes.append(wn0)
		for w in wheels:
			var bestn = null; var bd = 1e9
			for wn0 in wnodes:
				var lp = to_local(wn0.global_position) if wn0.is_inside_tree() else body_root.transform * _rel_xform(wn0).origin
				var d = Vector2(lp.x - w.pos.x, lp.z - w.pos.z).length()
				if d < bd: bd = d; bestn = wn0
			wnodes.erase(bestn)
			w.node = bestn
			if bestn: w.base = bestn.transform
		if not _fcache.has("body"):
			var wn = []
			for w in wheels:
				if w.node: wn.append(w.node); _merge_into(w.node, [], 160.0, true)
			var bm = _merge_into(body_root, wn, 500.0)
			_fcache.body = bm.mesh; _fcache.paint = []
			for si in bm.mesh.get_surface_count():
				if bm.mesh.surface_get_material(si) == paint_mat: _fcache.paint.append(si)
			_fcache.root_xf = body_root.transform; _fcache.wheels = {}
			for w in wheels:
				if w.node:
					var mi = null
					for ch in w.node.get_children():
						if ch is MeshInstance3D: mi = ch
					_fcache.wheels[w.node.name] = [w.node.transform, mi.mesh if mi else null, mi.transform if mi else Transform3D()]
	_lights()
	# (body parts stay separate: merging the lofted body broke its shading)

static func _xf_to(root: Node3D, n: Node3D) -> Transform3D:
	var t = n.transform; var p = n.get_parent()
	while p and p != root: t = (p as Node3D).transform * t; p = p.get_parent()
	return t

static func _merge_into(root: Node3D, exclude: Array, vis = 0.0, shallow = false) -> MeshInstance3D:
	# bakes the static MeshInstances under root into one mesh (one surface per material) - far fewer draw calls
	if OS.get_environment("NOMERGE") != "": return null
	var groups = {}; var order = []; var kill = []
	var list = root.get_children() if shallow else root.find_children("*", "MeshInstance3D", true, false)
	for mi in list:
		if not (mi is MeshInstance3D) or mi.mesh == null or not mi.visible: continue
		var skip = false
		for ex in exclude:
			if ex and (mi == ex or ex.is_ancestor_of(mi)): skip = true
		if skip: continue
		var xf = _xf_to(root, mi)
		for si in mi.mesh.get_surface_count():
			if mi.mesh is ArrayMesh and mi.mesh.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES: continue
			var mat = mi.material_override
			if mat == null: mat = mi.get_surface_override_material(si)
			if mat == null: mat = mi.mesh.surface_get_material(si)
			if not groups.has(mat):
				var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); groups[mat] = st; order.append(mat)
			# normalise every source surface to the same vertex format (pos/normal/uv/index), then append
			var arr = mi.mesh.surface_get_arrays(si)
			var lean = []; lean.resize(Mesh.ARRAY_MAX)
			lean[Mesh.ARRAY_VERTEX] = arr[Mesh.ARRAY_VERTEX]
			var nv: int = arr[Mesh.ARRAY_VERTEX].size()
			if arr[Mesh.ARRAY_NORMAL] != null and arr[Mesh.ARRAY_NORMAL].size() == nv: lean[Mesh.ARRAY_NORMAL] = arr[Mesh.ARRAY_NORMAL]
			if arr[Mesh.ARRAY_TEX_UV] != null and arr[Mesh.ARRAY_TEX_UV].size() == nv: lean[Mesh.ARRAY_TEX_UV] = arr[Mesh.ARRAY_TEX_UV]
			else:
				var uv = PackedVector2Array(); uv.resize(nv); lean[Mesh.ARRAY_TEX_UV] = uv
			if lean[Mesh.ARRAY_NORMAL] == null:
				var nn = PackedVector3Array(); nn.resize(nv); nn.fill(Vector3.UP); lean[Mesh.ARRAY_NORMAL] = nn
			if arr[Mesh.ARRAY_INDEX] != null: lean[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
			var am0 = ArrayMesh.new(); am0.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lean)
			groups[mat].append_from(am0, 0, xf)
		kill.append(mi)
	if kill.size() < 2: return null
	var am = ArrayMesh.new()
	for mat in order:
		groups[mat].commit(am); am.surface_set_material(am.get_surface_count() - 1, mat)
	for k in kill:
		if k.get_child_count() == 0: k.get_parent().remove_child(k); k.free()
		else: k.mesh = null
	var m = MeshInstance3D.new(); m.mesh = am; root.add_child(m)
	if vis > 0.0: m.visibility_range_end = vis
	return m

func _merge_lights() -> void:
	_merge_into(body_root, [], 500.0, true)

func _paint(c: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new(); m.albedo_color = c; m.metallic = 0.55; m.roughness = 0.32; m.clearcoat_enabled = true; m.clearcoat = 1.0; m.clearcoat_roughness = 0.05
	return m

static func _shared(key: String) -> StandardMaterial3D:
	if _mat_cache.has(key): return _mat_cache[key]
	var m = StandardMaterial3D.new()
	match key:
		"glass": m.albedo_color = Color(0.03, 0.045, 0.055, 0.78); m.metallic = 0.3; m.roughness = 0.02; m.specular = 1.0; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"tire": m.albedo_color = Color(0.035, 0.035, 0.035); m.roughness = 0.85
		"rim": m.albedo_color = Color(0.75, 0.76, 0.78); m.metallic = 0.95; m.roughness = 0.22
		"trim": m.albedo_color = Color(0.03, 0.03, 0.035); m.roughness = 0.55; m.metallic = 0.2
		"chrome": m.albedo_color = Color(0.9, 0.9, 0.9); m.metallic = 1.0; m.roughness = 0.08
	_mat_cache[key] = m; return m

static var _fcache = {}
func _build_ferrari() -> void:
	paint_mat = _paint(color)
	if _fcache.has("body"):
		# instant path: reuse the merged body + wheels from the first sports car, only the paint differs
		body_root = Node3D.new(); visual.add_child(body_root); body_root.transform = _fcache.root_xf
		var bm = MeshInstance3D.new(); bm.mesh = _fcache.body; bm.visibility_range_end = 500.0; body_root.add_child(bm)
		for si in _fcache.paint: bm.set_surface_override_material(si, paint_mat)
		for nm in _fcache.wheels:
			var wd = _fcache.wheels[nm]
			var n = Node3D.new(); n.name = nm; n.transform = wd[0]; body_root.add_child(n)
			if wd[1]:
				var wm = MeshInstance3D.new(); wm.mesh = wd[1]; wm.transform = wd[2]; wm.visibility_range_end = 160.0; n.add_child(wm)
		return
	if _ferrari == null: _ferrari = load("res://assets/car.glb")
	body_root = _ferrari.instantiate(); visual.add_child(body_root)
	paint_mat = _paint(color)
	# measure & orient
	var aabb = AABB(); var first = true
	for mi in body_root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		var mat = m.mesh.surface_get_material(0)
		if mat and mat.resource_name == "Body_Color": m.material_override = paint_mat
		var bb: AABB = m.get_aabb(); var tr = _rel_xform(m)
		var wb = tr * bb
		aabb = wb if first else aabb.merge(wb); first = false
	var sc = S.len / max(aabb.size.z, aabb.size.x)
	body_root.scale = Vector3.ONE * sc
	var fl = body_root.find_child("wheel_fl", true, false)
	# the model's real nose is the end its "wheel_f*" nodes are NOT on (names in the source file are swapped):
	# put the nose at -Z (our forward)
	if fl and _rel_xform(fl).origin.z > 0: body_root.rotation.y = PI
	body_root.position.y = -aabb.position.y * sc

func _rel_xform(n: Node3D) -> Transform3D:
	var t = n.transform; var p = n.get_parent()
	while p and p != body_root: t = (p as Node3D).transform * t; p = p.get_parent()
	return t

func _loft(st: SurfaceTool, prof: Array, y0: float, width: float, taper: float, n = 4.0) -> void:
	# lofts a rounded cross-section along the profile; prof is [[z, ytop], ...] rear->front, local z flips (front is -Z)
	var ring = 14
	var pts = []
	for p in prof: pts.append(Vector2(p[0], p[1]))
	var samples = []
	var steps = 26
	var zmin: float = pts[0].x; var zmax: float = pts[pts.size() - 1].x
	for i in steps + 1:
		var z = lerpf(zmin, zmax, i / float(steps)); var y = _prof_y(pts, z)
		var endk = min(z - zmin, zmax - z)
		var wf = clampf(endk / 0.35, 0.0, 1.0); wf = 0.86 + 0.14 * sqrt(wf)
		samples.append([z, y, width * wf])
	var prev = null
	for s in samples:
		var cur = []
		for k in ring + 1:
			var a = PI * k / ring  # 0..PI from right-bottom over the top to left-bottom
			var cx = cos(a); var cy = sin(a)
			var ex: float = sign(cx) * pow(abs(cx), 2.0 / n); var ey: float = pow(abs(cy), 2.0 / n)
			var hh: float = s[1] - y0
			var wtop: float = s[2] * 0.5 * lerpf(1.0, taper, ey)
			cur.append(Vector3(ex * wtop, y0 + ey * hh, -s[0]))
		if prev != null:
			for k in ring:
				var q = [prev[k], cur[k], cur[k + 1], prev[k + 1]]
				for idx in [0, 2, 1, 0, 3, 2]: st.set_uv(Vector2(k / float(ring), s[0])); st.add_vertex(q[idx])
		prev = cur
	# end caps
	for end in [samples[0], samples[samples.size() - 1]]:
		var cz: float = -end[0]; var c = Vector3(0, (y0 + end[1]) * 0.5, cz)
		var ringp = []
		for k in ring + 1:
			var a = PI * k / ring; var cx = cos(a); var cy = sin(a)
			ringp.append(Vector3(sign(cx) * pow(abs(cx), 2.0 / n) * end[2] * 0.5 * lerpf(1.0, taper, pow(abs(cy), 2.0 / n)), y0 + pow(abs(cy), 2.0 / n) * (end[1] - y0), cz))
		var flip: bool = end == samples[0]
		for k in ring:
			var tri = [c, ringp[k], ringp[k + 1]] if flip else [c, ringp[k + 1], ringp[k]]
			for p in tri: st.set_uv(Vector2.ZERO); st.add_vertex(p)
		var tri2 = [ringp[0], ringp[ring], Vector3(0, y0, cz)]
		for p in (tri2 if flip else [tri2[0], tri2[2], tri2[1]]): st.add_vertex(p)

func _prof_y(pts: Array, z: float) -> float:
	for i in pts.size() - 1:
		if z >= pts[i].x and z <= pts[i + 1].x:
			var t = (z - pts[i].x) / max(0.001, pts[i + 1].x - pts[i].x)
			t = t * t * (3.0 - 2.0 * t) if pts.size() > 3 else t
			return lerpf(pts[i].y, pts[i + 1].y, t)
	return pts[pts.size() - 1].y

func _build_body() -> void:
	var key = type if PROFILES.has(type) else "sedan"
	var P = PROFILES[key]
	paint_mat = _paint(color)
	body_root = Node3D.new(); visual.add_child(body_root)
	var body: Array = P.body.duplicate()
	var zr: float = body[0][0]; var zf: float = body[body.size() - 1][0]
	body.insert(0, [zr - 0.02, 0.62]); body.append([zf + 0.02, 0.5])
	var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_loft(st, body, 0.3, S.W + 0.16, 0.92, 5.0)
	st.generate_normals(); var mi = MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = paint_mat; body_root.add_child(mi)
	var gs = SurfaceTool.new(); gs.begin(Mesh.PRIMITIVE_TRIANGLES)
	_loft(gs, P.cab, P.cab[0][1] - 0.05, (S.W + 0.1) * 0.92, 0.78, 3.2)
	gs.generate_normals(); var gm = MeshInstance3D.new(); gm.mesh = gs.commit()
	gm.material_override = _shared("glass") if type != "bus" else _shared("glass"); body_root.add_child(gm)
	# roof skin over the glass (keeps pillars/roof painted)
	var rs = SurfaceTool.new(); rs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cab: Array = P.cab
	var roof = [[cab[1][0] + 0.05, cab[1][1] + 0.015], [cab[2][0] - 0.05, cab[2][1] + 0.015]]
	if type != "bus":
		_loft(rs, [[roof[0][0], roof[0][1]], [lerpf(roof[0][0], roof[1][0], 0.5), roof[0][1] + 0.01], [roof[1][0], roof[1][1]]], roof[0][1] - 0.06, (S.W + 0.1) * 0.92 * 0.8, 0.95, 4.0)
		rs.generate_normals(); var rm = MeshInstance3D.new(); rm.mesh = rs.commit(); rm.material_override = paint_mat; body_root.add_child(rm)
	# bumpers / trim
	var zfront = -zf - 0.05; var zrear = -zr + 0.05
	for zz in [zfront, zrear]:
		var b = MeshInstance3D.new(); var bm = BoxMesh.new(); bm.size = Vector3(S.W + 0.12, 0.22, 0.18); b.mesh = bm; b.position = Vector3(0, 0.42, zz); b.material_override = _shared("trim"); body_root.add_child(b)
	var sk = MeshInstance3D.new(); var skm = BoxMesh.new(); skm.size = Vector3(S.W + 0.2, 0.12, S.len * 0.62); sk.mesh = skm; sk.position = Vector3(0, 0.34, 0); sk.material_override = _shared("trim"); body_root.add_child(sk)
	# details: mirrors, plates, grille, door seams, roof-pillar trim (all merged into one mesh later)
	var cabf: float = -float(P.cab[P.cab.size() - 1][0]); var cy: float = float(P.cab[0][1])
	if type != "bus":
		for sx in [-1.0, 1.0]:
			_detail(Vector3(0.2, 0.12, 0.1), paint_mat, Vector3(sx * (S.W * 0.5 + 0.1), cy + 0.1, cabf + 0.12))
	_detail(Vector3(0.52, 0.12, 0.02), _shared("plate"), Vector3(0, 0.5, zfront - 0.1))
	_detail(Vector3(0.52, 0.12, 0.02), _shared("plate"), Vector3(0, 0.6, zrear + 0.1))
	_detail(Vector3(S.W * 0.55, 0.16, 0.03), _shared("trim"), Vector3(0, 0.62, zfront + 0.04))
	if type == "pickup":
		var bed = MeshInstance3D.new(); var bbm = BoxMesh.new(); bbm.size = Vector3(S.W - 0.1, 0.1, 2.3); bed.mesh = bbm; bed.position = Vector3(0, 1.06, 1.45); bed.material_override = _shared("trim"); body_root.add_child(bed)
	if type == "taxi":
		var sign = MeshInstance3D.new(); var sm = BoxMesh.new(); sm.size = Vector3(0.7, 0.22, 0.3); sign.mesh = sm; sign.position = Vector3(0, 1.58, 0.15)
		var tm = StandardMaterial3D.new(); tm.albedo_color = Color(1, 0.9, 0.5); tm.emission_enabled = true; tm.emission = Color(1, 0.85, 0.4); tm.emission_energy_multiplier = 1.5; sign.material_override = tm; body_root.add_child(sign)
	if type == "police":
		for i in 2:
			var lb = MeshInstance3D.new(); var lbm = BoxMesh.new(); lbm.size = Vector3(0.55, 0.14, 0.26); lb.mesh = lbm; lb.position = Vector3(-0.3 + i * 0.6, 1.55, 0.1)
			var lm = StandardMaterial3D.new(); lm.albedo_color = Color(1, 0.1, 0.1) if i == 0 else Color(0.1, 0.3, 1.0); lm.emission_enabled = true; lm.emission = lm.albedo_color; lm.emission_energy_multiplier = 0.2
			lb.material_override = lm; body_root.add_child(lb); siren_mats.append(lm)
		# black hood + doors two-tone
		var lbl = Label3D.new(); lbl.text = "GAINESVILLE POLICE"; lbl.font_size = 64; lbl.pixel_size = 0.004; lbl.modulate = Color(0.05, 0.1, 0.35); lbl.position = Vector3(S.W * 0.5 + 0.09, 0.78, 0); lbl.rotation.y = PI / 2; body_root.add_child(lbl)
		var lbl2 = lbl.duplicate(); lbl2.position.x = -S.W * 0.5 - 0.09; lbl2.rotation.y = -PI / 2; body_root.add_child(lbl2)
	if type == "armored":
		var lbl = Label3D.new(); lbl.text = "GATOR SECURE"; lbl.font_size = 96; lbl.pixel_size = 0.006; lbl.modulate = Color(0.1, 0.25, 0.1); lbl.position = Vector3(S.W * 0.5 + 0.09, 1.7, 0.6); lbl.rotation.y = PI / 2; body_root.add_child(lbl)
		var lbl2 = lbl.duplicate(); lbl2.position.x = -S.W * 0.5 - 0.09; lbl2.rotation.y = -PI / 2; body_root.add_child(lbl2)
	if type == "bus":
		var lbl = Label3D.new(); lbl.text = "RTS  ·  UF / GAINESVILLE"; lbl.font_size = 96; lbl.pixel_size = 0.008; lbl.modulate = Color(0.1, 0.25, 0.6); lbl.position = Vector3(S.W * 0.5 + 0.09, 1.0, 0); lbl.rotation.y = PI / 2; body_root.add_child(lbl)

func _detail(size: Vector3, mat: Material, pos: Vector3) -> void:
	var mi = MeshInstance3D.new(); var bm = BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.material_override = mat; mi.position = pos; body_root.add_child(mi)

func _build_wheels() -> void:
	for w in wheels:
		var n = Node3D.new(); body_root.add_child(n); n.position = Vector3(w.pos.x * 0.98, S.rad, w.pos.z)
		var spin = Node3D.new(); n.add_child(spin)
		var tire = MeshInstance3D.new(); var tm = CylinderMesh.new(); tm.top_radius = S.rad; tm.bottom_radius = S.rad; tm.height = 0.24; tm.radial_segments = 20
		tire.mesh = tm; tire.rotation.z = PI / 2; tire.material_override = _shared("tire"); spin.add_child(tire)
		var rim = MeshInstance3D.new(); var rm = CylinderMesh.new(); rm.top_radius = S.rad * 0.64; rm.bottom_radius = S.rad * 0.64; rm.height = 0.26; rm.radial_segments = 16
		rim.mesh = rm; rim.rotation.z = PI / 2; rim.material_override = _shared("rim"); spin.add_child(rim)
		for k in 5:
			var sp = MeshInstance3D.new(); var sm = BoxMesh.new(); sm.size = Vector3(0.27, 0.05, S.rad * 1.2); sp.mesh = sm; sp.rotation.x = TAU * k / 5.0; sp.material_override = _shared("trim"); spin.add_child(sp)
		w.node = n; w.spin_node = spin

func _lights() -> void:
	head_mat = StandardMaterial3D.new(); head_mat.albedo_color = Color(0.9, 0.9, 0.9); head_mat.emission_enabled = true; head_mat.emission = Color(1, 0.95, 0.85); head_mat.emission_energy_multiplier = 0.3
	brake_mat = StandardMaterial3D.new(); brake_mat.albedo_color = Color(0.5, 0.02, 0.02); brake_mat.emission_enabled = true; brake_mat.emission = Color(1, 0.05, 0.03); brake_mat.emission_energy_multiplier = 0.6
	if type == "sports": return
	var zf = -S.len * 0.5 - 0.02; var zr = S.len * 0.5 + 0.02
	var yl = 0.72 if type in ["sedan", "taxi", "police", "hatch"] else 0.95
	if type == "bus": yl = 0.9
	for sx in [-1.0, 1.0]:
		var h = MeshInstance3D.new(); var hm = BoxMesh.new(); hm.size = Vector3(0.38, 0.12, 0.06); h.mesh = hm; h.position = Vector3(sx * (S.W * 0.5 - 0.15), yl, zf + 0.08); h.material_override = head_mat; body_root.add_child(h)
		var t = MeshInstance3D.new(); var tm = BoxMesh.new(); tm.size = Vector3(0.36, 0.14, 0.06); t.mesh = tm; t.position = Vector3(sx * (S.W * 0.5 - 0.15), yl + 0.04, zr - 0.08); t.material_override = brake_mat; body_root.add_child(t)

func add_headlights() -> void:
	# real spotlights, only for the player and a few nearby cars
	if headlights.size() > 0: return
	for sx in [-0.6, 0.6]:
		var sl = SpotLight3D.new(); sl.spot_range = 45.0; sl.spot_angle = 28.0; sl.light_energy = 0.0; sl.light_color = Color(1, 0.95, 0.85); sl.spot_attenuation = 0.8
		sl.position = Vector3(sx, 0.75, -S.len * 0.5); sl.rotation.x = -0.08; sl.shadow_enabled = false; add_child(sl); headlights.append(sl)

func remove_headlights() -> void:
	for h in headlights: h.queue_free()
	headlights.clear()

func set_night(n: float) -> void:
	head_mat.emission_energy_multiplier = 0.3 + n * 6.0
	for h in headlights: h.light_energy = n * 5.0

var player_driven = false
func _physics_process(dt: float) -> void:
	if wrecked:
		throttle = 0; brake = 1; steer_in = 0
	var B = global_transform.basis
	var fwd = -B.z; var right = B.x; var up = B.y
	var v = linear_velocity
	speed = v.dot(fwd)
	var spd: float = abs(speed)
	# steering (speed-sensitive)
	var max_steer = lerpf(0.62, 0.14, clampf(spd / 45.0, 0.0, 1.0))
	steer = move_toward(steer, steer_in * max_steer, dt * (2.6 if abs(steer_in) > 0.01 else 5.0))
	var space = get_world_3d().direct_space_state
	grounded = 0
	var rest = 0.38; var k_spring: float = mass * 9.8 / 4.0 / 0.12; var c_damp: float = 2.0 * sqrt(k_spring * mass / 4.0) * 0.62   # firmer, well-damped (no boaty bouncing)
	var drive_n = 4.0 if S.get("awd", false) else 2.0
	var eng = 0.0
	if throttle > 0.0:
		eng = throttle * S.eng * clampf(1.0 - pow(max(speed, 0.0) / S.top, 2.0), 0.0, 1.0) * (1.4 if speed < 8.0 else 1.0)
	var rev = brake > 0.1 and speed < 1.2 and throttle <= 0.0
	if rev: eng = -brake * S.eng * 0.45 * clampf(1.0 - abs(speed) / 12.0, 0.0, 1.0)
	slip_amount = 0.0
	var comps = []
	for w in wheels:
		var origin: Vector3 = global_transform * w.pos
		var to = origin - up * (rest + S.rad)
		var q = PhysicsRayQueryParameters3D.create(origin, to); q.exclude = [get_rid()]; q.collision_mask = 1
		var hit = space.intersect_ray(q)
		w.contact = not hit.is_empty()
		if not w.contact:
			w.comp = 0.0; comps.append(0.0); continue
		grounded += 1
		var dist: float = origin.distance_to(hit.position) - S.rad
		var comp = clampf(rest - dist, 0.0, rest)
		var r: Vector3 = hit.position - global_position
		var pv = v + angular_velocity.cross(r)
		var comp_vel: float = (comp - w.comp) / dt
		w.comp = comp; comps.append(comp)
		var fz = maxf(0.0, k_spring * comp + c_damp * comp_vel)
		var n: Vector3 = hit.normal
		apply_force(n * fz, r)
		# tyre frame
		var wf = fwd
		if w.front: wf = fwd.rotated(up, -steer)
		wf = (wf - n * wf.dot(n)).normalized(); var wr = wf.cross(n).normalized() * -1.0
		var vlong = pv.dot(wf); var vlat = pv.dot(wr)
		var mu: float = S.grip * (0.62 if (handbrake and not w.front) else 1.0)
		var alpha = atan2(vlat, abs(vlong) + 1.5)
		var fy = -mu * fz * sin(1.45 * atan(7.0 * alpha))
		if player_driven and spd > 1.0: fy *= 0.15
		var fx = 0.0
		var driven: bool = (not w.front) or drive_n > 2.0
		if driven: fx += eng / drive_n
		if brake > 0.0 and not rev:
			fx -= sign(vlong) * min(brake * mu * fz * 1.05, abs(vlong) * mass * 0.25 / dt / 4.0)
		if handbrake and not w.front:
			fx -= sign(vlong) * min(mu * fz * 0.8, abs(vlong) * mass * 0.25 / dt / 4.0)
		fx -= vlong * 22.0  # rolling resistance
		var fmax = mu * fz * 1.08
		var fl = Vector2(fx, fy).length()
		if fl > fmax:
			var sc = fmax / fl; fx *= sc; fy *= sc
			w.slip = 1.0
		else: w.slip = 0.0
		slip_amount = max(slip_amount, abs(alpha) * 2.0 + (0.6 if (driven and throttle > 0.8 and spd < 7.0 and S.eng > 9000) else 0.0) + (0.5 if handbrake and spd > 6 and not w.front else 0.0))
		apply_force(wf * fx + wr * fy, r)
		w.spin += vlong * dt / S.rad
	# arcade assists: the car goes where you point it (yaw follows steering, no sideways skating, no wobble)
	if grounded >= 3 and spd > 1.0:
		var wb: float = abs(S.wb) if S.has("wb") else S.len * 0.6
		var want_yaw = -speed * tan(steer) / wb
		# cap lateral acceleration so high-speed steering is calm instead of twitchy
		var lat_max: float = 12.5 * S.grip / 1.6 if player_driven else 9.0
		var ymax: float = lat_max / max(spd, 1.0)
		want_yaw = clampf(want_yaw, -ymax, ymax)
		var av = angular_velocity; var yawv: float = av.dot(up)
		if player_driven:
			# drive yaw rate and velocity directly: no tyre-force fighting, no fishtailing
			var k = clampf(dt * (4.0 if handbrake else 11.0), 0.0, 1.0)
			var want_y = want_yaw * (1.35 if handbrake else 1.0)
			var nyaw = lerpf(yawv, want_y, k)
			var rp = (av - up * yawv) * clampf(1.0 - dt * 8.0, 0.0, 1.0)
			angular_velocity = rp + up * nyaw
			var vlat_b = v.dot(right)
			var grip_k = clampf(dt * (1.2 if handbrake else 9.0), 0.0, 1.0)
			linear_velocity = v - right * vlat_b * grip_k
		elif not handbrake:
			apply_torque(up * (want_yaw - yawv) * mass * 1.2)
			apply_central_force(-right * v.dot(right) * mass * 0.8 * clampf(spd / 10.0, 0.3, 1.0))
			apply_torque(-(av - up * yawv) * mass * 0.9)
	# anti-roll bars
	if comps.size() == 4:
		for pair in [[0, 1], [2, 3]]:
			if not (wheels[pair[0]].contact and wheels[pair[1]].contact): continue
			var d: float = comps[pair[0]] - comps[pair[1]]; var f: float = d * mass * 45.0
			apply_force(up * f, global_transform.basis * wheels[pair[0]].pos)
			apply_force(up * -f, global_transform.basis * wheels[pair[1]].pos)
	# aero drag + downforce
	apply_central_force(-v * v.length() * 0.42 - up * v.length_squared() * 0.9)
	# air control / self-righting
	if grounded == 0:
		airtime += dt
		apply_torque(-angular_velocity * mass * 0.8)
		var tilt = up.cross(Vector3.UP)
		apply_torque(tilt * mass * 3.0)
	else:
		airtime = 0.0
	if up.y < 0.3 and spd < 2.0:
		flip_t += dt
		if flip_t > 2.5:
			flip_t = 0.0
			global_transform = Transform3D(Basis(Vector3.UP, atan2(-fwd.x, -fwd.z)), global_position + Vector3(0, 1.2, 0))
			linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO; reset_physics_interpolation()
	else: flip_t = 0.0
	# impacts (velocity change not explained by our own forces)
	var dv = (linear_velocity - prev_vel).length()
	if dv > 7.0 and game: game.on_car_impact(self, dv)
	prev_vel = linear_velocity
	brake_mat.emission_energy_multiplier = 3.5 if (brake > 0.1 and not rev) else 0.6

func _process(dt: float) -> void:
	for w in wheels:
		var n: Node3D = w.node
		if n == null: continue
		if type == "sports":
			var base: Transform3D = w.base
			var t = base
			n.transform = base * Transform3D(Basis(Vector3(1, 0, 0), -w.spin), Vector3.ZERO)
			if w.front: n.transform = base * Transform3D(Basis(Vector3.UP, steer) * Basis(Vector3(1, 0, 0), -w.spin), Vector3.ZERO)
		else:
			n.position.y = S.rad + 0.25 - (0.38 - w.comp) if w.contact else S.rad - 0.13
			n.position.y = clampf(n.position.y, S.rad - 0.13, S.rad + 0.2)
			n.rotation.y = steer if w.front else 0.0
			w.spin_node.rotation.x = -w.spin
	if siren_on and siren_mats.size() == 2:
		var ph = fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25
		siren_mats[0].emission_energy_multiplier = 9.0 if ph else 0.2
		siren_mats[1].emission_energy_multiplier = 0.2 if ph else 9.0
	elif siren_mats.size() == 2:
		siren_mats[0].emission_energy_multiplier = 0.2; siren_mats[1].emission_energy_multiplier = 0.2

func damage(amount: float) -> void:
	if wrecked: return
	hp -= amount
	if hp <= 0.0:
		wrecked = true
		paint_mat.albedo_color = paint_mat.albedo_color.darkened(0.75); paint_mat.metallic = 0.1; paint_mat.roughness = 0.9; paint_mat.clearcoat = 0.0
		if game: game.on_car_wrecked(self)

func heading() -> float:
	var f = -global_transform.basis.z; return atan2(f.x, f.z)
