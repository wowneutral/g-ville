extends Node3D
## Custom procedural character: stylised-realistic proportions, photo faces for Glenn & Laith,
## hand-written animation (idle / walk / run / sprint / punch combo / kick / aim / recoil / knockdown).

static var _mesh_cache = {}
static var _mat_cache = {}
static var _face_tex = {}

var kind = "npc"
var speed = 0.0
var yaw = 0.0
var down_t = 0.0
var fall = 0.0
var punch_t = 0.0
var punch_kind = 0
var kick_t = 0.0
var flinch_t = 0.0
var aim = false
var aim_pitch = 0.0
var weapon = "fists"
var recoil = 0.0
var phase = 0.0
var t = 0.0
var gesture_t = 0.0
var _hidden = false
var cop = false
var fall_dir = 1.0
var drink_t = 0.0
var bottle: Node3D

var body: Node3D
var hips: Node3D
var spine: Node3D
var neck: Node3D
var head: Node3D
var sh = [null, null]
var el = [null, null]
var hand = [null, null]
var th = [null, null]
var kn = [null, null]
var an = [null, null]
var gun_pistol: Node3D
var gun_rifle: Node3D
var face_mi: MeshInstance3D
var muzzle: Node3D

const OUTFIT = {
	"glenn": {"top": Color(0.13, 0.42, 0.22), "bottom": Color(0.16, 0.18, 0.24), "shoes": Color(0.92, 0.92, 0.9), "skin": Color(0.93, 0.79, 0.67), "hair": Color(0.04, 0.035, 0.03), "hair_style": "short", "face": "f_g_stare", "sleeves": "short", "build": 0.96},
	"laith": {"top": Color(0.06, 0.06, 0.07), "bottom": Color(0.12, 0.12, 0.14), "shoes": Color(0.75, 0.08, 0.1), "skin": Color(0.9, 0.74, 0.62), "hair": Color(0.07, 0.05, 0.04), "hair_style": "curly", "face": "f_l_2", "sleeves": "short", "build": 1.02},
	"cop": {"top": Color(0.1, 0.14, 0.26), "bottom": Color(0.09, 0.11, 0.18), "shoes": Color(0.04, 0.04, 0.04), "hair_style": "copcap", "sleeves": "short"},
}
const SKINS = [Color(0.96, 0.82, 0.7), Color(0.88, 0.7, 0.55), Color(0.74, 0.54, 0.38), Color(0.56, 0.38, 0.25), Color(0.38, 0.25, 0.17), Color(0.93, 0.76, 0.62)]
const HAIRS = [Color(0.05, 0.04, 0.03), Color(0.2, 0.12, 0.06), Color(0.42, 0.26, 0.12), Color(0.75, 0.6, 0.35), Color(0.55, 0.52, 0.5), Color(0.12, 0.08, 0.05)]
const TOPS = [Color(0.85, 0.85, 0.85), Color(0.12, 0.12, 0.14), Color(0.65, 0.12, 0.12), Color(0.1, 0.25, 0.55), Color(0.95, 0.45, 0.1), Color(0.2, 0.45, 0.25), Color(0.55, 0.5, 0.42), Color(0.45, 0.2, 0.5), Color(0.9, 0.8, 0.3), Color(0.35, 0.6, 0.75)]
const BOTTOMS = [Color(0.15, 0.2, 0.32), Color(0.1, 0.1, 0.1), Color(0.45, 0.4, 0.3), Color(0.3, 0.3, 0.32), Color(0.55, 0.5, 0.4), Color(0.12, 0.16, 0.24)]

static func _mat(key: String, col: Color, rough = 0.8, metal = 0.0) -> StandardMaterial3D:
	var k = "%s_%s" % [key, col.to_html()]
	if _mat_cache.has(k): return _mat_cache[k]
	var m = StandardMaterial3D.new(); m.albedo_color = col; m.roughness = rough; m.metallic = metal
	if key == "cloth" or key == "skin": m.rim_enabled = true; m.rim = 0.12; m.rim_tint = 0.6
	_mat_cache[k] = m; return m

static func _caps(r: float, h: float) -> Mesh:
	var k = "cap_%.3f_%.3f" % [r, h]
	if _mesh_cache.has(k): return _mesh_cache[k]
	var c = CapsuleMesh.new(); c.radius = r; c.height = max(h, r * 2.0 + 0.001); c.radial_segments = 12; c.rings = 4
	_mesh_cache[k] = c; return c

