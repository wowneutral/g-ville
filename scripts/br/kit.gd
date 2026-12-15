extends RefCounted
## Geometry + material toolkit for the Backrooms chunk generators.

static var _mats = {}
static var _tex = {}
static var _scenes = {}
static var noise_tex: Texture2D
static var noise_nrm: Texture2D

static func tex(path: String) -> Texture2D:
	if _tex.has(path): return _tex[path]
	var t = load(path) if ResourceLoader.exists(path) else null
	_tex[path] = t; return t

## PBR material from an ambientCG set in res://tex/pbr/<id>/
static func pbr(id: String, tint = Color(1, 1, 1), scale = 1.0, rough_mul = 1.0, triplanar = true, extra = {}) -> StandardMaterial3D:
	var key = "%s_%s_%.2f_%.2f_%s_%s" % [id, tint.to_html(), scale, rough_mul, triplanar, str(extra)]
	if _mats.has(key): return _mats[key]
	var m = StandardMaterial3D.new(); var d = "res://tex/pbr/%s/" % id
	m.albedo_texture = tex(d + "albedo.jpg"); m.albedo_color = tint
	var n = tex(d + "normal.jpg")
	if n: m.normal_enabled = true; m.normal_texture = n; m.normal_scale = extra.get("normal", 1.0)
	var r = tex(d + "rough.jpg")
	if r: m.roughness_texture = r; m.roughness = rough_mul; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	else: m.roughness = 0.8 * rough_mul
	var a = tex(d + "ao.jpg")
	if a: m.ao_enabled = true; m.ao_texture = a; m.ao_light_affect = 0.3
	if triplanar: m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE * scale; m.uv1_triplanar_sharpness = 4.0
	else: m.uv1_scale = Vector3(scale, scale, scale)
	if extra.has("metal"): m.metallic = extra.metal
	if extra.has("emission"): m.emission_enabled = true; m.emission = extra.emission; m.emission_energy_multiplier = extra.get("emission_energy", 1.0)
	if extra.has("clearcoat"): m.clearcoat_enabled = true; m.clearcoat = extra.clearcoat; m.clearcoat_roughness = 0.1
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = m; return m

static func flat(c: Color, rough = 0.8, metal = 0.0, emit = 0.0) -> StandardMaterial3D:
	var key = "flat_%s_%.2f_%.2f_%.2f" % [c.to_html(), rough, metal, emit]
	if _mats.has(key): return _mats[key]
	var m = StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal
	if emit > 0.0: m.emission_enabled = true; m.emission = Color(c.r, c.g, c.b); m.emission_energy_multiplier = emit
	_mats[key] = m; return m

static func scene(id: String) -> PackedScene:
	if _scenes.has(id): return _scenes[id]
	var p = "res://assets/ph/%s/%s.gltf" % [id, id]
	var s = load(p) if ResourceLoader.exists(p) else null
	_scenes[id] = s; return s

## Water with refraction, depth tint, waves and fresnel reflections.
static func water(deep = Color(0.02, 0.07, 0.08), shallow = Color(0.12, 0.3, 0.3), wave = 0.25, clarity = 6.0) -> ShaderMaterial:
	var key = "water_%s_%s_%.2f" % [deep.to_html(), shallow.to_html(), wave]
	if _mats.has(key): return _mats[key]
	var m = ShaderMaterial.new(); m.shader = load("res://shaders/br_water.gdshader")
	m.set_shader_parameter("deep", deep); m.set_shader_parameter("shallow", shallow); m.set_shader_parameter("wave", wave); m.set_shader_parameter("clarity", clarity)
	if noise_nrm: m.set_shader_parameter("noise_nrm", noise_nrm)
	_mats[key] = m; return m

