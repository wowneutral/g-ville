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

var J = {}               # joint pivots
var eyes = []            # iris materials
var lids = []
var noise: NoiseTexture2D
static var _shader: Shader
static var _mats = {}

const SPEC = {
	"glenn": {"shell": Color(0.42, 0.25, 0.13), "belly": Color(0.78, 0.6, 0.4), "fur": 1.0, "eye": Color(0.35, 0.85, 1.0), "ear": "round", "snout": 0.22, "hat": true, "bow": Color(0.1, 0.55, 0.2), "wear": 0.3, "h": 1.0},
	"laith": {"shell": Color(0.27, 0.25, 0.34), "belly": Color(0.82, 0.8, 0.84), "fur": 1.0, "eye": Color(1.0, 0.15, 0.4), "ear": "point", "snout": 0.34, "hat": false, "bow": Color(0.6, 0.05, 0.6), "wear": 0.45, "h": 1.06},
	"gator": {"shell": Color(0.2, 0.42, 0.16), "belly": Color(0.95, 0.42, 0.06), "fur": 0.0, "eye": Color(1.0, 0.85, 0.1), "ear": "none", "snout": 0.5, "hat": false, "bow": Color(0.05, 0.15, 0.6), "wear": 0.35, "h": 1.02},
	"shadow": {"shell": Color(0.05, 0.05, 0.06), "belly": Color(0.08, 0.08, 0.09), "fur": 0.0, "eye": Color(1, 1, 1), "ear": "round", "snout": 0.22, "hat": true, "bow": Color(0.2, 0, 0), "wear": 0.8, "h": 1.15},
}