static func _sphere(r: float, hemi = false) -> Mesh:
	var k = "sph_%.3f_%s" % [r, hemi]
	if _mesh_cache.has(k): return _mesh_cache[k]
	var s = SphereMesh.new(); s.radius = r; s.height = r * (1.0 if hemi else 2.0); s.is_hemisphere = hemi; s.radial_segments = 18; s.rings = 10
	_mesh_cache[k] = s; return s

static func _box(x: float, y: float, z: float) -> Mesh:
	var k = "box_%.3f_%.3f_%.3f" % [x, y, z]
	if _mesh_cache.has(k): return _mesh_cache[k]
	var b = BoxMesh.new(); b.size = Vector3(x, y, z); _mesh_cache[k] = b; return b

static func _torso_mesh() -> Mesh:
	if _mesh_cache.has("torso"): return _mesh_cache.torso
	var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings = [[0.0, 0.15, 0.105], [0.12, 0.155, 0.11], [0.26, 0.17, 0.115], [0.4, 0.2, 0.12], [0.5, 0.205, 0.115], [0.56, 0.17, 0.1], [0.6, 0.08, 0.07]]
	var seg = 16; var prev = null
	for r in rings:
		var cur = []
		for i in seg + 1:
			var a = TAU * i / seg; var cx = cos(a); var cz = sin(a)
			cur.append(Vector3(sign(cx) * pow(abs(cx), 0.7) * r[1], r[0], sign(cz) * pow(abs(cz), 0.8) * r[2]))
		if prev != null:
			for i in seg:
				var q = [prev[i], prev[i + 1], cur[i + 1], cur[i]]
				for idx in [0, 1, 2, 0, 2, 3]: st.add_vertex(q[idx])
		prev = cur
	st.generate_normals(); var m = st.commit(); _mesh_cache.torso = m; return m

static func _face_plate() -> Mesh:
	if _mesh_cache.has("face"): return _mesh_cache.face
	var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var W = 2.3; var t0 = 0.14 * PI; var tl = 0.74 * PI; var NU = 24; var NV = 18
	var grid = []
	for j in NV + 1:
		var row = []; var thv = t0 + tl * j / float(NV)
		for i in NU + 1:
			var ph = -W * 0.5 + W * i / float(NU)
			row.append([Vector3(sin(ph) * sin(thv), cos(thv), cos(ph) * sin(thv)), Vector2(i / float(NU), j / float(NV))])
		grid.append(row)
	for j in NV:
		for i in NU:
			var q = [grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]]
			for k in [0, 2, 1, 0, 3, 2]: st.set_normal(q[k][0].normalized()); st.set_uv(q[k][1]); st.add_vertex(q[k][0])
	var m = st.commit(); _mesh_cache.face = m; return m

static func _painted_face(skin: Color, seed: int) -> Texture2D:
	var k = "%s_%d" % [skin.to_html(), seed % 4]
	if _face_tex.has(k): return _face_tex[k]
	var S = 128; var img = Image.create(S, S, false, Image.FORMAT_RGBA8); img.fill(skin)
	var r = RandomNumberGenerator.new(); r.seed = seed
	var eye_y = 54 + r.randi_range(-2, 2); var sep = 19 + r.randi_range(-2, 2)
	for side in [-1, 1]:
		var cx = 64 + side * sep
		_disc(img, cx, eye_y, 7, Color(0.96, 0.95, 0.93)); _disc(img, cx, eye_y, 4, [Color(0.25, 0.15, 0.08), Color(0.2, 0.35, 0.5), Color(0.12, 0.08, 0.05)][seed % 3]); _disc(img, cx, eye_y, 2, Color(0.02, 0.02, 0.02))
		for x in range(cx - 9, cx + 10):
			for w in 3: img.set_pixel(x, eye_y - 12 - w + int(abs(x - cx) * 0.15), skin.darkened(0.6))
	for y in range(58, 80): img.set_pixel(64, y, skin.darkened(0.12)); img.set_pixel(65, y, skin.darkened(0.08))
	for x in range(56, 74): img.set_pixel(x, 80, skin.darkened(0.2))
	var mw = 12 + r.randi_range(-2, 3)
	for x in range(64 - mw, 64 + mw):
		var yy = 94 + int(pow((x - 64) / float(mw), 2) * -3.0)
		img.set_pixel(x, yy, Color(0.45, 0.18, 0.16)); img.set_pixel(x, yy + 1, Color(0.6, 0.3, 0.27))
	img.generate_mipmaps()
	var tx = ImageTexture.create_from_image(img); _face_tex[k] = tx; return tx

