extends Node3D
## Procedural animatronic: steel endoskeleton (rods, ball joints, pistons, servo boxes) under a painted
## shell (plastic or fur). Hinged jaw with teeth, eyelids, glowing irises, servo-stepped head tracking,
## stiff mechanical gait, idle twitches and a jumpscare pose.
## kinds: "glenn" (bear frontman), "laith" (wolf guitarist), "gator" (UF gator), "shadow" (withered endo)

var kind = "glenn"
var yaw = 0.0
var speed = 0.0          # m/s, drives the gait
var look_target = null   # Vector3 or null
var eye_energy = 3.0
var eye_col = Color(0.4, 0.8, 1.0)
var scare = 0.0          # 0..1 jumpscare pose blend
var jaw_open = 0.0
var withered = false
var ph = 0.0
var t = 0.0
var servo_t = 0.0
var head_yaw = 0.0
var head_pitch = 0.0
var head_target = Vector2.ZERO
var twitch_t = 2.0
var twitch = Vector3.ZERO
var stun = 0.0
var hip0 = 1.08
var hunch = 0.24
var rigged = false
var head_h = 2.02

var J = {}               # joint pivots
var eyes = []            # iris materials
var lids = []
var noise: NoiseTexture2D
static var _shader: Shader
static var _mats = {}

const SPEC = {
	"glenn": {"shell": Color(0.3, 0.18, 0.1), "belly": Color(0.55, 0.42, 0.3), "fur": 1.0, "eye": Color(0.7, 0.95, 1.0), "ear": "round", "snout": 0.22, "hat": true, "bow": Color(0.1, 0.55, 0.2), "wear": 0.7, "h": 1.0},
	"laith": {"shell": Color(0.2, 0.19, 0.24), "belly": Color(0.55, 0.53, 0.55), "fur": 1.0, "eye": Color(1.0, 0.15, 0.4), "ear": "point", "snout": 0.34, "hat": false, "bow": Color(0.6, 0.05, 0.6), "wear": 0.75, "h": 1.06},
	"gator": {"shell": Color(0.13, 0.26, 0.1), "belly": Color(0.6, 0.3, 0.06), "fur": 0.0, "eye": Color(1.0, 0.85, 0.1), "ear": "none", "snout": 0.5, "hat": false, "bow": Color(0.05, 0.15, 0.6), "wear": 0.7, "h": 1.02},
	"shadow": {"shell": Color(0.05, 0.05, 0.06), "belly": Color(0.08, 0.08, 0.09), "fur": 0.0, "eye": Color(1, 1, 1), "ear": "round", "snout": 0.22, "hat": true, "bow": Color(0.2, 0, 0), "wear": 0.8, "h": 1.15},
}