func setup(k: String, scl = 1.0, wither = false) -> void:
	kind = k; withered = wither or k == "shadow"
	var S = SPEC[k]
	eye_col = S.eye
	if _shader == null: _shader = load("res://shaders/animatronic.gdshader")
	noise = NoiseTexture2D.new(); var fn = FastNoiseLite.new(); fn.frequency = 0.05; noise.noise = fn; noise.seamless = true
	scale = Vector3.ONE * scl * S.h
	var shell = _shell(S.shell, S.shell, S.fur, S.wear)
	var belly = _shell(S.shell, S.belly, S.fur, S.wear, true)
	var pale = _shell(S.belly, S.belly, S.fur, S.wear)
	var metal = _metal()
	var dark = _flat(Color(0.03, 0.03, 0.035), 0.6)
	var teeth = _flat(Color(0.92, 0.9, 0.82), 0.35)
	# --- skeleton
	J.hips = _pivot(self, Vector3(0, 1.0, 0))
	J.chest = _pivot(J.hips, Vector3(0, 0.2, 0))
	J.neck = _pivot(J.chest, Vector3(0, 0.62, 0))
	J.head = _pivot(J.neck, Vector3(0, 0.14, 0))
	J.jaw = _pivot(J.head, Vector3(0, -0.02, 0.1))
	for sd in [-1, 1]:
		var s = "L" if sd < 0 else "R"
		J["sh" + s] = _pivot(J.chest, Vector3(sd * 0.4, 0.5, 0))
		J["el" + s] = _pivot(J["sh" + s], Vector3(0, -0.36, 0))
		J["wr" + s] = _pivot(J["el" + s], Vector3(0, -0.34, 0))
		J["th" + s] = _pivot(J.hips, Vector3(sd * 0.17, -0.04, 0))
		J["kn" + s] = _pivot(J["th" + s], Vector3(0, -0.46, 0))
		J["an" + s] = _pivot(J["kn" + s], Vector3(0, -0.46, 0))
	# --- endoskeleton (always present; visible through gaps, under withered shells)
	_cyl(J.hips, Vector3(0, 0, 0), Vector3(0, 0.82, 0), 0.04, metal)          # spine
	_box(J.hips, Vector3(0, 0, 0), Vector3(0.42, 0.1, 0.18), metal)           # pelvis plate
	_box(J.chest, Vector3(0, 0.5, 0), Vector3(0.78, 0.07, 0.12), metal)       # shoulder bar
	for i in 4: _cyl(J.chest, Vector3(-0.2, 0.15 + i * 0.1, 0.08), Vector3(0.2, 0.15 + i * 0.1, 0.08), 0.012, metal)  # ribs
	_box(J.chest, Vector3(0, 0.3, -0.06), Vector3(0.16, 0.22, 0.12), dark)    # servo pack
	_cyl(J.neck, Vector3(0, 0, 0), Vector3(0, 0.16, 0), 0.035, metal)
	for s in ["L", "R"]:
		_sph(J["sh" + s], Vector3.ZERO, 0.06, metal); _cyl(J["sh" + s], Vector3.ZERO, Vector3(0, -0.36, 0), 0.025, metal)
		_sph(J["el" + s], Vector3.ZERO, 0.05, metal); _cyl(J["el" + s], Vector3.ZERO, Vector3(0, -0.34, 0), 0.022, metal)
		_cyl(J["el" + s], Vector3(0.04, -0.02, 0), Vector3(0.03, -0.24, 0.02), 0.012, dark)   # piston
		_sph(J["th" + s], Vector3.ZERO, 0.07, metal); _cyl(J["th" + s], Vector3.ZERO, Vector3(0, -0.46, 0), 0.032, metal)
		_sph(J["kn" + s], Vector3.ZERO, 0.06, metal); _cyl(J["kn" + s], Vector3.ZERO, Vector3(0, -0.46, 0), 0.03, metal)
		_cyl(J["kn" + s], Vector3(0, -0.04, -0.05), Vector3(0, -0.36, -0.04), 0.014, dark)
		# hands: palm + 4 jointed fingers
		_box(J["wr" + s], Vector3(0, -0.06, 0), Vector3(0.09, 0.1, 0.05), metal)
		for f in 4: _cyl(J["wr" + s], Vector3(-0.03 + f * 0.02, -0.1, 0.01), Vector3(-0.035 + f * 0.024, -0.19, 0.03), 0.009, metal)
	# --- shell
	var torn = withered
	_ell(J.chest, Vector3(0, 0.3, 0.0), Vector3(0.44, 0.44, 0.34), shell)
	_ell(J.chest, Vector3(0, 0.5, 0.0), Vector3(0.46, 0.2, 0.3), shell)   # shoulders
	if k != "gator": _ell(J.chest, Vector3(0, 0.22, 0.16), Vector3(0.3, 0.32, 0.2), pale)   # belly patch
	if k == "gator":   # orange & blue UF jersey plate
		var jersey = _shell(Color(0.95, 0.42, 0.06), Color(0.05, 0.15, 0.6), 0.0, S.wear, true)
		_ell(J.chest, Vector3(0, 0.3, 0.04), Vector3(0.43, 0.38, 0.32), jersey)
		var l = Label3D.new(); l.text = "GATORS"; l.font_size = 48; l.pixel_size = 0.004; l.modulate = Color(0.05, 0.15, 0.6); l.position = Vector3(0, 0.38, 0.36); l.outline_size = 0; J.chest.add_child(l)
	_ell(J.hips, Vector3(0, 0.04, 0), Vector3(0.36, 0.22, 0.28), shell)
	if not torn: _ell(J.chest, Vector3(0, 0.05, 0), Vector3(0.34, 0.2, 0.27), shell)
	for s in ["L", "R"]:
		var bare_arm = torn and s == "L"
		if not bare_arm:
			_ell(J["sh" + s], Vector3(0, -0.17, 0), Vector3(0.125, 0.23, 0.125), shell)
			_ell(J["el" + s], Vector3(0, -0.16, 0), Vector3(0.11, 0.21, 0.11), shell)
		_ell(J["wr" + s], Vector3(0, -0.1, 0.01), Vector3(0.1, 0.11, 0.065), pale if k != "shadow" else dark)
		if not (torn and s == "R"): _ell(J["th" + s], Vector3(0, -0.22, 0), Vector3(0.13, 0.27, 0.13), shell)
		_ell(J["kn" + s], Vector3(0, -0.22, 0), Vector3(0.11, 0.25, 0.11), shell)
		_ell(J["an" + s], Vector3(0, -0.02, 0.09), Vector3(0.13, 0.08, 0.22), pale if k != "gator" else shell)  # feet
	# --- head
	var hd = J.head
	_ell(hd, Vector3(0, 0.13, 0), Vector3(0.28, 0.26, 0.25), shell)
	if k != "gator":
		for sd in [-1, 1]: _ell(hd, Vector3(sd * 0.12, 0.02, 0.13), Vector3(0.11, 0.09, 0.1), shell)   # cheeks
	for sd in [-1, 1]:
		var br = _box(hd, Vector3(sd * 0.1, 0.27, 0.215), Vector3(0.12, 0.028, 0.03), dark); br.rotation.z = sd * (0.25 if k != "laith" else -0.35)
	var sn = float(S.snout)
	if k == "gator":
		var dg = _shell(Color(0.14, 0.32, 0.11), Color(0.14, 0.32, 0.11), 0.0, S.wear)
		_ell(hd, Vector3(0, 0.07, 0.42), Vector3(0.15, 0.075, 0.34), dg); _ell(J.jaw, Vector3(0, -0.06, 0.36), Vector3(0.14, 0.055, 0.32), _shell(Color(0.85, 0.8, 0.55), Color(0.85, 0.8, 0.55), 0.0, S.wear))
		for sd in [-1, 1]: _ell(hd, Vector3(sd * 0.05, 0.13, 0.72), Vector3(0.025, 0.02, 0.02), dark)
		for i in 9:
			for sd in [-1, 1]:
				_cone(hd, Vector3(sd * 0.13, 0.0, 0.18 + i * 0.06), 0.014, 0.05, teeth).rotation.x = PI
				_cone(J.jaw, Vector3(sd * 0.12, -0.02, 0.15 + i * 0.06), 0.013, 0.045, teeth)
		sn = -10.0
	if sn > -1.0: _ell(hd, Vector3(0, 0.05, 0.16 + sn * 0.35), Vector3(0.13 + sn * 0.05, 0.08, 0.1 + sn * 0.3), pale if k != "gator" else shell)   # upper muzzle
	if sn > -1.0: _ell(hd, Vector3(0, 0.1, 0.27 + sn * 0.7), Vector3(0.05, 0.04, 0.035), dark)   # nose
	if sn > -1.0: _ell(J.jaw, Vector3(0, -0.06, 0.08 + sn * 0.35), Vector3(0.12 + sn * 0.04, 0.05, 0.09 + sn * 0.3), pale if k != "gator" else shell)  # lower jaw
	if sn > -1.0: _box(J.jaw, Vector3(0, -0.03, 0.05 + sn * 0.3), Vector3(0.18, 0.02, 0.12 + sn * 0.5), _flat(Color(0.25, 0.04, 0.05), 0.7))  # mouth
	else: _box(J.jaw, Vector3(0, -0.025, 0.36), Vector3(0.2, 0.02, 0.55), _flat(Color(0.3, 0.05, 0.06), 0.7))
	var nt = 6 if sn > -1.0 else 0
	for i in nt:
		var u = float(i) / (nt - 1) * 2.0 - 1.0
		var tz = 0.12 + sn * 0.45 + (1.0 - abs(u)) * (0.06 + sn * 0.25) - 0.04
		_box(hd, Vector3(u * (0.09 + sn * 0.03), 0.0, tz), Vector3(0.022, 0.045, 0.02), teeth)
		_box(J.jaw, Vector3(u * (0.085 + sn * 0.03), -0.02, tz - 0.01), Vector3(0.02, 0.04, 0.02), teeth)
	# eyes: dark socket + glowing iris + eyelid
	for sd in [-1, 1]:
		var ep = Vector3(sd * 0.1, 0.19, 0.2) if k != "gator" else Vector3(sd * 0.11, 0.26, 0.16)
		_ell(hd, ep, Vector3(0.068, 0.062, 0.045), dark)
		_ell(hd, ep + Vector3(0, 0, 0.006), Vector3(0.056, 0.056, 0.045), _flat(Color(0.92, 0.92, 0.9), 0.15))
		var im = StandardMaterial3D.new(); im.albedo_color = eye_col; im.emission_enabled = true; im.emission = eye_col; im.emission_energy_multiplier = eye_energy; im.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var ir = _ell(hd, ep + Vector3(0, 0, 0.038), Vector3(0.02, 0.022 if k != "gator" else 0.03, 0.01), im)
		if k == "gator": ir.scale.x = 0.008
		eyes.append(im)
		var lid = _pivot(hd, ep + Vector3(0, 0.0, 0))
		_ell(lid, Vector3(0, 0.03, 0.012), Vector3(0.058, 0.035, 0.045), shell)
		lids.append(lid)
	var gl = OmniLight3D.new(); gl.light_color = eye_col; gl.light_energy = 0.6; gl.omni_range = 2.2; gl.position = Vector3(0, 0.17, 0.35); hd.add_child(gl); J.eyelight = gl
	# ears / hat / props
	match S.ear:
		"round":
			for sd in [-1, 1]: _ell(hd, Vector3(sd * 0.2, 0.36, -0.02), Vector3(0.09, 0.09, 0.035), shell); _ell(hd, Vector3(sd * 0.2, 0.36, 0.005), Vector3(0.055, 0.055, 0.02), pale)
		"point":
			for sd in [-1, 1]:
				var e = _cone(hd, Vector3(sd * 0.15, 0.42, -0.02), 0.09, 0.3, shell); e.rotation.z = -sd * 0.3
				var ei = _cone(hd, Vector3(sd * 0.15, 0.41, 0.012), 0.05, 0.2, pale); ei.rotation.z = -sd * 0.3
	if S.hat:
		_cylm(hd, Vector3(0, 0.39, -0.01), 0.15, 0.012, dark if k != "shadow" else _flat(Color(0.02, 0.02, 0.02))); _cylm(hd, Vector3(0, 0.49, -0.01), 0.095, 0.22, dark)
		_cylm(hd, Vector3(0, 0.42, -0.01), 0.098, 0.035, _flat(S.bow, 0.5))
	# bowtie / collar
	_ell(J.chest, Vector3(-0.06, 0.6, 0.2), Vector3(0.07, 0.045, 0.03), _flat(S.bow, 0.4)); _ell(J.chest, Vector3(0.06, 0.6, 0.2), Vector3(0.07, 0.045, 0.03), _flat(S.bow, 0.4))
	if k == "laith":   # spiked collar + phonk guitar
		for i in 8:
			var a = TAU * i / 8.0; _cone(J.neck, Vector3(sin(a) * 0.1, 0.02, cos(a) * 0.1), 0.012, 0.04, metal).rotation = Vector3(PI / 2 * cos(a), 0, -PI / 2 * sin(a))
		var gt = _pivot(J.chest, Vector3(0.05, 0.2, 0.3)); gt.rotation.z = 0.9
		_box(gt, Vector3(0, 0, 0), Vector3(0.32, 0.22, 0.05), _shell(Color(0.5, 0.0, 0.6), Color(0.5, 0, 0.6), 0.0, 0.2)); _box(gt, Vector3(0.36, 0, 0), Vector3(0.45, 0.04, 0.03), _flat(Color(0.15, 0.09, 0.05)))
	if k == "glenn":   # microphone in right hand
		_cyl(J.wrR, Vector3(0, -0.12, 0.04), Vector3(0, -0.12, 0.2), 0.015, dark); _sph(J.wrR, Vector3(0, -0.12, 0.22), 0.03, metal)
	if k == "gator":   # tail
		var tp = J.hips; var seg = null
		for i in 6:
			seg = _pivot(tp, Vector3(0, -0.02 if i == 0 else 0.0, -0.18 if i == 0 else -0.16)); seg.rotation.x = 0.12
			_ell(seg, Vector3(0, 0, -0.08), Vector3(0.13 - i * 0.018, 0.1 - i * 0.012, 0.11), shell); tp = seg
			J["tail%d" % i] = seg
	if withered: eye_energy = 5.0
	set_eyes(eye_energy)