# ------------------------------------------------------------------ mesh builder (per material, per chunk)
class Builder:
	var st = {}       # material -> SurfaceTool
	var body: StaticBody3D
	var root: Node3D
	func _init(r: Node3D) -> void:
		root = r; body = StaticBody3D.new(); root.add_child(body)
	func _s(m: Material) -> SurfaceTool:
		if not st.has(m):
			var s = SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); st[m] = s
		return st[m]
	func quad(m: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uvs = null) -> void:
		var s = _s(m); var n = (b - a).cross(d - a).normalized()
		var U = uvs if uvs != null else [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		var P = [a, b, c, d]
		for k in [0, 2, 1, 0, 3, 2]: s.set_normal(n); s.set_uv(U[k]); s.add_vertex(P[k])
	func box(m: Material, c: Vector3, size: Vector3, collide = true, faces = 63) -> void:
		var h = size * 0.5
		var x0 = c.x - h.x; var x1 = c.x + h.x; var y0 = c.y - h.y; var y1 = c.y + h.y; var z0 = c.z - h.z; var z1 = c.z + h.z
		if faces & 1: quad(m, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1))
		if faces & 2: quad(m, Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0))
		if faces & 4: quad(m, Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1))
		if faces & 8: quad(m, Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0))
		if faces & 16: quad(m, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0))
		if faces & 32: quad(m, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1))
		if collide: col(c, size)
	func col(c: Vector3, size: Vector3, rot = 0.0) -> void:
		var cs = CollisionShape3D.new(); var b = BoxShape3D.new(); b.size = size; cs.shape = b; cs.position = c; cs.rotation.y = rot; body.add_child(cs)
	func cyl(m: Material, a: Vector3, b: Vector3, r: float, seg = 10, collide = false) -> void:
		var s = _s(m); var ax = (b - a).normalized(); var u = ax.cross(Vector3(0.31, 0.2, 1).normalized()).normalized(); var v = ax.cross(u)
		for i in seg:
			var t0 = TAU * i / seg; var t1 = TAU * (i + 1) / seg
			var d0 = u * cos(t0) + v * sin(t0); var d1 = u * cos(t1) + v * sin(t1)
			var P = [a + d0 * r, a + d1 * r, b + d1 * r, b + d0 * r]; var N = [d0, d1, d1, d0]
			for k in [0, 1, 2, 0, 2, 3]: s.set_normal(N[k]); s.set_uv(Vector2(i / float(seg), (P[k] - a).dot(ax))); s.add_vertex(P[k])
		if collide:
			var cs = CollisionShape3D.new(); var sh = CylinderShape3D.new(); sh.radius = r; sh.height = a.distance_to(b); cs.shape = sh
			cs.position = (a + b) * 0.5; if abs(ax.y) < 0.9: cs.look_at_from_position(cs.position, b, Vector3.UP); cs.rotate_object_local(Vector3.RIGHT, PI / 2)
			body.add_child(cs)
	## wall segment from a to b (floor-level points) with height h, thickness t; optional door gap [center_t, width, height]
	func wall(m: Material, a: Vector3, b: Vector3, h: float, t = 0.2, door = null) -> void:
		var d = (b - a); var L = d.length(); var dir = d / L; var yaw = atan2(dir.x, dir.z)
		var segs = [[0.0, L, 0.0, h]]
		if door != null:
			var dc = door[0]; var dw = door[1] * 0.5; var dh = door[2]
			segs = [[0.0, dc - dw, 0.0, h], [dc + dw, L, 0.0, h], [dc - dw, dc + dw, dh, h]]
		for sg in segs:
			if sg[1] - sg[0] < 0.01 or sg[3] - sg[2] < 0.01: continue
			var mid = a + dir * (sg[0] + sg[1]) * 0.5 + Vector3(0, (sg[2] + sg[3]) * 0.5, 0)
			var size = Vector3(t, sg[3] - sg[2], sg[1] - sg[0])
			var bs = Basis(Vector3.UP, yaw)
			var hx = bs.x * t * 0.5; var hz = bs.z * size.z * 0.5; var hy = Vector3(0, size.y * 0.5, 0)
			var c = mid
			quad(m, c - hx - hz - hy, c - hx + hz - hy, c - hx + hz + hy, c - hx - hz + hy)
			quad(m, c + hx + hz - hy, c + hx - hz - hy, c + hx - hz + hy, c + hx + hz + hy)
			quad(m, c - hx + hz - hy, c + hx + hz - hy, c + hx + hz + hy, c - hx + hz + hy)
			quad(m, c + hx - hz - hy, c - hx - hz - hy, c - hx - hz + hy, c + hx - hz + hy)
			var cs = CollisionShape3D.new(); var bx = BoxShape3D.new(); bx.size = size; cs.shape = bx; cs.position = c; cs.rotation.y = yaw; body.add_child(cs)
	## lumpy ellipsoid (foliage, rocks)
	func blob(m: Material, c: Vector3, r: Vector3, seg = 10) -> void:
		var s = _s(m); var rings = seg / 2
		var P = func(i, j):
			var th = PI * i / rings; var ph = TAU * j / seg
			var d = Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var k = 1.0 + 0.18 * sin(ph * 3.0 + c.x) * sin(th * 4.0 + c.z)
			return [c + d * r * k, d]
		for i in rings:
			for j in seg:
				var q = [P.call(i, j), P.call(i + 1, j), P.call(i + 1, j + 1), P.call(i, j + 1)]
				for idx in [0, 2, 1, 0, 3, 2]: s.set_normal(q[idx][1]); s.set_uv(Vector2(float(j) / seg, float(i) / rings)); s.add_vertex(q[idx][0])
	func commit(shadow = true) -> void:
		for m in st:
			var s: SurfaceTool = st[m]
			s.generate_tangents()
			var mi = MeshInstance3D.new(); mi.mesh = s.commit(); mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
		st.clear()
	func prop(id: String, pos: Vector3, yaw = 0.0, scl = 1.0, collide_size = Vector3.ZERO) -> Node3D:
		var sc = load("res://scripts/br/kit.gd").scene(id)
		if sc == null: return null
		var n = sc.instantiate(); n.position = pos; n.rotation.y = yaw; n.scale = Vector3.ONE * scl; root.add_child(n)
		if collide_size != Vector3.ZERO: col(pos + Vector3(0, collide_size.y * 0.5, 0), collide_size, yaw)
		return n