func setup(k: String, scl = 1.0, wither = false) -> void:
	kind = k; withered = wither or k == "shadow"
	var S = SPEC[k]
	eye_col = S.eye
	if _shader == null: _shader = load("res://shaders/animatronic.gdshader")
	noise = NoiseTexture2D.new(); var fn = FastNoiseLite.new(); fn.frequency = 0.05; noise.noise = fn; noise.seamless = true
	scale = Vector3.ONE * scl * S.h
	if ResourceLoader.exists("res://assets/anim/%s_rig.glb" % k):
		_setup_rig(k); set_eyes(eye_energy); return
	var tear = 0.55 if withered else 0.3
	var shell = _shell(S.shell, S.shell, S.fur, S.wear, false, tear)
	var shell_t = _shell(S.shell, S.shell, S.fur, S.wear, false, tear + 0.25)     # badly torn panels
	var pale = _shell(S.belly, S.belly, S.fur, S.wear, false, tear * 0.6)
	var muzzle = _shell(S.belly, S.belly, S.fur, S.wear, false, tear * 0.4, 0.9)  # stained around the mouth
	var metal = _metal()
	var rust = _flat(Color(0.3, 0.2, 0.14), 0.8, 0.5)
	var dark = _flat(Color(0.015, 0.012, 0.012), 0.7)
	var teeth = _flat(Color(0.78, 0.72, 0.55), 0.45)
	# --- skeleton (tall, hunched, long arms)
	hip0 = 1.08
	J.hips = _pivot(self, Vector3(0, 1.08, 0))
	J.chest = _pivot(J.hips, Vector3(0, 0.22, 0))
	J.neck = _pivot(J.chest, Vector3(0, 0.66, 0.06))
	J.head = _pivot(J.neck, Vector3(0, 0.16, 0.05))
	J.jaw = _pivot(J.head, Vector3(0, -0.02, 0.1))
	for sd in [-1, 1]:
		var s = "L" if sd < 0 else "R"
		J["sh" + s] = _pivot(J.chest, Vector3(sd * 0.42, 0.54, 0))
		J["el" + s] = _pivot(J["sh" + s], Vector3(0, -0.42, 0))
		J["wr" + s] = _pivot(J["el" + s], Vector3(0, -0.4, 0))
		J["th" + s] = _pivot(J.hips, Vector3(sd * 0.17, -0.04, 0))
		J["kn" + s] = _pivot(J["th" + s], Vector3(0, -0.5, 0))
		J["an" + s] = _pivot(J["kn" + s], Vector3(0, -0.5, 0))
	# --- endoskeleton
	_cyl(J.hips, Vector3(0, 0, 0), Vector3(0, 0.86, 0), 0.045, metal)
	for i in 6: _box(J.hips, Vector3(0, 0.1 + i * 0.13, -0.02), Vector3(0.08, 0.05, 0.07), metal)        # vertebrae
	_box(J.hips, Vector3(0, 0, 0), Vector3(0.44, 0.1, 0.2), metal)
	_box(J.chest, Vector3(0, 0.54, 0), Vector3(0.84, 0.07, 0.12), metal)
	for i in 5: _cyl(J.chest, Vector3(-0.22, 0.12 + i * 0.09, 0.08), Vector3(0.22, 0.12 + i * 0.09, 0.08), 0.012, metal)
	_box(J.chest, Vector3(0, 0.32, -0.04), Vector3(0.18, 0.24, 0.14), dark)
	_box(J.chest, Vector3(0.05, 0.36, 0.04), Vector3(0.05, 0.05, 0.02), _neon_dot(Color(1, 0.1, 0.05)))  # status LED
	_cyl(J.neck, Vector3(0, 0, 0), Vector3(0, 0.18, 0), 0.04, metal)
	for sd in [-1, 1]: _cyl(J.neck, Vector3(sd * 0.05, -0.02, -0.03), Vector3(sd * 0.03, 0.16, 0.02), 0.012, dark)   # neck pistons
	for s in ["L", "R"]:
		_sph(J["sh" + s], Vector3.ZERO, 0.065, metal); _cyl(J["sh" + s], Vector3.ZERO, Vector3(0, -0.42, 0), 0.026, metal)
		_sph(J["el" + s], Vector3.ZERO, 0.055, metal); _cyl(J["el" + s], Vector3.ZERO, Vector3(0, -0.4, 0), 0.022, metal)
		_cyl(J["el" + s], Vector3(0.04, -0.02, 0), Vector3(0.03, -0.3, 0.02), 0.012, dark)
		_sph(J["th" + s], Vector3.ZERO, 0.075, metal); _cyl(J["th" + s], Vector3.ZERO, Vector3(0, -0.5, 0), 0.034, metal)
		_sph(J["kn" + s], Vector3.ZERO, 0.065, metal); _cyl(J["kn" + s], Vector3.ZERO, Vector3(0, -0.5, 0), 0.031, metal)
		_cyl(J["kn" + s], Vector3(0, -0.04, -0.05), Vector3(0, -0.4, -0.04), 0.014, dark)
		_box(J["wr" + s], Vector3(0, -0.06, 0), Vector3(0.1, 0.11, 0.05), metal)
		for f in 4:   # long jointed metal fingers that poke out of the suit hands
			_cyl(J["wr" + s], Vector3(-0.036 + f * 0.024, -0.1, 0.01), Vector3(-0.045 + f * 0.03, -0.26, 0.05), 0.009, metal)
			_sph(J["wr" + s], Vector3(-0.045 + f * 0.03, -0.26, 0.05), 0.012, metal)
	# --- shell: patchy, torn, matted
	_ell(J.chest, Vector3(0, 0.32, 0.0), Vector3(0.45, 0.45, 0.35), shell)
	_ell(J.chest, Vector3(0, 0.54, -0.02), Vector3(0.48, 0.18, 0.3), shell_t)
	if k != "gator": _ell(J.chest, Vector3(0.04, 0.2, 0.16), Vector3(0.26, 0.28, 0.2), _shell(S.belly.darkened(0.35), S.belly, S.fur, 0.9, false, 0.5, 0.6))
	if k == "gator":
		var jersey = _shell(Color(0.45, 0.2, 0.05), Color(0.04, 0.08, 0.25), 0.0, 0.9, true, 0.5, 0.5)
		_ell(J.chest, Vector3(0, 0.32, 0.04), Vector3(0.44, 0.38, 0.33), jersey)
	_ell(J.hips, Vector3(0, 0.04, 0), Vector3(0.37, 0.22, 0.29), shell)
	for s in ["L", "R"]:
		var bare = withered and s == "L"
		if not bare: _ell(J["sh" + s], Vector3(0, -0.2, 0), Vector3(0.12, 0.26, 0.12), shell_t if s == "L" else shell)
		_ell(J["el" + s], Vector3(0, -0.19, 0), Vector3(0.1, 0.24, 0.1), shell if s == "R" else shell_t)
		_ell(J["wr" + s], Vector3(0, -0.09, 0.01), Vector3(0.095, 0.1, 0.06), pale if k != "shadow" else dark)
		if not (withered and s == "R"): _ell(J["th" + s], Vector3(0, -0.24, 0), Vector3(0.13, 0.3, 0.13), shell)
		_ell(J["kn" + s], Vector3(0, -0.24, 0), Vector3(0.11, 0.28, 0.11), shell_t if s == "R" else shell)
		_ell(J["an" + s], Vector3(0, -0.02, 0.09), Vector3(0.13, 0.08, 0.23), pale if k != "gator" else shell)
	# hanging wires out of the torn shoulder + neck
	var wc = [_flat(Color(0.6, 0.05, 0.04), 0.5), _flat(Color(0.05, 0.05, 0.05), 0.5), _flat(Color(0.7, 0.6, 0.1), 0.5)]
	for i in 5:
		var w = _pivot(J.chest if i < 3 else J.neck, Vector3(-0.3 + i * 0.05, 0.5 if i < 3 else 0.05, 0.08 + (i % 2) * 0.05))
		_cyl(w, Vector3.ZERO, Vector3(randf_range(-0.03, 0.03), -randf_range(0.15, 0.4), 0.03), 0.007, wc[i % 3])
		J["wire%d" % i] = w
	# --- head: metal skull under a cracked faceplate
	var hd = J.head
	_ell(hd, Vector3(0, 0.12, 0), Vector3(0.22, 0.21, 0.21), metal)                       # endo skull
	var hm = _shell(S.shell, S.belly, S.fur, S.wear, false, tear + 0.15, 0.0, true)
	var head_mi = _mi(hd, _sculpt_head(k, 0.0 if k == "gator" else float(S.snout)), Vector3(0, 0.13, -0.01), hm)
	var sn = float(S.snout)
	# endo jaw plates with steel teeth (visible behind / through the suit mouth)
	_box(hd, Vector3(0, 0.0, 0.12), Vector3(0.2, 0.03, 0.2), metal); _box(J.jaw, Vector3(0, -0.035, 0.12), Vector3(0.19, 0.03, 0.2), metal)
	for i in 7:
		var u = float(i) / 6.0 * 2.0 - 1.0
		_box(hd, Vector3(u * 0.08, -0.02, 0.2 - abs(u) * 0.05), Vector3(0.018, 0.035, 0.014), metal)
		_box(J.jaw, Vector3(u * 0.075, -0.012, 0.19 - abs(u) * 0.05), Vector3(0.016, 0.032, 0.014), metal)
	if k == "gator":
		var dg = _shell(Color(0.1, 0.22, 0.08), Color(0.1, 0.22, 0.08), 0.0, 0.8, false, 0.4, 0.7)
		_ell(hd, Vector3(0, 0.07, 0.42), Vector3(0.15, 0.075, 0.34), dg); _ell(J.jaw, Vector3(0, -0.06, 0.36), Vector3(0.14, 0.055, 0.32), _shell(Color(0.6, 0.55, 0.38), Color(0.6, 0.55, 0.38), 0.0, 0.8, false, 0.35, 0.9))
		for sd in [-1, 1]: _ell(hd, Vector3(sd * 0.05, 0.13, 0.72), Vector3(0.025, 0.02, 0.02), dark)
		for i in 10:
			for sd in [-1, 1]:
				var tl = randf_range(0.035, 0.07)
				_cone(hd, Vector3(sd * 0.13, 0.0, 0.16 + i * 0.058), 0.014, tl, teeth).rotation.x = PI
				_cone(J.jaw, Vector3(sd * 0.12, -0.02, 0.14 + i * 0.058), 0.013, tl * 0.9, teeth)
		_box(J.jaw, Vector3(0, -0.025, 0.36), Vector3(0.2, 0.02, 0.55), _flat(Color(0.18, 0.03, 0.03), 0.7))
	else:
		_ell(J.jaw, Vector3(0, -0.08, 0.09 + sn * 0.35), Vector3(0.15 + sn * 0.04, 0.06, 0.11 + sn * 0.3), muzzle)
		_box(J.jaw, Vector3(0, -0.03, 0.05 + sn * 0.3), Vector3(0.18, 0.02, 0.12 + sn * 0.5), _flat(Color(0.15, 0.02, 0.02), 0.7))
		for i in 8:
			var u = float(i) / 7.0 * 2.0 - 1.0
			var tz = 0.12 + sn * 0.45 + (1.0 - abs(u)) * (0.06 + sn * 0.25) - 0.04
			var tl = randf_range(0.03, 0.06)
			_cone(hd, Vector3(u * (0.09 + sn * 0.03), 0.0, tz), 0.012, tl, teeth).rotation.x = PI
			_cone(J.jaw, Vector3(u * (0.085 + sn * 0.03), -0.025, tz - 0.01), 0.011, tl * 0.8, teeth)
	# eyes: deep black sockets, endo eyeballs, tiny pinprick pupils
	for sd in [-1, 1]:
		var ep = Vector3(sd * 0.095, 0.2, 0.195) if k != "gator" else Vector3(sd * 0.11, 0.26, 0.16)
		_ell(hd, ep + Vector3(0, 0, -0.01), Vector3(0.06, 0.042, 0.05), dark)
		_ell(hd, ep + Vector3(0, 0, -0.005), Vector3(0.034, 0.03, 0.03), _flat(Color(0.22, 0.21, 0.2), 0.25, 0.8))   # bare steel eyeball
		var im = StandardMaterial3D.new(); im.albedo_color = eye_col; im.emission_enabled = true; im.emission = eye_col; im.emission_energy_multiplier = eye_energy; im.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var ir = _ell(hd, ep + Vector3(0, 0, 0.038), Vector3(0.007, 0.007 if k != "gator" else 0.018, 0.006), im)
		if k == "gator": ir.scale.x = 0.004
		eyes.append(im)
		var lid = _pivot(hd, ep)
		_ell(lid, Vector3(0, 0.03, 0.012), Vector3(0.062, 0.036, 0.046), shell)
		lids.append(lid)
	var gl = OmniLight3D.new(); gl.light_color = eye_col; gl.light_energy = 0.5; gl.omni_range = 1.6; gl.position = Vector3(0, 0.19, 0.3); hd.add_child(gl); J.eyelight = gl
	match S.ear:
		"round":
			for sd in [-1, 1]:
				if withered and sd < 0: _cyl(hd, Vector3(sd * 0.18, 0.3, -0.02), Vector3(sd * 0.22, 0.4, -0.02), 0.012, metal); continue
				_ell(hd, Vector3(sd * 0.2, 0.36, -0.02), Vector3(0.09, 0.09, 0.035), shell_t); _ell(hd, Vector3(sd * 0.2, 0.36, 0.005), Vector3(0.055, 0.055, 0.02), pale)
		"point":
			for sd in [-1, 1]:
				var e = _cone(hd, Vector3(sd * 0.15, 0.42, -0.02), 0.09, 0.3, shell_t); e.rotation.z = -sd * 0.3 + (0.6 if sd < 0 else 0.0)   # one ear bent
				var ei = _cone(hd, Vector3(sd * 0.15, 0.41, 0.012), 0.05, 0.2, pale); ei.rotation.z = e.rotation.z
	if S.hat:
		var hat = _pivot(hd, Vector3(0.03, 0.39, -0.01)); hat.rotation.z = -0.18
		_cylm(hat, Vector3.ZERO, 0.15, 0.012, dark); _cylm(hat, Vector3(0, 0.1, 0), 0.095, 0.22, dark); _cylm(hat, Vector3(0, 0.03, 0), 0.098, 0.035, _flat(S.bow.darkened(0.4), 0.6))
	_ell(J.chest, Vector3(-0.06, 0.62, 0.2), Vector3(0.07, 0.045, 0.03), _flat(S.bow.darkened(0.4), 0.6)); _ell(J.chest, Vector3(0.06, 0.62, 0.2), Vector3(0.07, 0.045, 0.03), _flat(S.bow.darkened(0.4), 0.6))
	if k == "laith":
		for i in 8:
			var a = TAU * i / 8.0; _cone(J.neck, Vector3(sin(a) * 0.1, 0.02, cos(a) * 0.1), 0.012, 0.05, rust).rotation = Vector3(PI / 2 * cos(a), 0, -PI / 2 * sin(a))
		var gt = _pivot(J.chest, Vector3(0.05, 0.2, 0.3)); gt.rotation.z = 0.9
		_box(gt, Vector3(0, 0, 0), Vector3(0.32, 0.22, 0.05), _shell(Color(0.3, 0.0, 0.35), Color(0.3, 0, 0.35), 0.0, 0.7)); _box(gt, Vector3(0.36, 0, 0), Vector3(0.45, 0.04, 0.03), _flat(Color(0.1, 0.06, 0.04)))
	if k == "glenn":
		_cyl(J.wrR, Vector3(0, -0.12, 0.04), Vector3(0, -0.12, 0.2), 0.015, dark); _sph(J.wrR, Vector3(0, -0.12, 0.22), 0.03, metal)
	if k == "gator":
		var tp = J.hips
		for i in 6:
			var seg = _pivot(tp, Vector3(0, -0.02 if i == 0 else 0.0, -0.18 if i == 0 else -0.16)); seg.rotation.x = 0.12
			_ell(seg, Vector3(0, 0, -0.08), Vector3(0.13 - i * 0.018, 0.1 - i * 0.012, 0.11), shell); tp = seg
			J["tail%d" % i] = seg
	eye_energy = 12.0 if withered else 9.0
	set_eyes(eye_energy)