static func _disc(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(cy - r, cy + r + 1):
		for x in range(cx - r, cx + r + 1):
			if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r: img.set_pixel(x, y, c)

func _part(parent: Node3D, mesh: Mesh, mat: Material, pos = Vector3.ZERO, rot = Vector3.ZERO, scl = Vector3.ONE) -> MeshInstance3D:
	var mi = MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat; mi.position = pos; mi.rotation = rot; mi.scale = scl
	parent.add_child(mi); return mi

func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var n = Node3D.new(); n.position = pos; parent.add_child(n); return n

func setup(o = {}) -> void:
	var out: Dictionary = o.get("outfit", {})
	var who = o.get("who", "")
	var robot = o.get("robot", "")
	if robot in ["glenn", "laith"]: who = robot
	if who != "": out = OUTFIT[who]; kind = who
	cop = o.get("cop", false)
	if cop: out = OUTFIT.cop; kind = "cop"
	var female = o.get("female", randf() < 0.45 and who == "" and not cop)
	var skin: Color = out.get("skin", SKINS[randi() % SKINS.size()])
	var top: Color = out.get("top", TOPS[randi() % TOPS.size()])
	var bottom: Color = out.get("bottom", BOTTOMS[randi() % BOTTOMS.size()])
	var shoes: Color = out.get("shoes", [Color(0.95, 0.95, 0.95), Color(0.1, 0.1, 0.1), Color(0.35, 0.22, 0.12)][randi() % 3])
	var hair: Color = out.get("hair", HAIRS[randi() % HAIRS.size()])
	var styles = ["long", "bun", "ponytail"] if female else ["short", "short", "buzz", "bald", "cap", "curly"]
	var hstyle: String = out.get("hair_style", styles[randi() % styles.size()])
	var build: float = out.get("build", randf_range(0.92, 1.08))
	var sleeves: String = out.get("sleeves", ["short", "long", "short"][randi() % 3])
	var ms = _mat("skin", skin, 0.65); var mt = _mat("cloth", top, 0.85); var mb = _mat("cloth", bottom, 0.9); var mshoe = _mat("cloth", shoes, 0.6); var mh = _mat("hair", hair, 0.9)
	var w = build * (0.92 if female else 1.0)
	body = _joint(self, Vector3.ZERO)
	hips = _joint(body, Vector3(0, 0.95, 0))
	_part(hips, _caps(0.13, 0.34), mb, Vector3(0, -0.02, 0), Vector3(0, 0, PI / 2), Vector3(1, w, 0.8))
	spine = _joint(hips, Vector3(0, 0.05, 0))
	_part(spine, _torso_mesh(), mt, Vector3.ZERO, Vector3.ZERO, Vector3(w * (0.9 if female else 1.0), 1.0, 1.0))
	if cop:
		_part(spine, _box(0.36, 0.06, 0.24), _mat("cloth", Color(0.05, 0.05, 0.05), 0.5), Vector3(0, 0.02, 0))
		_part(spine, _box(0.05, 0.06, 0.01), _mat("metal", Color(0.95, 0.8, 0.3), 0.3, 0.9), Vector3(0.09, 0.42, 0.12))
	neck = _joint(spine, Vector3(0, 0.56, 0))
	_part(neck, _caps(0.052, 0.14), ms, Vector3(0, 0.04, 0))
	head = _joint(neck, Vector3(0, 0.1, 0.0))
	var hs = 1.24 if who != "" else 1.0
	var hr = 0.118 * hs
	_part(head, _sphere(0.118), ms, Vector3(0, 0.11 * hs, 0), Vector3.ZERO, Vector3(0.9, 1.05, 0.98) * hs)
	var fm = StandardMaterial3D.new(); fm.roughness = 0.75; fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; fm.alpha_scissor_threshold = 0.25; fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	if who != "":
		fm.albedo_texture = load("res://assets/%s.png" % out.face); fm.emission_enabled = true; fm.emission_texture = fm.albedo_texture; fm.emission_enabled = false; fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fm.albedo_color = Color(0.88, 0.86, 0.85)
	else: fm.albedo_texture = _painted_face(skin, randi())
	face_mi = _part(head, _face_plate(), fm, Vector3(0, 0.11 * hs, 0.004), Vector3.ZERO, Vector3(0.9, 1.05, 0.98) * hr * (1.06 if who != "" else 1.03))
	for s in [-1, 1]: _part(head, _sphere(0.026), ms, Vector3(s * hr * 0.88, 0.1 * hs, -0.01), Vector3.ZERO, Vector3(0.5, 1.0, 0.8))
	if who != "": _part(head, _sphere(0.118), mh, Vector3(0, 0.12 * hs, -0.045 * hs), Vector3.ZERO, Vector3(0.9, 1.02, 0.88) * hs)
	else: _hair(hstyle, mh, hs, hr)
	for i in 2:
		var s = -1.0 if i == 0 else 1.0
		sh[i] = _joint(spine, Vector3(s * 0.205 * w, 0.49, 0))
		_part(sh[i], _sphere(0.068), mt, Vector3.ZERO)
		_part(sh[i], _caps(0.058 * w, 0.3), mt, Vector3(0, -0.14, 0))
		el[i] = _joint(sh[i], Vector3(0, -0.29, 0))
		_part(el[i], _caps(0.047, 0.28), mt if sleeves == "long" else ms, Vector3(0, -0.13, 0))
		hand[i] = _joint(el[i], Vector3(0, -0.28, 0))
		_part(hand[i], _box(0.07, 0.1, 0.045), ms, Vector3(0, -0.035, 0))
		_part(hand[i], _caps(0.022, 0.07), ms, Vector3(s * -0.035, -0.02, 0.025), Vector3(0.6, 0, s * 0.5))
	for i in 2:
		var s = -1.0 if i == 0 else 1.0
		th[i] = _joint(hips, Vector3(s * 0.095 * w, -0.02, 0))
		_part(th[i], _caps(0.078 * w, 0.48), mb, Vector3(0, -0.22, 0))
		kn[i] = _joint(th[i], Vector3(0, -0.45, 0))
		_part(kn[i], _caps(0.062, 0.46), mb, Vector3(0, -0.21, 0))
		an[i] = _joint(kn[i], Vector3(0, -0.44, 0))
		_part(an[i], _box(0.1, 0.08, 0.25), mshoe, Vector3(0, -0.02, 0.05))
		_part(an[i], _box(0.104, 0.025, 0.26), _mat("cloth", Color(0.9, 0.9, 0.88), 0.7), Vector3(0, -0.055, 0.05))
	var gm = _mat("metal", Color(0.08, 0.08, 0.09), 0.35, 0.8)
	gun_pistol = _joint(hand[1], Vector3(0, -0.06, 0.03))
	_part(gun_pistol, _box(0.035, 0.05, 0.2), gm, Vector3(0, 0.0, 0.07)); _part(gun_pistol, _box(0.03, 0.1, 0.05), gm, Vector3(0, -0.05, 0.0), Vector3(0.25, 0, 0))
	gun_rifle = _joint(hand[1], Vector3(0, -0.05, 0.02))
	_part(gun_rifle, _box(0.05, 0.08, 0.5), gm, Vector3(0, 0.01, 0.15)); _part(gun_rifle, _box(0.022, 0.022, 0.32), gm, Vector3(0, 0.02, 0.55))
	_part(gun_rifle, _box(0.04, 0.14, 0.05), gm, Vector3(0, -0.08, 0.2), Vector3(0.2, 0, 0)); _part(gun_rifle, _box(0.045, 0.09, 0.2), gm, Vector3(0, -0.02, -0.17))
	_part(gun_rifle, _box(0.03, 0.04, 0.09), gm, Vector3(0, 0.075, 0.12))
	gun_pistol.rotation.x = PI / 2; gun_rifle.rotation.x = PI / 2
	muzzle = _joint(hand[1], Vector3(0, -0.45, 0.04))
	gun_pistol.visible = false; gun_rifle.visible = false
	scale = Vector3.ONE * o.get("scale", randf_range(0.94, 1.04) * (0.95 if female else 1.0))
	phase = randf() * TAU
	if robot != "": _robotize(robot, hr, hs)
	if o.get("boss", false): _bossify(hr, hs)

func _hair(style: String, mh: Material, hs: float, hr: float) -> void:
	var c = Vector3(0, 0.11 * hs, 0)
	match style:
		"short", "curly", "buzz":
			var k = 1.06 if style == "short" else (1.1 if style == "curly" else 1.02)
			_part(head, _sphere(hr, true), mh, c + Vector3(0, hr * 0.12, -0.012), Vector3(-0.35, 0, 0), Vector3(0.95, 0.9, 1.05) * k / hs * hs)
			if style == "curly":
				for i in 9:
					var a = TAU * i / 9.0
					_part(head, _sphere(0.04), mh, c + Vector3(sin(a) * hr * 0.7, hr * 0.62 + cos(a * 2.0) * 0.01, cos(a) * hr * 0.55 - 0.02), Vector3.ZERO, Vector3.ONE * hs)
			_part(head, _sphere(0.118), mh, c + Vector3(0, 0, -0.03), Vector3.ZERO, Vector3(0.93, 0.9, 0.8) * hs * 0.98)
		"long":
			_part(head, _sphere(hr, true), mh, c + Vector3(0, hr * 0.1, -0.01), Vector3(-0.3, 0, 0), Vector3(1.0, 0.95, 1.08))
			_part(head, _box(hr * 1.9, hr * 2.6, hr * 0.7), mh, c + Vector3(0, -hr * 0.6, -hr * 0.55))
		"bun", "ponytail":
			_part(head, _sphere(hr, true), mh, c + Vector3(0, hr * 0.1, -0.01), Vector3(-0.3, 0, 0), Vector3(0.98, 0.92, 1.05))
			_part(head, _sphere(0.05), mh, c + (Vector3(0, hr * 0.9, -hr * 0.6) if style == "bun" else Vector3(0, hr * 0.1, -hr * 1.05)), Vector3.ZERO, Vector3(1, 1, 1) if style == "bun" else Vector3(0.8, 1.6, 0.8))
		"cap":
			var cm = _mat("cloth", TOPS[randi() % TOPS.size()], 0.8)
			_part(head, _sphere(hr * 1.05, true), cm, c + Vector3(0, hr * 0.15, 0), Vector3(-0.1, 0, 0))
			_part(head, _box(hr * 1.6, 0.012, hr * 1.1), cm, c + Vector3(0, hr * 0.32, hr * 1.0), Vector3(-0.15, 0, 0))
		"copcap":
			var cm = _mat("cloth", Color(0.07, 0.09, 0.16), 0.7)
			var cy = CylinderMesh.new(); cy.top_radius = hr * 1.12; cy.bottom_radius = hr * 1.0; cy.height = hr * 0.6
			_part(head, cy, cm, c + Vector3(0, hr * 0.62, -0.005))
			_part(head, _box(hr * 1.5, 0.012, hr * 0.9), _mat("cloth", Color(0.02, 0.02, 0.02), 0.3), c + Vector3(0, hr * 0.36, hr * 0.95), Vector3(-0.2, 0, 0))
			_part(head, _box(0.035, 0.035, 0.01), _mat("metal", Color(0.95, 0.8, 0.3), 0.3, 0.9), c + Vector3(0, hr * 0.68, hr * 1.1))

func do_punch(k = -1) -> void:
	punch_kind = (punch_kind + 1) % 3 if k < 0 else k
	punch_t = 0.42 if punch_kind == 2 else 0.3
func do_kick() -> void: kick_t = 0.5
func knock(tm = 3.0) -> void: down_t = tm; fall_dir = 1.0 if randf() < 0.6 else -1.0
func flinch() -> void: flinch_t = 0.25
func do_gesture(_g = "agree", tm = 1.8) -> void: gesture_t = tm
func fire() -> void: recoil = 1.0
func set_weapon(wp: String) -> void:
	weapon = wp; gun_pistol.visible = wp == "pistol"; gun_rifle.visible = wp == "rifle"
func set_face(face: String) -> void:
	var m: StandardMaterial3D = face_mi.material_override.duplicate(); m.albedo_texture = load("res://assets/%s.png" % face); face_mi.material_override = m
func hide_model(h: bool) -> void: _hidden = h; visible = not h
func muzzle_pos() -> Vector3: return muzzle.global_position

func _pose(n: Node3D, x: float, y: float, z: float, k: float) -> void:
	n.rotation = n.rotation.lerp(Vector3(x, y, z), k)

func tick(dt: float, cam_pos: Vector3) -> void:
	var d2 = global_position.distance_squared_to(cam_pos)
	visible = not _hidden and d2 < 180.0 * 180.0
	if not visible: return
	rotation.y = yaw
	t += dt
	var k = clampf(dt * 14.0, 0.0, 1.0)
	var s = clampf(speed, 0.0, 9.0)
	var run = clampf((s - 2.2) / 2.5, 0.0, 1.0); var sprint = clampf((s - 5.2) / 1.5, 0.0, 1.0)
	var stride = lerpf(1.35, 2.3, run) + sprint * 0.6
	if s > 0.15: phase += dt * s / stride * TAU
	var mv = clampf(s / 1.2, 0.0, 1.0)
	var p = phase
	var legA = lerpf(0.42, 0.75, run) + sprint * 0.2
	var armA = lerpf(0.35, 0.9, run) + sprint * 0.25
	var lean = run * 0.18 + sprint * 0.12
	for i in 2:
		var ph = p + (PI if i == 1 else 0.0)
		var swing = -sin(ph) * legA * mv
		var knee = (0.08 + max(0.0, cos(ph)) * lerpf(0.55, 1.5, run)) * mv + 0.05
		_pose(th[i], swing - lean * 0.5, 0.0, (-0.04 if i == 0 else 0.04), k)
		_pose(kn[i], knee, 0.0, 0.0, k)
		_pose(an[i], -swing * 0.3 - knee * 0.3 + lean * 0.3, 0.0, 0.0, k)
	var bob = abs(sin(p)) * lerpf(0.025, 0.06, run) * mv
	hips.position.y = lerpf(hips.position.y, 0.95 - bob - run * 0.04, k)
	var breathe = sin(t * 1.6) * 0.015 * (1.0 - mv)
	var sp_x = lean + breathe; var sp_y = sin(p) * 0.12 * mv; var sp_z = 0.0
	var arm_x = [0.0, 0.0]; var arm_z = [0.0, 0.0]; var elb = [-0.18, -0.18]; var arm_y = [0.0, 0.0]
	for i in 2:
		var ph = p + (0.0 if i == 1 else PI)
		arm_x[i] = sin(ph) * armA * mv + 0.05
		arm_z[i] = -(0.1 + 0.05 * (1.0 - mv)) * (1.0 if i == 0 else -1.0)
		elb[i] = -lerpf(0.25, 1.35, run) * mv - 0.12
	if gesture_t > 0.0:
		gesture_t -= dt
		arm_x[1] = -1.2 + sin(t * 9.0) * 0.2; elb[1] = -1.2; arm_z[1] = 0.3; arm_x[0] = -0.4; elb[0] = -0.9
	if punch_t > 0.0:
		punch_t -= dt
		var dur = 0.42 if punch_kind == 2 else 0.3
		var u = 1.0 - punch_t / dur; var ext = sin(clampf(u, 0.0, 1.0) * PI)
		var arm = 0 if punch_kind == 0 else 1
		arm_x[arm] = lerpf(-1.1, -1.55, ext); elb[arm] = lerpf(-1.7, -0.05, ext); arm_z[arm] = 0.0
		arm_x[1 - arm] = -1.0; elb[1 - arm] = -1.9; arm_z[1 - arm] = 0.0
		if punch_kind == 2: arm_z[1] = lerpf(0.2, 1.1, ext); arm_x[1] = -1.4; elb[1] = -lerpf(1.6, 0.6, ext)
		sp_y = (0.45 if arm == 0 else -0.55) * ext * (1.3 if punch_kind == 2 else 1.0)
		sp_x = 0.12
		_pose(th[0], -0.3, 0, -0.08, k); _pose(th[1], 0.25, 0, 0.08, k); _pose(kn[0], 0.35, 0, 0, k); _pose(kn[1], 0.3, 0, 0, k)
	if kick_t > 0.0:
		kick_t -= dt
		var u = 1.0 - kick_t / 0.5; var ext = sin(clampf(u, 0.0, 1.0) * PI)
		_pose(th[1], -1.5 * ext, 0, 0.1, 0.6); _pose(kn[1], 1.6 * (1.0 - ext) * 0.6, 0, 0, 0.6)
		_pose(th[0], 0.1, 0, -0.05, k); _pose(kn[0], 0.25, 0, 0, k)
		sp_x = -0.25 * ext; arm_x = [-0.8, -0.3]; elb = [-1.6, -1.2]; arm_z = [-0.3, 0.5]
	if aim and weapon != "fists" and down_t <= 0.0:
		recoil = max(0.0, recoil - dt * 8.0)
		var ap = -PI / 2 - aim_pitch - recoil * 0.15
		if weapon == "pistol":
			arm_x[1] = ap; elb[1] = -0.05; arm_z[1] = 0.0; arm_y[1] = 0.0
			arm_x[0] = ap + 0.15; elb[0] = -0.35; arm_z[0] = 0.0; arm_y[0] = -0.5
		else:
			arm_x[1] = ap + 0.25; elb[1] = -1.0; arm_z[1] = -0.25; arm_y[1] = 0.25
			arm_x[0] = ap + 0.05; elb[0] = -0.55; arm_y[0] = -0.6; arm_z[0] = 0.1
		sp_y = 0.0; sp_x = 0.05 - recoil * 0.05
	elif weapon == "rifle":
		arm_x[1] = -0.7; elb[1] = -1.4; arm_x[0] = -0.9; elb[0] = -1.5; arm_y[0] = -0.5
	if drink_t > 0.0:
		drink_t -= dt
		var u = 1.0 - drink_t / 2.0
		var lift = smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.8, 1.0, u))
		var tilt = smoothstep(0.25, 0.45, u) * (1.0 - smoothstep(0.7, 0.85, u))
		arm_x[1] = lerpf(arm_x[1], -1.15 - tilt * 0.75, lift); elb[1] = lerpf(elb[1], -2.15 + tilt * 0.35, lift); arm_z[1] = lerpf(arm_z[1], 0.35, lift); arm_y[1] = lerpf(0.0, -0.5, lift)
		sp_x = lerpf(sp_x, -0.08, tilt)
		if drink_t <= 0.0 and bottle: bottle.visible = false
	if flinch_t > 0.0: flinch_t -= dt; sp_x -= 0.35 * flinch_t / 0.25
	for i in 2:
		_pose(sh[i], arm_x[i], arm_y[i], arm_z[i], k)
		_pose(el[i], elb[i], 0.0, 0.0, k)
	_pose(spine, sp_x, sp_y, sp_z, k)
	var head_tilt = 0.0
	if drink_t > 0.0: head_tilt = -0.55 * smoothstep(0.25, 0.45, 1.0 - drink_t / 2.0) * (1.0 - smoothstep(0.7, 0.85, 1.0 - drink_t / 2.0))
	_pose(neck, -sp_x * 0.5 + (aim_pitch * 0.5 if aim else 0.0) + head_tilt, -sp_y * 0.7, 0.0, k)
	if down_t > 0.0:
		down_t -= dt; fall = min(1.0, fall + dt * 3.5)
	else: fall = max(0.0, fall - dt * 1.4)
	if fall > 0.0:
		var f = smoothstep(0.0, 1.0, fall)
		body.rotation.x = -f * PI * 0.5 * fall_dir
		body.position = Vector3(0, f * 0.12, -f * 0.85 * fall_dir)
		for i in 2:
			sh[i].rotation = sh[i].rotation.lerp(Vector3(-0.3, 0, (-1.3 if i == 0 else 1.3)), f)
			th[i].rotation = th[i].rotation.lerp(Vector3(0.1, 0, (-0.25 if i == 0 else 0.25)), f)
			kn[i].rotation = kn[i].rotation.lerp(Vector3(0.3, 0, 0), f)
	else:
		body.rotation.x = 0.0; body.position = Vector3.ZERO