# ------------------------------------------------------------------ builders
func _shell(c1: Color, c2: Color, fur: float, wear: float, stripe = false) -> ShaderMaterial:
	var key = "%s%s%s%s%s" % [c1, c2, fur, wear, stripe]
	if _mats.has(key): return _mats[key]
	var m = ShaderMaterial.new(); m.shader = _shader
	m.set_shader_parameter("base", c1); m.set_shader_parameter("base2", c2); m.set_shader_parameter("fur", fur); m.set_shader_parameter("wear", wear)
	m.set_shader_parameter("stripe", 1.0 if stripe else 0.0); m.set_shader_parameter("noise_tex", noise); m.set_shader_parameter("gloss", 0.8)
	_mats[key] = m; return m

func _metal() -> StandardMaterial3D:
	if _mats.has("metal"): return _mats.metal
	var m = StandardMaterial3D.new(); m.albedo_color = Color(0.42, 0.42, 0.44); m.metallic = 0.92; m.roughness = 0.34
	m.normal_enabled = true; m.normal_texture = noise; _mats.metal = m; return m

func _flat(c: Color, r = 0.6) -> StandardMaterial3D:
	var key = "f%s%s" % [c, r]
	if _mats.has(key): return _mats[key]
	var m = StandardMaterial3D.new(); m.albedo_color = c; m.roughness = r; _mats[key] = m; return m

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
	J.hips.position.y = 1.0 - abs(sin(ph)) * 0.05 * a
	J.hips.rotation.y = sin(ph) * 0.08 * a
	J.chest.rotation = Vector3(0.08 * a + run * 0.18, -sin(ph) * 0.1 * a, sin(ph) * 0.04 * a)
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
		twitch_t = randf_range(1.2, 5.0) if not withered else randf_range(0.3, 1.5)
		twitch = Vector3(randf_range(-0.3, 0.3), randf_range(-0.2, 0.2), randf_range(-0.35, 0.35)) * (1.6 if withered else 1.0)
	twitch = twitch.lerp(Vector3.ZERO, dt * 6.0)
	var jit = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.03 * scare
	J.head.rotation = Vector3(-head_pitch + twitch.x - scare * 0.25, head_yaw + twitch.y, twitch.z + scare * 0.15) + jit
	# jaw: chatter while moving, gape on scare
	var chatter = (0.5 + 0.5 * sin(t * 14.0)) * 0.12 * a if withered or kind == "laith" else 0.0
	J.jaw.rotation.x = clampf(max(jaw_open, scare) * 0.75 + chatter, 0.0, 0.85)
	# eyelids: blink, half-closed when withered
	var blink = 1.0 if fmod(t + float(get_instance_id() % 7), 4.3) < 0.12 else 0.0
	for i in lids.size():
		var lid: Node3D = lids[i]
		lid.rotation.x = lerpf(-0.9 + (0.4 if withered else 0.0), 0.3, max(blink, 0.0)) * (1.0 - scare) - scare * 1.2
	if kind == "gator":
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