## one continuous sculpted head: skull + muzzle + brow + cheekbones + sunken eye sockets.
## vertex colour: r = pale muzzle paint, g = socket shadow, b = stain
static var _heads = {}
func _sculpt_head(k: String, sn: float) -> ArrayMesh:
	if _heads.has(k): return _heads[k]
	var R = Vector3(0.26, 0.265, 0.25)
	var F = []   # [dir, sigma, amp, r, g, b]
	var mz = 0.13 + sn * 0.28
	F.append([Vector3(0, -0.42, 0.9), 0.42 if k != "laith" else 0.33, mz, 1.0, 0.0, 0.5])           # muzzle
	F.append([Vector3(0, -0.1, 1.0), 0.14, 0.025 + sn * 0.25, 0.0, 0.9, 0.0])                         # nose tip (dark)
	for sd in [-1.0, 1.0]:
		F.append([Vector3(sd * 0.38, 0.28, 0.88), 0.2, -0.06, 0.0, 1.0, 0.0])                         # eye sockets
		F.append([Vector3(sd * 0.34, 0.5, 0.8), 0.24, 0.045, 0.0, 0.0, 0.0])                           # brow ridge
		F.append([Vector3(sd * 0.62, -0.2, 0.72), 0.34, 0.05, 0.4, 0.0, 0.0])                          # cheekbones
		F.append([Vector3(sd * 0.95, 0.1, -0.1), 0.5, -0.03, 0.0, 0.0, 0.0])                          # temples
	F.append([Vector3(0, -0.85, 0.5), 0.38, -0.08, 0.0, 0.6, 0.6])                                    # mouth cavity (jaw sits here)
	F.append([Vector3(0, 1.0, 0.0), 0.6, -0.025, 0.0, 0.0, 0.0])                                       # flatter crown
	var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var LAT = 40; var LON = 56
	var P = []
	for i in LAT + 1:
		var row = []
		var th = PI * i / LAT
		for j in LON + 1:
			var phi = TAU * j / LON
			var d = Vector3(sin(th) * sin(phi), cos(th), sin(th) * cos(phi))
			var disp = 0.0; var col = Color(0, 0, 0)
			for f in F:
				var w = exp(-(d - f[0].normalized()).length_squared() / (f[1] * f[1]))
				disp += f[2] * w; col.r = max(col.r, f[3] * w); col.g = max(col.g, f[4] * w); col.b = max(col.b, f[5] * w * w)
			var p = d * R + d * disp
			if d.z > 0.3 and d.y < 0.0: p.z += disp * 0.6 * d.z   # push muzzle forward more than outward
			row.append([p, col])
		P.append(row)
	for i in LAT:
		for j in LON:
			var q = [P[i][j], P[i + 1][j], P[i + 1][j + 1], P[i][j + 1]]
			for idx in [0, 2, 1, 0, 3, 2]: st.set_color(q[idx][1]); st.add_vertex(q[idx][0])
	st.generate_normals(); var m = st.commit(); _heads[k] = m; return m