func _robotize(robot: String, hr: float, hs: float) -> void:
	var body_col = {"shadow": Color(0.015, 0.015, 0.02), "glenn": Color(0.32, 0.3, 0.28), "laith": Color(0.2, 0.2, 0.22), "gator": Color(0.12, 0.38, 0.16)}[robot]
	var m = StandardMaterial3D.new(); m.albedo_color = body_col
	if robot == "shadow": m.roughness = 1.0
	else: m.metallic = 0.85; m.roughness = 0.35
	for mi in find_children("*", "MeshInstance3D", true, false):
		if mi == face_mi: continue
		mi.material_override = m
	if robot == "shadow" or robot == "gator": face_mi.visible = false
	else:
		var fm: StandardMaterial3D = face_mi.material_override.duplicate(); fm.albedo_color = Color(0.85, 0.7, 0.7); fm.emission_energy_multiplier = 0.25; face_mi.material_override = fm
	var em = StandardMaterial3D.new(); em.albedo_color = Color(1, 0.1, 0.05) if robot != "shadow" else Color(1, 1, 1); em.emission_enabled = true; em.emission = em.albedo_color; em.emission_energy_multiplier = 6.0
	for sgn in [-1, 1]:
		var e = _part(head, _sphere(0.018), em, Vector3(sgn * 0.035 * hs, 0.125 * hs, hr * 0.97))
	if robot == "gator":
		_part(head, _box(0.14 * hs, 0.06 * hs, 0.16 * hs), m, Vector3(0, 0.07 * hs, hr * 0.95))
	if robot != "shadow":
		for sgn in [-1, 1]: _part(head, _caps(0.03, 0.12), m, Vector3(sgn * hr * 0.6, 0.25 * hs, 0), Vector3(0, 0, sgn * -0.4))