## sculpted model (FLUX concept -> TRELLIS mesh -> tools/segment_rig.py) split into head/torso/arms/legs,
## re-parented onto the same joint pivots the procedural rig uses so the gait + head tracking still drive it.
func _setup_rig(k: String) -> void:
	var info = JSON.parse_string(FileAccess.get_file_as_string("res://assets/anim/%s_rig.json" % k))
	var sc: Node3D = load("res://assets/anim/%s_rig.glb" % k).instantiate()
	var meshes = {}
	for n in sc.find_children("*", "MeshInstance3D", true, false): meshes[str(n.name)] = n
	var P = {}
	for key in info.parts: var a = info.parts[key]; P[key] = Vector3(a[0], a[1], a[2])
	var hip = float(info.hip); var neck = float(info.neck)
	var metal = _metal()
	rigged = true; hip0 = hip; hunch = 0.06
	J.hips = _pivot(self, Vector3(0, hip, 0))
	J.chest = _pivot(J.hips, Vector3.ZERO)
	J.neck = _pivot(J.chest, Vector3(0, neck - hip, P.get("head", Vector3.ZERO).z))
	J.head = _pivot(J.neck, Vector3.ZERO)
	J.jaw = _pivot(J.head, Vector3.ZERO)
	for s in ["L", "R"]:
		J["sh" + s] = _pivot(J.chest, P.get("arm" + s, Vector3(0.4 * (-1 if s == "L" else 1), neck - 0.1, 0)) - Vector3(0, hip, 0))
		J["el" + s] = _pivot(J["sh" + s], Vector3(0, -0.3, 0)); J["wr" + s] = _pivot(J["el" + s], Vector3(0, -0.3, 0))
		J["th" + s] = _pivot(J.hips, P.get("leg" + s, Vector3(0.17 * (-1 if s == "L" else 1), hip, 0)) - Vector3(0, hip, 0))
		J["kn" + s] = _pivot(J["th" + s], Vector3(0, -0.45, 0)); J["an" + s] = _pivot(J["kn" + s], Vector3(0, -0.45, 0))
	var host = {"torso": J.chest, "head": J.head, "armL": J.shL, "armR": J.shR, "legL": J.thL, "legR": J.thR}
	var origin = {"torso": Vector3(0, hip, 0), "head": Vector3(0, neck, P.get("head", Vector3.ZERO).z), "armL": P.get("armL", Vector3.ZERO), "armR": P.get("armR", Vector3.ZERO), "legL": P.get("legL", Vector3.ZERO), "legR": P.get("legR", Vector3.ZERO)}
	for key in meshes:
		if not host.has(key): continue
		var mi: MeshInstance3D = meshes[key]
		var nm = MeshInstance3D.new(); nm.mesh = mi.mesh
		# mesh vertices are relative to the part pivot stored in the json; shift to our pivot frame
		nm.position = P.get(key, Vector3.ZERO) - origin[key]
		for si in nm.mesh.get_surface_count():
			var mat = nm.mesh.surface_get_material(si)
			if mat is StandardMaterial3D:
				mat = mat.duplicate(); mat.roughness = 0.75; mat.metallic_specular = 0.4
				if withered: mat.albedo_color = Color(0.6, 0.55, 0.55)
				nm.set_surface_override_material(si, mat)
		host[key].add_child(nm)
	sc.queue_free()
	# eye glow: a pair of pinpoint lights at the face
	var hz = 0.0
	for key in ["head"]:
		if meshes.has(key): hz = meshes[key].mesh.get_aabb().end.z
	var face = Vector3(0, (2.2 - neck) * 0.45, hz * 0.85)
	head_h = neck + (2.2 - neck) * 0.42
	var gl = OmniLight3D.new(); gl.light_color = eye_col; gl.light_energy = 0.6; gl.omni_range = 1.8; gl.position = face + Vector3(0, 0, 0.2); J.head.add_child(gl); J.eyelight = gl
	eye_energy = 8.0

func _neon_dot(c: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new(); m.albedo_color = c; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = 4.0; return m

# ------------------------------------------------------------------ builders
func _shell(c1: Color, c2: Color, fur: float, wear: float, stripe = false, tear_ = 0.0, stain = 0.25, vcol = false) -> ShaderMaterial:
	var key = "%s%s%s%s%s%s%s%s" % [c1, c2, fur, wear, stripe, tear_, stain, vcol]
	if _mats.has(key): return _mats[key]
	var m = ShaderMaterial.new(); m.shader = _shader
	m.set_shader_parameter("base", c1); m.set_shader_parameter("base2", c2); m.set_shader_parameter("fur", fur); m.set_shader_parameter("wear", wear)
	m.set_shader_parameter("stripe", 1.0 if stripe else 0.0); m.set_shader_parameter("noise_tex", noise); m.set_shader_parameter("gloss", 0.55); m.set_shader_parameter("tear", tear_); m.set_shader_parameter("stain", stain); m.set_shader_parameter("seed", randf() * 10.0); m.set_shader_parameter("use_vcol", 1.0 if vcol else 0.0); m.set_shader_parameter("fscale", 3.6 if vcol else 1.0); m.set_shader_parameter("dscale", 0.12 if vcol else 1.0)
	_mats[key] = m; return m

func _metal() -> StandardMaterial3D:
	if _mats.has("metal"): return _mats.metal
	var m = StandardMaterial3D.new(); m.albedo_color = Color(0.42, 0.42, 0.44); m.metallic = 0.92; m.roughness = 0.34
	m.normal_enabled = true; m.normal_texture = noise; _mats.metal = m; return m

func _flat(c: Color, r = 0.6, metal = 0.0) -> StandardMaterial3D:
	var key = "f%s%s%s" % [c, r, metal]
	if _mats.has(key): return _mats[key]
	var m = StandardMaterial3D.new(); m.albedo_color = c; m.roughness = r; m.metallic = metal; _mats[key] = m; return m

func _pivot(parent: Node3D, p: Vector3) -> Node3D:
	var n = Node3D.new(); n.position = p; parent.add_child(n); return n

func _mi(parent: Node3D, mesh: Mesh, p: Vector3, m: Material) -> MeshInstance3D:
	var mi = MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = m; mi.position = p; parent.add_child(mi); return mi

func _ell(parent: Node3D, c: Vector3, r: Vector3, m: Material) -> MeshInstance3D:
	if not _mats.has("_sphere"):
		var sm = SphereMesh.new(); sm.radius = 1.0; sm.height = 2.0; sm.radial_segments = 24; sm.rings = 14; _mats["_sphere"] = sm
	var mi = _mi(parent, _mats["_sphere"], c, m); mi.scale = r; return mi

func _sph(parent: Node3D, c: Vector3, r: float, m: Material) -> MeshInstance3D: return _ell(parent, c, Vector3.ONE * r, m)

func _box(parent: Node3D, c: Vector3, s: Vector3, m: Material) -> MeshInstance3D:
	var bm = BoxMesh.new(); bm.size = s; return _mi(parent, bm, c, m)

func _cylm(parent: Node3D, c: Vector3, r: float, h: float, m: Material) -> MeshInstance3D:
	var cm = CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = h; cm.radial_segments = 16; return _mi(parent, cm, c, m)

func _cone(parent: Node3D, c: Vector3, r: float, h: float, m: Material) -> MeshInstance3D:
	var cm = CylinderMesh.new(); cm.top_radius = 0.0; cm.bottom_radius = r; cm.height = h; cm.radial_segments = 10; return _mi(parent, cm, c, m)

func _cyl(parent: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
	var cm = CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = a.distance_to(b); cm.radial_segments = 8
	var mi = _mi(parent, cm, (a + b) * 0.5, m)
	var d = (b - a).normalized()
	if abs(d.dot(Vector3.UP)) < 0.999: mi.basis = Basis(Quaternion(Vector3.UP, d))
	elif d.y < 0: mi.basis = Basis(Vector3.RIGHT, PI)
	return mi

# ------------------------------------------------------------------ animation
func set_eyes(e: float, c = null) -> void:
	eye_energy = e
	for m in eyes:
		if c != null: m.albedo_color = c; m.emission = c
		m.emission_energy_multiplier = e
	if J.has("eyelight"): J.eyelight.light_energy = e * 0.2

func tick(dt: float, cam_pos = null) -> void:
	t += dt
	rotation.y = yaw
	var spd = speed if stun <= 0.0 else 0.0
	stun = max(0.0, stun - dt)
	ph += dt * spd * 2.3
	var a = clampf(spd / 2.0, 0.0, 1.0)
	var run = clampf((spd - 2.5) / 2.5, 0.0, 1.0)
	var sw = sin(ph); var sw2 = sin(ph + PI)
	# stiff, slightly hitched mechanical gait (quantized phase)
	var q = func(v): return snappedf(v, 0.06)
	J.thL.rotation.x = q.call(sw * (0.5 + run * 0.3) * a); J.thR.rotation.x = q.call(sw2 * (0.5 + run * 0.3) * a)
	J.knL.rotation.x = q.call(max(0.0, -cos(ph)) * 0.9 * a + 0.05); J.knR.rotation.x = q.call(max(0.0, cos(ph)) * 0.9 * a + 0.05)
	J.anL.rotation.x = -J.thL.rotation.x * 0.3; J.anR.rotation.x = -J.thR.rotation.x * 0.3
	J.hips.position.y = hip0 - abs(sin(ph)) * 0.05 * a
	J.hips.rotation.y = sin(ph) * 0.08 * a
	J.chest.rotation = Vector3(hunch + 0.08 * a + run * 0.18, -sin(ph) * 0.1 * a, sin(ph) * 0.04 * a + 0.05)
	# arms: swing, or reach out in the scare / chase pose
	var reach = max(scare, run * 0.6)
	for s in ["L", "R"]:
		var sgn = -1.0 if s == "L" else 1.0
		var sw_ = (sw2 if s == "L" else sw) * 0.4 * a * (1.0 - reach)
		J["sh" + s].rotation = Vector3(sw_ - reach * 1.35, 0, sgn * (0.12 + reach * 0.15))
		J["el" + s].rotation = Vector3(-0.3 - reach * 0.25, 0, 0)
		J["wr" + s].rotation = Vector3(0, 0, 0)
	if kind == "laith" and scare < 0.1 and spd < 0.3:   # idle guitar strum
		J.elR.rotation.x = -1.2 + sin(t * 9.0) * 0.18; J.shR.rotation.x = -0.4
	# head: servo-stepped tracking + twitches
	servo_t -= dt
	if cam_pos != null:
		var hp = J.head.global_position; var d = (cam_pos - hp)
		var local = global_transform.basis.inverse() * d
		head_target = Vector2(clampf(atan2(local.x, local.z), -1.2, 1.2), clampf(atan2(local.y, Vector2(local.x, local.z).length()), -0.5, 0.6))
	if servo_t <= 0.0:
		servo_t = randf_range(0.05, 0.14)
		head_yaw = move_toward(head_yaw, head_target.x, 0.22); head_pitch = move_toward(head_pitch, head_target.y, 0.14)
	twitch_t -= dt
	if twitch_t <= 0.0:
		twitch_t = randf_range(0.6, 3.0) if not withered else randf_range(0.2, 1.0)
		twitch = Vector3(randf_range(-0.3, 0.3), randf_range(-0.2, 0.2), randf_range(-0.35, 0.35)) * (1.6 if withered else 1.0)
	twitch = twitch.lerp(Vector3.ZERO, dt * 2.5)
	var jit = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.03 * scare
	J.head.rotation = Vector3(-head_pitch + twitch.x - scare * 0.25 - 0.12, head_yaw + twitch.y, twitch.z + 0.22 * (1.0 - scare) + scare * 0.15) + jit
	for i in 5:
		if J.has("wire%d" % i): J["wire%d" % i].rotation = Vector3(sin(t * 2.1 + i) * 0.15 + a * sin(ph * 2.0) * 0.3, 0, cos(t * 1.7 + i * 2.0) * 0.12)
	# jaw: chatter while moving, gape on scare
	var chatter = (0.5 + 0.5 * sin(t * 14.0)) * 0.12 * a if withered or kind == "laith" else 0.0
	J.jaw.rotation.x = clampf(max(jaw_open, scare) * 0.8 + chatter + 0.26, 0.0, 0.95)
	# eyelids: blink, half-closed when withered
	var blink = 1.0 if fmod(t + float(get_instance_id() % 7), 4.3) < 0.12 else 0.0
	for i in lids.size():
		var lid: Node3D = lids[i]
		lid.rotation.x = lerpf(-0.45 + (0.2 if withered else 0.0), 0.3, max(blink, 0.0)) * (1.0 - scare) - scare * 1.2
	if J.has("tail0"):
		for i in 6: J["tail%d" % i].rotation.y = sin(t * 3.0 + i * 0.7) * 0.12 * (0.3 + a)
	# eye flicker
	var fl = 1.0 if randf() > 0.02 else 0.2
	for m in eyes: m.emission_energy_multiplier = eye_energy * fl * (1.0 + scare * 2.0)

func jumpscare_pose(s: float) -> void:
	scare = s; jaw_open = s

# ------------------------------------------------------------------ combat hooks (boss fight / minions)
var punch_t = 0.0
var down = 0.0
func flinch() -> void: twitch = Vector3(randf_range(-0.6, 0.6), randf_range(-0.5, 0.5), randf_range(-0.6, 0.6)); set_eyes(eye_energy, Color(1, 0.2, 0.2) if randf() < 0.3 else null)
func do_kick() -> void: jaw_open = 1.0; create_tween().tween_property(self, "jaw_open", 0.0, 0.8)
func do_punch(_k = -1) -> void: punch_t = 0.35
func knock(_tm = 3.0) -> void:
	var tw = create_tween(); tw.tween_property(J.hips, "rotation:x", -1.45, 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(J.hips, "position:y", 0.3, 0.9); set_eyes(0.0)

func _process(dt: float) -> void:
	if punch_t > 0.0:
		punch_t -= dt
		var k = sin(clampf(1.0 - punch_t / 0.35, 0.0, 1.0) * PI)
		J.shR.rotation.x = -1.5 * k; J.elR.rotation.x = -0.1