## LAITH-BOT: Laith's own face on a chrome war-machine — pauldrons, chest reactor, headphones, gold chain, spikes
var core_mat: StandardMaterial3D
func _bossify(hr: float, hs: float) -> void:
	var chrome = StandardMaterial3D.new(); chrome.albedo_color = Color(0.75, 0.76, 0.8); chrome.metallic = 1.0; chrome.roughness = 0.12
	var black = StandardMaterial3D.new(); black.albedo_color = Color(0.03, 0.03, 0.035); black.metallic = 0.6; black.roughness = 0.3
	var gold = StandardMaterial3D.new(); gold.albedo_color = Color(1.0, 0.76, 0.3); gold.metallic = 1.0; gold.roughness = 0.2
	core_mat = StandardMaterial3D.new(); core_mat.albedo_color = Color(1, 0.05, 0.6); core_mat.emission_enabled = true; core_mat.emission = Color(1, 0.05, 0.6); core_mat.emission_energy_multiplier = 8.0
	var neon = StandardMaterial3D.new(); neon.albedo_color = Color(1, 0.05, 0.2); neon.emission_enabled = true; neon.emission = Color(1, 0.05, 0.2); neon.emission_energy_multiplier = 6.0
	# his face stays fully readable
	var fm: StandardMaterial3D = face_mi.material_override.duplicate(); fm.albedo_color = Color(1, 1, 1); fm.emission_energy_multiplier = 0.55; face_mi.material_override = fm; face_mi.visible = true
	for i in 2:
		var sd = -1.0 if i == 0 else 1.0
		_part(sh[i], _sphere(0.13), chrome, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1.25, 0.8, 1.15))           # pauldron
		for k in 3: _part(sh[i], _caps(0.018, 0.12), black, Vector3(sd * 0.03, 0.12, -0.05 + k * 0.05), Vector3(0, 0, sd * -0.5))  # spikes
		_part(el[i], _box(0.11, 0.2, 0.11), chrome, Vector3(0, -0.12, 0)); _part(el[i], _box(0.115, 0.02, 0.115), neon, Vector3(0, -0.06, 0))
		_part(head, _sphere(0.055), black, Vector3(sd * hr * 1.02, 0.1 * hs, 0), Vector3.ZERO, Vector3(0.5, 1.0, 1.0))   # headphone cups
	_part(head, _box(hr * 2.1, 0.025, 0.04), black, Vector3(0, 0.1 * hs + hr * 0.95, 0))                                # headband
	_part(spine, _box(0.34, 0.3, 0.06), chrome, Vector3(0, 0.25, 0.13))                                               # chest plate
	_part(spine, _sphere(0.055), core_mat, Vector3(0, 0.27, 0.165))                                                    # reactor
	var lt = OmniLight3D.new(); lt.light_color = Color(1, 0.1, 0.6); lt.light_energy = 2.0; lt.omni_range = 4.0; lt.position = Vector3(0, 0.27, 0.3); spine.add_child(lt)
	for k in 9: _part(spine, _sphere(0.02), gold, Vector3(sin(k * 0.39 - 1.57) * 0.13, 0.43 - abs(k - 4) * -0.0 - (4 - abs(k - 4)) * 0.025, 0.14 + cos(k * 0.39 - 1.57) * 0.02))   # gold chain
	_part(spine, _box(0.07, 0.07, 0.02), gold, Vector3(0, 0.3, 0.17))

func do_drink() -> void:
	drink_t = 2.0
	if bottle == null:
		bottle = load("res://scripts/backrooms.gd")._bottle(); hand[1].add_child(bottle)
		bottle.position = Vector3(0, -0.09, 0.04); bottle.rotation = Vector3(PI, 0, 0)
	bottle.visible = true
func drinking() -> bool: return drink_t > 0.0
