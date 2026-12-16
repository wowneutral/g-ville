extends Node3D
## GLENN'S MEGA PIZZAPLEX: a five-night survival horror game inside the Oaks Mall.
## Free-roam nights (Forgotten Memories / Security Breach): first person, flashlight, stamina, lockers,
## breakers / tokens / fuses objectives, then escape through the lobby doors.
## Night 3 is a classic security-office night (doors, lights, cameras, power).
## Night 5 is the LAITH-BOT phonk boss fight in the atrium.
## Animatronics: GLENN (bear, hunts by sight and sound), GATOR (fast, freezes in your flashlight),
## LAITH (wolf, only moves while you aren't looking), SHADOW GLENN (Night 4 blackout, vanishes in light).

const Kit = preload("res://scripts/br/kit.gd")
const Anim = preload("res://scripts/pz/animatronic.gd")
const HumanS = preload("res://scripts/person.gd")
const PZ = Vector3(0, -1600, 0)
var g
var built = false
var mode = ""          # "", "menu", "roam", "hide", "night" (office), "jumpscare", "boss", "won"
var night = 1
var env: Environment
var root: Node3D
var ui: CanvasLayer
var lbl_time: Label
var lbl_power: Label
var lbl_cam: Label
var lbl_help: Label
var lbl_tasks: Label
var lbl_prompt: Label
var tablet: ColorRect
var slats: ColorRect
var vign: ColorRect
var boss_bar: ProgressBar
var boss_lbl: Label
var entrance = Vector3(-778, 0, -64)
var marker: Node3D
var t = 0.0
# player (free roam)
var yaw = 0.0
var pitch = 0.0
var stamina = 100.0
var battery = 100.0
var flash: SpotLight3D
var flash_on = false
var crouch = false
var bob = 0.0
var step_t = 0.0
var hidden_in = null
var hold_t = 0.0
var hold_target = null
var exit_open = false
# objectives
var tasks = []        # {kind, pos, done, node, label}
var fuses_held = 0
var exit_door: MeshInstance3D
# AI
var bots = []
var graph: AStar3D
var NODES = {}
var lockers = []
var room_lights = []
var neon = []
var amb: AudioStreamPlayer
var heart: AudioStreamPlayer
var mbox: AudioStreamPlayer
var music: AudioStreamPlayer
var shadow_t = 30.0
var decor = []
var statue: Node3D
var breath = 100.0
var hold_breath = false
var exposed_t = 0.0
var event_t = 15.0
var lbl_obj: Label
var chase_p: AudioStreamPlayer
# office night
var cam_yaw = 0.0
var hour = 0.0
var power = 100.0
var doors = [false, false]
var lights_on = [false, false]
var door_nodes = []
var door_lights = []
var cam_up = false
var cam_i = 0
var CAMS = []
var office_light: OmniLight3D
# jumpscare
var scare_t = 0.0
var scare_bot = null
# boss
var boss = null
var boss_hp = 3000.0
const BOSS_MAX = 3000.0
var phase = 1
var atk_t = 0.0
var projectiles = []
var minions = []
var rings = []
var laser: MeshInstance3D
var laser_on = false
var laser_ang = 0.0
var charge = {}
var strobe = []

const PHONE = {
	1: ["Hello, hello? Uh, welcome to your first night at Glenn's Mega Pizzaplex.", "The power's been tripping all week. Flip the three breakers and you can head home.", "Oh, and the animatronics get a little... wander-y at night. If one sees you, hide. The lockers work great."],
	2: ["Hey, you made it to night two! Management dropped Faz-Tokens all over the building. Grab them.", "The Gator gets a little excited. Point your flashlight at him and he freezes. Don't ask me why."],
	3: ["Tonight you're in the security office. Doors, lights, cameras. Classic.", "Watch your power. If it runs out... well. Just don't let it run out."],
	4: ["Uh, so there's been a blackout. Find four fuses and get the generator in Parts and Service running.", "Laith only moves when you're not looking at him. So... keep looking at him.", "And if you see a shadow that looks like Glenn... shine your light on it. Please."],
	5: ["Okay. This is it. Laith-bot took over the atrium. I'm, uh, not gonna stay on the phone for this one. Good luck."],
}

func _phone(n: int) -> void:
	await get_tree().create_timer(5.5).timeout
	for line in PHONE.get(n, []):
		if night != n or mode in ["menu", "", "jumpscare", "won"]: return
		g.hud.say("Phone", line)
		await get_tree().create_timer(2.6 + line.length() * 0.058).timeout

const NIGHTS = {
	1: {"name": "NIGHT 1 · FIRST SHIFT", "sub": "The power's out. Flip the 3 breakers, then get out through the lobby.", "bots": ["glenn"], "tasks": "breakers3"},
	2: {"name": "NIGHT 2 · PARTY FAVORS", "sub": "Collect 5 Faz-Tokens and flip 2 breakers. Gator freezes in your flashlight.", "bots": ["glenn", "gator"], "tasks": "tokens"},
	3: {"name": "NIGHT 3 · SECURITY OFFICE", "sub": "Survive 12 AM to 6 AM in the office. Doors, lights, cameras. Watch your power.", "bots": ["glenn", "gator", "laith"], "tasks": "office"},
	4: {"name": "NIGHT 4 · BLACKOUT", "sub": "Find 4 fuses, power the generator in Parts & Service. Laith only moves when you look away.", "bots": ["glenn", "gator", "laith", "shadow"], "tasks": "fuses"},
	5: {"name": "NIGHT 5 · PHONK OVERLORD", "sub": "LAITH-BOT has taken over the atrium. End this.", "bots": [], "tasks": "boss"},
}

func setup(game) -> void:
	g = game
	if g.W.OSM: entrance = Vector3(float(g.W.spot.mall[0]), 0, float(g.W.spot.mall[1]))
	var l = Label3D.new(); l.text = "GLENN'S MEGA PIZZAPLEX"; l.font_size = 200; l.pixel_size = 0.03; l.modulate = Color(2.2, 0.5, 1.6); l.outline_size = 20
	l.position = entrance + Vector3(0, 16, 0) if g.W.OSM else Vector3(-778, 20, -121.6); l.shaded = false
	if g.W.OSM: l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	g.add_child(l)
	marker = g.mis._marker(entrance, "P", Color(1, 0.3, 0.9))

func near_entrance() -> bool: return mode == "" and g.P.car == null and g.body.global_position.distance_to(entrance) < 3.0

# ================================================================== BUILD
func _flat(c: Color, r = 0.6, m = 0.0, e = 0.0) -> StandardMaterial3D: return Kit.flat(c, r, m, e)

func _neon(c: Color, e = 6.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new(); m.albedo_color = c; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	neon.append([m, e]); return m

func _shader_mat(code: String, params = {}) -> ShaderMaterial:
	var m = ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = code
	for k in params: m.set_shader_parameter(k, params[k])
	return m

## room: rect [x0,z0,x1,z1], walls inset 0.15; openings per side as [[a,b], ...] along that side; h = height
func _room(B, x0: float, z0: float, x1: float, z1: float, h: float, fm: Material, wm: Material, cm: Material, op = {}, oh = 3.0, neon_col = null) -> void:
	B.quad(fm, Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(x1, 0, z0), Vector3(x0, 0, z0), [Vector2(x0, z1), Vector2(x1, z1), Vector2(x1, z0), Vector2(x0, z0)])
	B.col(Vector3((x0 + x1) * 0.5, -0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, 1, z1 - z0))
	if cm: B.quad(cm, Vector3(x0, h, z0), Vector3(x1, h, z0), Vector3(x1, h, z1), Vector3(x0, h, z1)); B.col(Vector3((x0 + x1) * 0.5, h + 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, 1, z1 - z0))
	var i = 0.15
	if neon_col != null:
		var nm = _neon(neon_col, 5.0); var y = min(h - 0.6, 3.6)
		for seg in [[Vector3(x0 + 0.32, y, z0 + 0.32), Vector3(x1 - x0 - 0.6, 0.06, 0.04), Vector3((x0 + x1) * 0.5, y, z0 + 0.32)], [null, Vector3(x1 - x0 - 0.6, 0.06, 0.04), Vector3((x0 + x1) * 0.5, y, z1 - 0.32)],
			[null, Vector3(0.04, 0.06, z1 - z0 - 0.6), Vector3(x0 + 0.32, y, (z0 + z1) * 0.5)], [null, Vector3(0.04, 0.06, z1 - z0 - 0.6), Vector3(x1 - 0.32, y, (z0 + z1) * 0.5)]]:
			B.box(nm, seg[2], seg[1], false)
	var sides = {"s": [Vector3(x0, 0, z0 + i), Vector3(x1, 0, z0 + i), x0], "n": [Vector3(x0, 0, z1 - i), Vector3(x1, 0, z1 - i), x0], "w": [Vector3(x0 + i, 0, z0), Vector3(x0 + i, 0, z1), z0], "e": [Vector3(x1 - i, 0, z0), Vector3(x1 - i, 0, z1), z0]}
	for sd in sides:
		var a: Vector3 = sides[sd][0]; var b: Vector3 = sides[sd][1]; var base: float = sides[sd][2]
		var L = a.distance_to(b); var dir = (b - a) / L
		var cuts = [0.0]
		for o in op.get(sd, []): cuts.append(float(o[0]) - base); cuts.append(float(o[1]) - base)
		cuts.append(L)
		for k in range(0, cuts.size(), 2):
			if cuts[k + 1] - cuts[k] > 0.05: B.wall(wm, a + dir * cuts[k], a + dir * cuts[k + 1], h, 0.3)
		for k in range(1, cuts.size() - 1, 2):   # lintels above openings
			if h > oh + 0.1: B.box(wm, a + dir * (cuts[k] + cuts[k + 1]) * 0.5 + Vector3(0, (oh + h) * 0.5, 0), (Vector3(abs(dir.x) * (cuts[k + 1] - cuts[k]) + abs(dir.z) * 0.3, h - oh, abs(dir.z) * (cuts[k + 1] - cuts[k]) + abs(dir.x) * 0.3)))

func _light(p: Vector3, c: Color, e: float, r: float, shadow = false) -> OmniLight3D:
	e *= 3.2; r *= 1.35
	var l = OmniLight3D.new(); l.position = p; l.light_color = c; l.light_energy = e; l.omni_range = r; l.shadow_enabled = shadow; l.light_volumetric_fog_energy = 1.5
	root.add_child(l); room_lights.append([l, e, c]); return l

func _spot(p: Vector3, at: Vector3, c: Color, e: float, ang = 30.0, rng_ = 30.0, shadow = true) -> SpotLight3D:
	var s = SpotLight3D.new(); root.add_child(s); s.position = p; s.look_at(root.global_position + at); s.light_color = c; s.light_energy = e; s.spot_angle = ang; s.spot_range = rng_; s.shadow_enabled = shadow; s.light_volumetric_fog_energy = 3.0
	room_lights.append([s, e, c]); return s

func _label(text: String, p: Vector3, yaw_: float, c: Color, size = 96, px = 0.01) -> Label3D:
	var l = Label3D.new(); l.text = text; l.font_size = size; l.pixel_size = px; l.modulate = c; l.position = p; l.rotation.y = yaw_; l.shaded = false; l.outline_size = 12; l.outline_modulate = Color(0, 0, 0, 0.6); root.add_child(l); return l

# ================================================================== new wings: raceway, daycare, laser tag
func _wings(B, M: Dictionary) -> Array:
	var rng = RandomNumberGenerator.new(); rng.seed = 7
	var E = []
	var black = _flat(Color(0.02, 0.02, 0.025), 0.7)
	# ---------------------------------------------------- GATOR RACEWAY (go-karts) x 40..92, z -30..30
	var asphalt = _shader_mat("shader_type spatial; uniform sampler2D nz : repeat_enable; varying vec3 wp; void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; } void fragment(){ float n = texture(nz, wp.xz * 0.2).r; float g = texture(nz, wp.xz * 3.0).r; ALBEDO = vec3(0.16, 0.16, 0.17) * (0.8 + 0.4 * n) * (0.9 + 0.2 * g); ROUGHNESS = 0.5 + 0.3 * g; SPECULAR = 0.6; }", {"nz": Kit.noise_tex})
	var w_race = M.plaster.call(Color(0.25, 0.5, 0.3))
	_room(B, 40, -30, 92, 30, 13.0, asphalt, w_race, M.c_dark, {"w": [[-2, 3]]}, 4.0, Color(0.2, 1.0, 0.4))
	_label("GATOR RACEWAY", Vector3(40.3, 7.5, 0.5), PI / 2, Color(0.3, 2.2, 0.6), 300, 0.02)
	_label("GATOR RACEWAY", Vector3(91.7, 9.0, 0), -PI / 2, Color(0.3, 2.2, 0.6), 400, 0.025)
	# track: a stadium oval of white-red kerbs and tyre walls
	var kerb_r = _flat(Color(0.85, 0.08, 0.06), 0.5); var kerb_w = _flat(Color(0.92, 0.92, 0.9), 0.5)
	var tyre = _flat(Color(0.03, 0.03, 0.03), 0.9)
	var cx = 66.0; var cz = 0.0
	for ring in [[10.0, 0.0], [21.0, 1.0]]:
		var rr: float = ring[0]
		var nseg = 72
		for i in nseg:
			var a0 = TAU * i / nseg; var a1 = TAU * (i + 1) / nseg
			var sx = 1.0 if rr < 15 else 1.0
			var ex = rr + (6.0 if rr < 15 else 3.0)
			var p0 = Vector3(cx + cos(a0) * ex, 0.0, cz + sin(a0) * rr); var p1 = Vector3(cx + cos(a1) * ex, 0.0, cz + sin(a1) * rr)
			var mid = (p0 + p1) * 0.5; var L = p0.distance_to(p1)
			var dirv = (p1 - p0).normalized(); var yaw_k = atan2(dirv.x, dirv.z)
			var km = kerb_r if i % 2 == 0 else kerb_w
			var nrm = Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5)) * (1.0 if ring[1] > 0.5 else -1.0)
			var sd2 = Vector3(-dirv.z, 0, dirv.x) * 0.35
			B.quad(km, p0 - sd2 + Vector3(0, 0.015, 0), p1 - sd2 + Vector3(0, 0.015, 0), p1 + sd2 + Vector3(0, 0.015, 0), p0 + sd2 + Vector3(0, 0.015, 0))
			B.quad(km, p0 + sd2 + Vector3(0, 0.015, 0), p1 + sd2 + Vector3(0, 0.015, 0), p1 - sd2 + Vector3(0, 0.015, 0), p0 - sd2 + Vector3(0, 0.015, 0))
			# tyre stacks behind the kerb (not across the doorway / patrol crossings)
			if i % 2 == 0 and abs(mid.z) > 3.5 and abs(mid.x - cx) > 3.5:
				var tp = mid + nrm * 0.9
				B.cyl(tyre, tp, tp + Vector3(0, 0.9, 0), 0.36, 10, true)
				B.cyl(_flat(Color(0.95, 0.95, 0.95) if (i / 2) % 2 == 0 else Color(0.9, 0.1, 0.1), 0.6), tp + Vector3(0, 0.3, 0), tp + Vector3(0, 0.42, 0), 0.37, 10, false)
	# start/finish gantry + chequered line
	for k in 2:
		for j in 18: B.box(kerb_w if (k + j) % 2 == 0 else black, Vector3(cx - 0.3 + 0.6 * k, 0.012, -20.6 + j * 0.6), Vector3(0.6, 0.02, 0.6), false)
	B.box(_flat(Color(0.15, 0.15, 0.17), 0.4, 0.6), Vector3(cx - 0.2, 5.5, -15.5), Vector3(0.5, 0.5, 13.0), false)
	for side in [-1.0, 1.0]: B.box(_flat(Color(0.15, 0.15, 0.17), 0.4, 0.6), Vector3(cx - 0.2, 2.75, -15.5 + side * 6.3), Vector3(0.4, 5.5, 0.4))
	for k in 5: B.box(_neon(Color(1.0, 0.1, 0.05) if k < 3 else Color(0.1, 1.0, 0.2), 6.0), Vector3(cx - 0.5, 5.5, -17.5 + k * 1.0), Vector3(0.1, 0.35, 0.35), false)
	# karts lined up on the grid
	var kcols = [Color(0.9, 0.1, 0.1), Color(0.1, 0.4, 0.95), Color(1.0, 0.75, 0.1), Color(0.1, 0.8, 0.3), Color(0.9, 0.3, 0.8), Color(1.0, 0.45, 0.05)]
	for k in 6:
		var kp = Vector3(cx + 4.0 + (k % 2) * 3.0, 0, -19.0 + (k / 2) * 2.6 - 2.0 + (k % 2) * 1.3)
		var km = _flat(kcols[k], 0.3, 0.3)
		B.box(km, kp + Vector3(0, 0.3, 0), Vector3(1.9, 0.25, 1.1))
		B.box(km, kp + Vector3(-0.85, 0.45, 0), Vector3(0.35, 0.3, 1.0), false)
		B.box(black, kp + Vector3(0.2, 0.55, 0), Vector3(0.5, 0.5, 0.5), false)
		for wx in [-0.7, 0.7]:
			for wz in [-0.6, 0.6]: B.cyl(tyre, kp + Vector3(wx, 0.2, wz - 0.12), kp + Vector3(wx, 0.2, wz + 0.12), 0.2, 10, false)
	# grandstand bleachers on the north wall
	var seat = _flat(Color(0.06, 0.3, 0.12), 0.6)
	for row in 6:
		B.box(seat, Vector3(cx, 0.4 + row * 0.55, 26.0 + row * 0.6 - 2.0), Vector3(36.0, 0.8 + row * 1.1, 0.6))
	# hanging chequered flags and spot rigs
	for k in 6:
		var fx = 46.0 + k * 9.0
		B.box(_flat(Color(0.9, 0.9, 0.9), 0.6), Vector3(fx, 10.5, -28.5), Vector3(2.4, 1.6, 0.05), false)
		for q in 4:
			B.box(black, Vector3(fx - 0.9 + (q % 2) * 1.2, 10.9 - (q / 2) * 0.8, -28.45), Vector3(0.6, 0.4, 0.06), false)
		_spot(Vector3(fx, 12.5, 0), Vector3(fx, 0, rng.randf_range(-15, 15)), [Color(0.3, 1.0, 0.5), Color(1.0, 0.9, 0.7), Color(0.9, 0.2, 1.0)][k % 3], 3.0, 40.0, 30.0, false)
	for lx in [48.0, 66.0, 84.0]:
		for lz in [-18.0, 0.0, 18.0]: _light(Vector3(lx, 10.0, lz), Color(1.0, 0.95, 0.85) if lz != 0.0 else Color(0.4, 1.0, 0.6), 1.6, 18.0)
	NODES.merge({"race_w": Vector3(44, 0, 0.5), "race_s": Vector3(66, 0, -17), "race_c": Vector3(66, 0, 0), "race_n": Vector3(66, 0, 17), "race_e": Vector3(86, 0, 0)})
	E.append_array([["dining", "race_w"], ["race_w", "race_s"], ["race_w", "race_n"], ["race_s", "race_e"], ["race_n", "race_e"], ["race_w", "race_c"], ["race_c", "race_e"]])
	# ---------------------------------------------------- SUNNYSIDE DAYCARE x -16..16, z 40..68
	var pastel_floor = _shader_mat("shader_type spatial; varying vec3 wp; void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; } void fragment(){ vec2 c = floor(wp.xz / 1.0); float k = fract(sin(dot(c, vec2(12.9, 78.2))) * 43758.5); vec3 col = k < 0.25 ? vec3(0.95, 0.55, 0.55) : (k < 0.5 ? vec3(0.55, 0.8, 0.95) : (k < 0.75 ? vec3(0.98, 0.88, 0.45) : vec3(0.6, 0.9, 0.6))); vec2 f = fract(wp.xz); float seam = step(0.97, max(f.x, f.y)); ALBEDO = col * (1.0 - seam * 0.4); ROUGHNESS = 0.8; }")
	var w_day = M.plaster.call(Color(0.95, 0.82, 0.55))
	_room(B, -16, 40, 16, 68, 11.0, pastel_floor, w_day, M.c_dark, {"s": [[12.5, 15.5]]}, 4.0, Color(1.0, 0.75, 0.3))
	_label("SUNNYSIDE DAYCARE", Vector3(0, 6.5, 40.3), 0.0, Color(2.0, 1.4, 0.4), 260, 0.018)
	_label("☀ please keep the lights ON ☀", Vector3(0, 5.4, 40.3), 0.0, Color(1.6, 1.2, 0.5), 120, 0.012)
	# ball pit
	var pit_wall = _flat(Color(0.2, 0.55, 0.9), 0.5)
	for sd in [[Vector3(-12, 0, 56), Vector3(-4, 0, 56)], [Vector3(-4, 0, 56), Vector3(-4, 0, 64)], [Vector3(-4, 0, 64), Vector3(-12, 0, 64)], [Vector3(-12, 0, 64), Vector3(-12, 0, 56)]]:
		B.wall(pit_wall, sd[0], sd[1], 0.9, 0.3)
	var ball = SphereMesh.new(); ball.radius = 0.16; ball.height = 0.32; ball.radial_segments = 8; ball.rings = 4
	var mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = ball; mm.instance_count = 900
	for i in 900:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(rng.randf_range(-11.7, -4.3), rng.randf_range(0.15, 0.75), rng.randf_range(56.3, 63.7))))
		mm.set_instance_color(i, [Color(0.95, 0.15, 0.15), Color(0.15, 0.4, 0.95), Color(1.0, 0.85, 0.1), Color(0.2, 0.8, 0.3), Color(0.9, 0.3, 0.8)][i % 5])
	var bm = StandardMaterial3D.new(); bm.vertex_color_use_as_albedo = true; bm.roughness = 0.25
	var mmi = MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = bm; root.add_child(mmi)
	# slide + climbing tower
	var tower = _flat(Color(0.95, 0.4, 0.2), 0.4); var tower2 = _flat(Color(0.3, 0.75, 0.4), 0.4)
	for k in 4:
		B.cyl(tower2, Vector3(4 + (k % 2) * 4, 0, 50 + (k / 2) * 4), Vector3(4 + (k % 2) * 4, 4.2, 50 + (k / 2) * 4), 0.15, 8, true)
	B.box(tower, Vector3(6, 2.2, 52), Vector3(4.4, 0.2, 4.4))
	B.box(_flat(Color(0.95, 0.85, 0.2), 0.4), Vector3(6, 4.6, 52), Vector3(4.6, 0.8, 4.6), false)
	var sl = _flat(Color(0.95, 0.3, 0.6), 0.25)
	for k in 12:
		var tt = k / 12.0
		B.box(sl, Vector3(10.5 + tt * 4.0, 2.2 - tt * 1.9, 52), Vector3(0.4, 0.12, 1.3), false)
	# giant sun & moon mobiles
	var sun = _neon(Color(1.0, 0.75, 0.2), 2.5); var moon = _neon(Color(0.4, 0.55, 1.0), 2.5)
	B.blob(sun, Vector3(-6, 8.5, 48), Vector3(1.6, 1.6, 1.6), 14)
	for k in 12:
		var a = TAU * k / 12.0
		B.box(sun, Vector3(-6 + cos(a) * 2.4, 8.5 + sin(a) * 2.4, 48), Vector3(0.25, 0.9, 0.25), false)
	B.blob(moon, Vector3(6, 8.5, 62), Vector3(1.5, 1.5, 0.6), 14)
	B.blob(M.c_dark, Vector3(6.9, 8.8, 62.2), Vector3(1.25, 1.25, 0.7), 14)
	# kid tables, crayons drawings on the walls
	for k in 6:
		var tp = Vector3(-11 + (k % 3) * 4.0, 0, 44 + (k / 3) * 4.5)
		B.box(_flat([Color(0.9, 0.3, 0.3), Color(0.3, 0.6, 0.95), Color(0.95, 0.8, 0.2)][k % 3], 0.5), tp + Vector3(0, 0.55, 0), Vector3(1.6, 0.08, 1.0))
		B.cyl(_flat(Color(0.9, 0.9, 0.9), 0.5), tp, tp + Vector3(0, 0.55, 0), 0.06, 6, true)
	for k in 8:
		var dp = Vector3(15.8, 1.6 + rng.randf_range(-0.3, 0.6), 43 + k * 3.0)
		B.box(_flat(Color(0.98, 0.98, 0.96), 0.9), dp, Vector3(0.03, 0.9, 1.2), false)
		_label(["GLENN", "MY FAMILY", "SUN ☀", "LAITH :)", "help", "MOON", "DONT LOOK", "friends"][k], dp + Vector3(-0.03, 0, 0), -PI / 2, [Color(0.9, 0.2, 0.2), Color(0.2, 0.3, 0.9), Color(0.9, 0.6, 0.1), Color(0.2, 0.7, 0.3)][k % 4], 64, 0.006)
	for lx in [-9.0, 9.0]:
		for lz in [46.0, 61.0]: _light(Vector3(lx, 8.0, lz), Color(1.0, 0.88, 0.62), 1.6, 15.0)
	NODES.merge({"day_s": Vector3(14, 0, 43), "day": Vector3(0, 0, 54), "day_n": Vector3(0, 0, 65), "day_w": Vector3(-14, 0, 50), "day_e": Vector3(13, 0, 60)})
	E.append_array([["stage_e", "day_s"], ["day_s", "day"], ["day", "day_n"], ["day", "day_w"], ["day", "day_e"], ["day_s", "day_e"]])
	# ---------------------------------------------------- LASER TAG ARENA x -84..-40, z -8..30
	var lz_floor = M.carpet
	_room(B, -84, -8, -40, 30, 8.0, lz_floor, black, M.c_dark, {"e": [[4, 8]]}, 3.2, Color(0.1, 1.0, 1.0))
	_label("GLENN BLAST LASER TAG", Vector3(-40.3, 4.6, 6), -PI / 2, Color(0.4, 2.2, 2.4), 200, 0.014)
	var edge_cols = [Color(0.1, 1.0, 1.0), Color(1.0, 0.1, 0.8), Color(0.6, 1.0, 0.1), Color(1.0, 0.5, 0.0)]
	# maze blocks in the four quadrants, leaving the two cross corridors clear for patrols
	for qx in [-1, 1]:
		for qz in [-1, 1]:
			for k in 6:
				var bx = -62.0 + qx * rng.randf_range(4.0, 19.0); var bz = 11.0 + qz * rng.randf_range(4.0, 17.0)
				if abs(bz - 6.0) < 3.5 or abs(bx + 62.0) < 3.5: continue
				var sz = Vector3(rng.randf_range(1.0, 5.0), 2.2, rng.randf_range(1.0, 5.0))
				if rng.randf() < 0.5: sz = Vector3(sz.z, 2.2, sz.x)
				B.box(black, Vector3(bx, 1.1, bz), sz)
				var em = _neon(edge_cols[(k + qx + 2 * qz + 4) % 4], 4.0)
				B.box(em, Vector3(bx, 2.22, bz), Vector3(sz.x + 0.04, 0.05, sz.z + 0.04), false)
				B.box(em, Vector3(bx, 0.1, bz), Vector3(sz.x + 0.04, 0.05, sz.z + 0.04), false)
	# blacklight fill
	for k in 4:
		for lz in [0.0, 20.0]: _light(Vector3(-48 - k * 10, 6.5, lz), [Color(0.4, 0.2, 1.0), Color(1.0, 0.15, 0.7), Color(0.1, 0.9, 1.0), Color(0.4, 0.2, 1.0)][k], 1.3, 13.0)
	NODES.merge({"lz_e": Vector3(-44, 0, 6), "lz": Vector3(-62, 0, 6), "lz_n": Vector3(-62, 0, 26), "lz_s": Vector3(-62, 0, -4), "lz_w": Vector3(-80, 0, 6)})
	E.append_array([["arcade", "lz_e"], ["lz_e", "lz"], ["lz", "lz_n"], ["lz", "lz_s"], ["lz", "lz_w"]])
	# ---------------------------------------------------- more life everywhere: party tables, balloons, posters
	# balloon bunches with strings
	var bal = SphereMesh.new(); bal.radius = 0.28; bal.height = 0.66; bal.radial_segments = 10; bal.rings = 6
	var bmm = MultiMesh.new(); bmm.transform_format = MultiMesh.TRANSFORM_3D; bmm.use_colors = true; bmm.mesh = bal
	var spots = [Vector3(-18, 0, -9), Vector3(18, 0, -9), Vector3(-14, 0, 20), Vector3(14, 0, 20), Vector3(24, 0, 12), Vector3(38, 0, -6), Vector3(-8, 0, -28), Vector3(8, 0, -28), Vector3(-14, 0, 42), Vector3(14, 0, 42), Vector3(42, 0, 26), Vector3(42, 0, -26)]
	bmm.instance_count = spots.size() * 6
	var string_m = _flat(Color(0.9, 0.9, 0.9), 0.8)
	for i in spots.size():
		for j in 6:
			var bp = spots[i] + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(2.4, 3.1), rng.randf_range(-0.4, 0.4))
			bmm.set_instance_transform(i * 6 + j, Transform3D(Basis(), bp))
			bmm.set_instance_color(i * 6 + j, [Color(1, 0.1, 0.5), Color(0.1, 0.7, 1), Color(1, 0.85, 0.1), Color(0.6, 0.2, 1), Color(0.2, 1, 0.4), Color(1, 0.4, 0.1)][j])
			B.cyl(string_m, spots[i] + Vector3(0, 0.0, 0), bp - Vector3(0, 0.3, 0), 0.006, 3, false)
	var balm = StandardMaterial3D.new(); balm.vertex_color_use_as_albedo = true; balm.roughness = 0.15; balm.metallic = 0.2; balm.clearcoat_enabled = true
	var bmi = MultiMeshInstance3D.new(); bmi.multimesh = bmm; bmi.material_override = balm; root.add_child(bmi)
	# posters of the stars
	for pp in [[Vector3(-21.8, 3.0, -4), PI / 2, "f_g_stare", "GLENN"], [Vector3(21.8, 3.0, 12), -PI / 2, "f_l_2", "LAITH-BOT"], [Vector3(-9.85, 2.4, -16), PI / 2, "f_g_stare", "MEET GLENN!"], [Vector3(39.8, 2.6, 8), -PI / 2, "f_l_2", "PARTY WITH LAITH"], [Vector3(91.8, 3.0, 20), -PI / 2, "f_g_stare", "FASTEST GATOR"]]:
		var q = MeshInstance3D.new(); var qm = QuadMesh.new(); qm.size = Vector2(1.8, 2.4); q.mesh = qm
		var fm = StandardMaterial3D.new(); fm.albedo_texture = load("res://assets/%s.png" % pp[2]); fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; fm.emission_enabled = true; fm.emission = Color(0.25, 0.2, 0.3); q.material_override = fm
		q.position = pp[0]; q.rotation.y = pp[1]; root.add_child(q)
		var frame = MeshInstance3D.new(); var fqm = QuadMesh.new(); fqm.size = Vector2(2.1, 3.1); frame.mesh = fqm; frame.material_override = _neon(Color(1.0, 0.2, 0.7), 2.0)
		frame.position = pp[0] - Vector3(sin(pp[1]), 0, cos(pp[1])) * 0.01 + Vector3(0, -0.2, 0); frame.rotation.y = pp[1]; root.add_child(frame)
		_label(pp[3], pp[0] + Vector3(0, -1.45, 0) + Vector3(sin(pp[1]), 0, cos(pp[1])) * 0.02, pp[1], Color(2.0, 1.8, 0.6), 110, 0.01)
	# confetti on the floors
	var conf = QuadMesh.new(); conf.size = Vector2(0.05, 0.05)
	var cmm = MultiMesh.new(); cmm.transform_format = MultiMesh.TRANSFORM_3D; cmm.use_colors = true; cmm.mesh = conf; cmm.instance_count = 3000
	for i in 3000:
		var cp = Vector3(rng.randf_range(-21, 39), 0.012, rng.randf_range(-12, 38))
		cmm.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, -PI / 2).rotated(Vector3.UP, rng.randf() * TAU), cp))
		cmm.set_instance_color(i, [Color(1, 0.2, 0.6), Color(0.2, 0.8, 1), Color(1, 0.9, 0.2), Color(0.5, 1, 0.3)][i % 4])
	var cfm = StandardMaterial3D.new(); cfm.vertex_color_use_as_albedo = true; cfm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cmi = MultiMeshInstance3D.new(); cmi.multimesh = cmm; cmi.material_override = cfm; cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(cmi)
	return E

func _build() -> void:
	built = true
	root = Node3D.new(); root.position = PZ; add_child(root)
	var B = Kit.Builder.new(root)
	var noise = Kit.noise_tex
	# --- materials
	var checker = _shader_mat("shader_type spatial; uniform sampler2D n : hint_normal, repeat_enable; uniform sampler2D nz : repeat_enable; varying vec3 wp; void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; } void fragment(){ vec2 c = floor(wp.xz / 1.2); float k = mod(c.x + c.y, 2.0); float d = texture(nz, wp.xz * 0.07).r; vec2 f = fract(wp.xz / 1.2); float grout = step(0.97, max(f.x, f.y)); ALBEDO = mix(vec3(0.03, 0.025, 0.04), vec3(0.86, 0.84, 0.8), k) * (0.85 + 0.25 * d) * (1.0 - grout * 0.6); ROUGHNESS = 0.06 + 0.25 * d + grout * 0.6; SPECULAR = 0.7; CLEARCOAT = 1.0; NORMAL_MAP = texture(n, wp.xz * 0.4).rgb; NORMAL_MAP_DEPTH = 0.15; }", {"n": Kit.tex("res://tex/pbr/Tiles141/normal.jpg"), "nz": noise})
	var carpet = _shader_mat("shader_type spatial; uniform sampler2D a : source_color, repeat_enable; uniform sampler2D nz : repeat_enable; varying vec3 wp; float h(vec2 p){ return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); } void fragment(){ vec3 base = texture(a, wp.xz * 0.5).rgb * vec3(0.18, 0.08, 0.28); vec2 c = floor(wp.xz * 1.3); vec2 f = fract(wp.xz * 1.3) - 0.5; float r = h(c); float shape = r < 0.12 ? step(length(f), 0.18) : (r < 0.2 ? step(abs(f.x + f.y), 0.06) * step(abs(f.x - f.y), 0.4) : 0.0); vec3 col = r < 0.05 ? vec3(1.0, 0.2, 0.8) : (r < 0.1 ? vec3(0.1, 0.9, 1.0) : (r < 0.15 ? vec3(1.0, 0.9, 0.1) : vec3(0.2, 1.0, 0.3))); ALBEDO = mix(base, col * 0.6, shape); EMISSION = col * shape * 0.9; ROUGHNESS = 0.95; } void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; }", {"a": Kit.tex("res://tex/pbr/Carpet016/albedo.jpg"), "nz": noise})
	var plaster = func(c: Color): return Kit.pbr("PaintedPlaster017", c, 0.35)
	var w_atr = plaster.call(Color(0.32, 0.18, 0.42)); var w_lob = plaster.call(Color(0.85, 0.72, 0.55)); var w_arc = plaster.call(Color(0.12, 0.06, 0.18)); var w_din = plaster.call(Color(0.95, 0.55, 0.3))
	var w_kit = Kit.pbr("Tiles141", Color(0.9, 0.92, 0.92), 0.5); var w_par = Kit.pbr("Concrete046", Color(0.45, 0.45, 0.47), 0.3); var w_off = Kit.pbr("Wallpaper002A", Color(0.6, 0.62, 0.55), 0.6)
	var c_dark = _flat(Color(0.04, 0.035, 0.05), 0.8); var c_tile = Kit.pbr("OfficeCeiling003", Color(0.7, 0.7, 0.72), 0.4)
	var f_marble = Kit.pbr("Marble012", Color(0.9, 0.88, 0.85), 0.25, 0.3, true, {"clearcoat": 0.8}); var f_kit = Kit.pbr("Tiles141", Color(0.75, 0.78, 0.78), 0.6); var f_conc = Kit.pbr("Concrete049", Color(0.5, 0.5, 0.5), 0.3)
	var f_wood = Kit.pbr("WoodFloor051", Color(0.6, 0.45, 0.35), 0.4); var f_off = Kit.pbr("Carpet012", Color(0.35, 0.33, 0.3), 0.5)
	# --- rooms (z = north)
	_room(B, -10, -30, 10, -14, 7.0, f_marble, w_lob, c_tile, {"s": [[-3, 3]], "w": [[-21, -19]], "n": [[-6, 6]]}, 4.0, Color(1, 0.3, 0.75))
	_room(B, -22, -14, 22, 22, 14.0, checker, w_atr, c_dark, {"s": [[-6, 6]], "w": [[2, 8]], "e": [[0, 6]], "n": [[-10, 10]]}, 5.0, Color(0.2, 0.75, 1.0))
	_room(B, -16, 22, 16, 40, 10.0, f_wood, w_atr, c_dark, {"s": [[-10, 10]], "e": [[34, 38]], "n": [[12.5, 15.5]]}, 5.0)
	_room(B, -40, -8, -22, 22, 6.0, carpet, w_arc, c_dark, {"e": [[2, 8]], "s": [[-31.5, -28.5]], "w": [[4, 8]]}, 3.2, Color(0.7, 0.2, 1.0))
	_room(B, 22, -8, 40, 14, 6.0, checker, w_din, c_tile, {"w": [[0, 6]], "n": [[28, 32]], "e": [[-2, 3]]}, 3.2, Color(1, 0.5, 0.1))
	_room(B, 22, 14, 40, 30, 5.0, f_kit, w_kit, c_tile, {"s": [[28, 32]], "n": [[34, 38]]}, 3.0)
	_room(B, 16, 30, 40, 48, 6.0, f_conc, w_par, c_dark, {"w": [[34, 38]], "s": [[34, 38]]}, 3.0)
	_room(B, -33, -14, -27, -8, 3.5, f_off, w_off, c_tile, {"n": [[-31.5, -28.5]], "s": [[-31.5, -28.5]]}, 3.0)
	_room(B, -36, -26, -24, -14, 3.5, f_off, w_off, c_tile, {"n": [[-31.5, -28.5]], "e": [[-21, -19]]}, 3.0)
	_room(B, -24, -22, -10, -18, 3.5, f_marble, w_lob, c_tile, {"w": [[-21, -19]], "e": [[-21, -19]]}, 3.0, Color(1, 0.2, 0.6))
	# --- lobby: exit doors, ticket booth, posters
	exit_door = MeshInstance3D.new(); var edm = BoxMesh.new(); edm.size = Vector3(6, 4, 0.2); exit_door.mesh = edm; exit_door.material_override = _flat(Color(0.35, 0.38, 0.42, 1), 0.2, 0.8); exit_door.position = Vector3(0, 2, -29.8); root.add_child(exit_door)
	var exit_col = StaticBody3D.new(); var ecs = CollisionShape3D.new(); var ebs = BoxShape3D.new(); ebs.size = Vector3(6, 4, 0.3); ecs.shape = ebs; exit_col.add_child(ecs); exit_door.add_child(exit_col)
	_label("EXIT", Vector3(0, 4.6, -29.6), 0.0, Color(2.0, 0.2, 0.2), 120, 0.012)
	B.box(_flat(Color(0.5, 0.08, 0.12), 0.4), Vector3(6, 0.6, -20), Vector3(3.2, 1.2, 1.6)); B.box(_flat(Color(0.9, 0.85, 0.7), 0.3), Vector3(6, 1.25, -20), Vector3(3.4, 0.08, 1.8), false)
	_label("TICKETS", Vector3(6, 2.4, -20.9), PI, Color(2.0, 1.6, 0.4), 72, 0.01)
	for i in 4: B.box(_flat(Color(0.4, 0.4, 0.42), 0.25, 0.9), Vector3(-6 + i * 1.6, 0.5, -24), Vector3(0.12, 1.0, 1.2))
	_label("WELCOME TO GLENN'S\nMEGA PIZZAPLEX", Vector3(-9.8, 4.5, -22), PI / 2, Color(1.8, 0.6, 1.6), 110, 0.012)
	_light(Vector3(0, 6, -22), Color(1, 0.72, 0.45), 2.2, 16.0, true); _light(Vector3(-6, 5, -16), Color(1, 0.15, 0.6), 1.6, 12.0); _light(Vector3(6, 5, -27), Color(0.1, 0.6, 1.0), 1.4, 12.0)
	# --- atrium: neon rings, pillars, statue of Glenn, fountain, balcony ledge
	for k in 3:
		var ring = MeshInstance3D.new(); var tm = TorusMesh.new(); tm.inner_radius = 8.0 + k * 3.5; tm.outer_radius = 8.25 + k * 3.5; tm.rings = 64; ring.mesh = tm
		ring.material_override = _neon([Color(1, 0.15, 0.7), Color(0.15, 0.7, 1.0), Color(1, 0.75, 0.15)][k], 8.0); ring.position = Vector3(0, 12.5 - k * 0.6, 4); root.add_child(ring)
	for p in [Vector3(-14, 0, -6), Vector3(14, 0, -6), Vector3(-14, 0, 14), Vector3(14, 0, 14)]:
		B.cyl(_flat(Color(0.85, 0.82, 0.78), 0.25, 0.1), p, p + Vector3(0, 14, 0), 0.9, 16, true)
		B.box(_neon(Color(1, 0.2, 0.75), 5.0), p + Vector3(0, 4.5, 0), Vector3(2.0, 0.12, 2.0), false)
	B.box(_flat(Color(0.2, 0.12, 0.25), 0.4), Vector3(0, 0.5, 4), Vector3(7, 1.0, 7))
	B.quad(Kit.water(Color(0.05, 0.15, 0.3), Color(0.2, 0.5, 0.8), 0.15, 3.0), Vector3(-6, 0.25, 10), Vector3(6, 0.25, 10), Vector3(6, 0.25, -2), Vector3(-6, 0.25, -2))
	for s in [[Vector3(0, 0.4, 10), Vector3(12.4, 0.8, 0.4)], [Vector3(0, 0.4, -2), Vector3(12.4, 0.8, 0.4)], [Vector3(-6, 0.4, 4), Vector3(0.4, 0.8, 12)], [Vector3(6, 0.4, 4), Vector3(0.4, 0.8, 12)]]: B.box(_flat(Color(0.8, 0.78, 0.75), 0.3), s[0], s[1])
	statue = Anim.new(); root.add_child(statue); statue.setup("glenn", 2.3); statue.position = Vector3(0, 1.0, 4); statue.yaw = PI; statue.tick(0.0, null); statue.set_process(false); statue.set_eyes(6.0)
	statue.J.shR.rotation = Vector3(-2.6, 0, 0.3); statue.J.shL.rotation = Vector3(0, 0, -0.5)
	for p in [Vector3(-3.5, 0.3, 4), Vector3(3.5, 0.3, 4)]: _spot(p + Vector3(0, 0.4, -4), Vector3(0, 5, 4), Color(1, 0.6, 0.9), 12.0, 25.0, 20.0, false)
	B.box(_flat(Color(0.18, 0.1, 0.22), 0.5), Vector3(0, 7.0, -13.0), Vector3(44, 0.4, 2.0), false)   # balcony ledges
	B.box(_neon(Color(0.2, 0.8, 1.0), 4.0), Vector3(0, 6.75, -12.0), Vector3(44, 0.08, 0.08), false)
	_label("GLENN'S MEGA PIZZAPLEX", Vector3(0, 10.5, 21.6), PI, Color(2.6, 0.6, 1.9), 220, 0.018)
	_label("★ GLENN ★", Vector3(0, 0.75, 0.45), PI, Color(1.8, 1.5, 0.5), 64, 0.01)
	for p in [Vector3(-10, 9, 4), Vector3(10, 9, 4), Vector3(0, 9, -8), Vector3(0, 9, 16)]: _light(p, [Color(1, 0.3, 0.8), Color(0.3, 0.6, 1), Color(0.9, 0.5, 1), Color(1, 0.6, 0.3)][room_lights.size() % 4], 2.4, 22.0)
	strobe = room_lights.slice(room_lights.size() - 4).map(func(x): return x[0])
	# --- show stage
	B.box(_flat(Color(0.1, 0.05, 0.12), 0.5), Vector3(0, 0.6, 34), Vector3(24, 1.2, 12))
	var curtain = Kit.pbr("Fabric026", Color(0.55, 0.03, 0.06), 0.5)
	for i in 12:
		var x = -12 + i * 2.0 + 1.0
		B.box(curtain, Vector3(x, 5.6, 39.4), Vector3(2.05, 9.0, 0.3 + (i % 2) * 0.3), false)
	for sd in [-1, 1]: B.box(curtain, Vector3(sd * 11.5, 5.6, 28.4), Vector3(1.8, 9, 0.5), false)
	B.box(_flat(Color(0.12, 0.12, 0.13), 0.4, 0.8), Vector3(0, 8.8, 28.5), Vector3(24, 0.3, 0.3), false)
	for i in 5:
		var x = -8 + i * 4.0; B.box(_flat(Color(0.05, 0.05, 0.05)), Vector3(x, 8.5, 28.5), Vector3(0.4, 0.5, 0.4), false)
		_spot(Vector3(x, 8.3, 28.5), Vector3(x * 0.3, 1.2, 34), [Color(1, 0.3, 0.6), Color(0.3, 0.7, 1), Color(1, 0.9, 0.5), Color(0.6, 0.3, 1), Color(1, 0.5, 0.2)][i], 10.0, 22.0, 18.0, i == 2)
	for sd in [-1, 1]: B.box(_flat(Color(0.05, 0.05, 0.06), 0.5), Vector3(sd * 9.5, 2.2, 31), Vector3(1.6, 2.0, 1.2)); B.box(_flat(Color(0.2, 0.2, 0.22), 0.3), Vector3(sd * 9.5, 2.3, 30.38), Vector3(1.2, 1.2, 0.02), false)
	_light(Vector3(0, 7, 31), Color(1, 0.65, 0.85), 1.6, 16.0)
	_label("LIVE TONIGHT: GLENN & THE PHONK BAND", Vector3(0, 9.4, 28.3), PI, Color(1.6, 1.4, 0.4), 90, 0.012)
	# --- arcade
	var cols = [Color(0.2, 1, 0.5), Color(1, 0.3, 0.8), Color(0.3, 0.7, 1), Color(1, 0.85, 0.2)]
	for i in 7:
		for side in [-1, 1]:
			var p = Vector3(-31 + side * 3.0, 0, -4 + i * 3.2)
			var yaw_ = PI / 2 if side < 0 else -PI / 2
			B.box(_flat(Color(0.05, 0.05, 0.07), 0.4), p + Vector3(0, 0.95, 0), Vector3(1.0, 1.9, 1.0))
			B.box(_neon(cols[(i + side + 4) % 4], 3.0), p + Vector3(-side * 0.51, 1.35, 0), Vector3(0.02, 0.62, 0.72), false)
			B.box(_neon(cols[(i + 2) % 4], 2.0), p + Vector3(0, 1.98, 0), Vector3(1.0, 0.12, 1.0), false)
	B.box(_flat(Color(0.7, 0.85, 0.95, 1), 0.05), Vector3(-38, 1.0, -5), Vector3(1.6, 2.0, 1.6))   # claw machine
	B.box(_flat(Color(0.5, 0.06, 0.6), 0.4), Vector3(-36, 0.6, 19.5), Vector3(7, 1.2, 1.0))           # prize counter
	_label("PRIZE CORNER", Vector3(-36, 3.2, 20.5), PI, Color(1.8, 1.6, 0.4), 90, 0.012)
	for i in 10: B.box(_flat(cols[i % 4], 0.8), Vector3(-39 + i * 0.7, 1.45, 19.5), Vector3(0.4, 0.5, 0.4), false)
	_label("ARCADE", Vector3(-21.7, 4.4, 5), PI / 2, Color(0.4, 1.8, 1.0), 120, 0.009)
	for p in [Vector3(-31, 5.4, 0), Vector3(-31, 5.4, 14)]: _light(p, Color(0.45, 0.15, 1.0), 1.8, 14.0)
	_light(Vector3(-36, 2.5, 8), Color(0.0, 0.9, 1.0), 1.2, 10.0); _light(Vector3(-26, 2.5, 16), Color(1.0, 0.1, 0.6), 1.2, 10.0)
	# --- dining
	for i in 3:
		for j in 3:
			var p = Vector3(26 + i * 5.0, 0, -4 + j * 6.0)
			B.box(_flat(Color(0.95, 0.95, 0.95), 0.3), p + Vector3(0, 0.78, 0), Vector3(3.2, 0.08, 1.4)); B.box(_flat(Color(0.3, 0.3, 0.33), 0.4, 0.6), p + Vector3(0, 0.39, 0), Vector3(0.2, 0.78, 0.2), false)
			for k in 3:
				var hat = MeshInstance3D.new(); var cm = CylinderMesh.new(); cm.top_radius = 0.0; cm.bottom_radius = 0.09; cm.height = 0.25; hat.mesh = cm; hat.material_override = _flat(cols[(i + j + k) % 4], 0.5); hat.position = p + Vector3(-1 + k, 0.95, 0.3); root.add_child(hat)
			var bp = p + Vector3(0.8, 2.6 + randf() * 0.4, 0)
			var bal = MeshInstance3D.new(); var sm = SphereMesh.new(); sm.radius = 0.3; sm.height = 0.7; bal.mesh = sm; bal.material_override = Kit.flat(cols[(i * 3 + j) % 4], 0.2); bal.position = bp; root.add_child(bal)
			B.cyl(_flat(Color(0.9, 0.9, 0.9)), p + Vector3(0.8, 0.82, 0), bp, 0.005, 3)
	_label("PARTY ROOM", Vector3(21.7, 4.2, 3), -PI / 2, Color(1.8, 0.9, 0.3), 110, 0.009)
	for p in [Vector3(31, 5.4, -2), Vector3(31, 5.4, 9)]: _light(p, Color(1, 0.55, 0.25), 1.6, 14.0)
	_light(Vector3(38, 3, 2), Color(1, 0.2, 0.5), 1.0, 10.0)
	# --- kitchen
	for z in [17.5, 26.5]:
		B.box(_flat(Color(0.7, 0.72, 0.74), 0.25, 0.9), Vector3(31, 0.47, z), Vector3(12, 0.94, 1.2))
	for i in 3: B.box(_flat(Color(0.15, 0.15, 0.16), 0.4, 0.7), Vector3(25 + i * 2.4, 0.8, 29.2), Vector3(2.0, 1.6, 1.2)); B.box(_neon(Color(1, 0.4, 0.1), 2.0), Vector3(25 + i * 2.4, 0.8, 28.58), Vector3(1.2, 0.4, 0.02), false)
	for p in [Vector3(28, 4.8, 22), Vector3(35, 4.8, 22)]: B.prop("mounted_fluorescent_lights", p, 0.0, 1.0); _light(p - Vector3(0, 0.4, 0), Color(0.75, 1, 0.85), 1.5, 10.0)
	B.prop("WetFloorSign_01", Vector3(31, 0, 21), 0.6, 1.0)
	# --- parts & service: shelves of spare heads, slumped decommissioned bots
	for i in 4:
		var p = Vector3(20 + i * 5.0, 0, 46.8)
		B.prop("steel_frame_shelves_01", p, PI, 1.0, Vector3(2, 2, 0.6))
		for k in 3: B.box(_flat(Color(0.4, 0.4, 0.42), 0.35, 0.9), p + Vector3(-0.6 + k * 0.6, 1.3, 0), Vector3(0.3, 0.3, 0.3), false)
	for spec in [["glenn", Vector3(38.5, 0, 33), -PI / 2], ["gator", Vector3(19, 0, 44), PI * 0.75]]:
		var d = Anim.new(); root.add_child(d); d.setup(spec[0], 1.0, true); d.position = spec[1]; d.yaw = spec[2]; d.tick(0.0, null); d.set_process(false)
		d.J.hips.position.y = 0.45; d.J.thL.rotation.x = -1.4; d.J.thR.rotation.x = -1.4; d.J.knL.rotation.x = 1.4; d.J.knR.rotation.x = 1.4; d.J.head.rotation = Vector3(0.6, 0.3, 0.4); d.J.shL.rotation.x = 0.1; d.set_eyes(0.0)
	for p in [Vector3(22, 0, 34), Vector3(34, 0, 44)]: B.prop("wooden_crate_01", p, randf() * TAU, 1.2, Vector3(1.0, 1.0, 1.0))
	B.prop("Barrel_01", Vector3(37, 0, 46), 0.0, 1.0, Vector3(0.7, 1.0, 0.7))
	for p in [Vector3(22, 5.6, 39), Vector3(34, 5.6, 39)]: B.prop("caged_hanging_light", p, 0.0, 1.0); _light(p - Vector3(0, 0.6, 0), Color(1, 0.6, 0.2), 1.4, 12.0, true)
	_label("PARTS & SERVICE\nSTAFF ONLY", Vector3(15.7, 3.6, 36), -PI / 2, Color(1.8, 0.3, 0.2), 64, 0.007)
	# --- security office
	B.box(_flat(Color(0.25, 0.25, 0.27), 0.5, 0.4), Vector3(-30, 0.45, -24.2), Vector3(4.0, 0.9, 1.2))
	for i in 3: B.box(_neon(Color(0.2, 0.8, 1.0), 1.5), Vector3(-31.2 + i * 1.2, 1.25, -24.4), Vector3(0.9, 0.55, 0.06), false)
	B.prop("plastic_monobloc_chair_01", Vector3(-30, 0, -22.8), PI, 1.0)
	B.prop("wall_clock", Vector3(-35.8, 2.4, -20), PI / 2, 1.0)
	_label("CELEBRATE!\n— GLENN", Vector3(-30, 2.2, -25.8), 0.0, Color(1.6, 1.2, 0.3), 64, 0.008)
	office_light = _light(Vector3(-30, 3.1, -20), Color(1, 0.85, 0.6), 1.6, 8.0, true); _light(Vector3(-30, 1.3, -23.8), Color(0.3, 0.8, 1.0), 0.8, 4.0)
	for i in 2:
		var dn = MeshInstance3D.new(); var dm = BoxMesh.new(); dm.size = Vector3(3.2, 3.0, 0.2) if i == 0 else Vector3(0.2, 3.0, 2.2); dn.mesh = dm
		dn.material_override = _flat(Color(0.32, 0.33, 0.35), 0.4, 0.85); dn.position = Vector3(-30, 4.6, -14.2) if i == 0 else Vector3(-24.2, 4.6, -20); root.add_child(dn); door_nodes.append(dn)
		var dl = SpotLight3D.new(); root.add_child(dl); dl.position = Vector3(-30, 3.2, -15.5) if i == 0 else Vector3(-25.5, 3.2, -20)
		dl.look_at(root.global_position + (Vector3(-30, 0, -11.5) if i == 0 else Vector3(-21.5, 0, -20))); dl.spot_range = 7.0; dl.spot_angle = 45.0; dl.light_energy = 0.0; dl.light_color = Color(1, 0.95, 0.8); door_lights.append(dl)
	_light(Vector3(-17, 3.1, -20), Color(0.8, 0.5, 1.0), 0.9, 8.0)
	_light(Vector3(-30, 3.1, -11), Color(0.8, 0.5, 1.0), 0.7, 6.0)
	B.commit()
	# --- security cameras on walls
	for p in [Vector3(0, 9.5, 23), Vector3(20, 12, -12), Vector3(-23, 5, -6), Vector3(39, 5, -7), Vector3(39, 4.4, 15), Vector3(39, 5, 47), Vector3(-27.5, 3.2, -8.5), Vector3(-11, 3.2, -18.5)]:
		var sc = Kit.scene("security_camera_01")
		if sc: var cn = sc.instantiate(); cn.position = p; cn.scale = Vector3.ONE * 1.2; root.add_child(cn)
	# --- lockers (hide spots): [pos, facing yaw]
	for spec in [[Vector3(-15, 0, -18.55), PI], [Vector3(-39.55, 0, 0), PI / 2], [Vector3(-39.55, 0, 6), PI / 2], [Vector3(39.55, 0, 8), -PI / 2], [Vector3(26, 0, 29.55), PI], [Vector3(39.55, 0, 40), -PI / 2],
		[Vector3(-9.55, 0, -27), PI / 2], [Vector3(-15.55, 0, 25), PI / 2], [Vector3(-21.55, 0, -10), PI / 2], [Vector3(21.55, 0, 16), -PI / 2], [Vector3(-35.55, 0, -16), PI / 2]]:
		_locker(spec[0], spec[1])
	# --- navigation graph
	NODES = {"lobby": Vector3(0, 0, -24), "lobby_w": Vector3(-8, 0, -20), "hall": Vector3(-17, 0, -20), "door_e": Vector3(-22.4, 0, -20), "office": Vector3(-30, 0, -20), "door_n": Vector3(-30, 0, -12.6),
		"corr": Vector3(-30, 0, -10), "arcade_s": Vector3(-30, 0, -5), "arcade": Vector3(-31, 0, 8), "arcade_n": Vector3(-31, 0, 18), "arcade_e": Vector3(-24, 0, 5), "atr_w": Vector3(-18, 0, 5), "atrium": Vector3(-9, 0, 4),
		"atr_s": Vector3(0, 0, -11), "atr_e": Vector3(18, 0, 3), "atr_c": Vector3(9, 0, 4), "dining_w": Vector3(25, 0, 3), "dining": Vector3(31, 0, 2), "dining_n": Vector3(30, 0, 12), "kitchen": Vector3(31, 0, 22),
		"kitchen_n": Vector3(36, 0, 28), "parts": Vector3(28, 0, 39), "parts_w": Vector3(18, 0, 36), "stage_e": Vector3(13, 0, 36), "stage": Vector3(0, 0, 26), "atr_n": Vector3(0, 0, 19)}
	var E = [["lobby", "lobby_w"], ["lobby_w", "hall"], ["hall", "door_e"], ["door_e", "office"], ["office", "door_n"], ["door_n", "corr"], ["corr", "arcade_s"], ["arcade_s", "arcade"], ["arcade", "arcade_n"], ["arcade", "arcade_e"],
		["arcade_e", "atr_w"], ["atr_w", "atrium"], ["atrium", "atr_s"], ["atr_s", "lobby"], ["atrium", "atr_n"], ["atr_c", "atr_n"], ["atr_c", "atr_s"], ["atr_c", "atr_e"], ["atr_e", "dining_w"], ["dining_w", "dining"], ["dining", "dining_n"],
		["dining_n", "kitchen"], ["kitchen", "kitchen_n"], ["kitchen_n", "parts"], ["parts", "parts_w"], ["parts_w", "stage_e"], ["stage_e", "stage"], ["stage", "atr_n"]]
	E.append_array(_wings(B, {"checker": checker, "carpet": carpet, "w_atr": w_atr, "c_dark": c_dark, "f_conc": f_conc, "f_wood": f_wood, "plaster": plaster}))
	B.commit()
	graph = AStar3D.new(); var ids = {}
	for k in NODES: ids[k] = ids.size(); graph.add_point(ids[k], NODES[k])
	for e in E: graph.connect_points(ids[e[0]], ids[e[1]])
	set_meta("ids", ids)
	CAMS = [["CAM 01  SHOW STAGE", Vector3(0, 8.5, 23), "stage"], ["CAM 02  ATRIUM", Vector3(19, 11, -11), "atrium"], ["CAM 03  ARCADE", Vector3(-24, 4.6, -6), "arcade"], ["CAM 04  PARTY ROOM", Vector3(38, 4.6, -6), "dining"],
		["CAM 05  KITCHEN", Vector3(38, 4.0, 15), "kitchen"], ["CAM 06  PARTS & SERVICE", Vector3(38, 4.6, 46), "parts"], ["CAM 07  NORTH CORRIDOR", Vector3(-28, 3.0, -8.6), "corr"], ["CAM 08  WEST HALL", Vector3(-11, 3.0, -18.6), "hall"]]
	CAMS.append_array([["CAM 09  GATOR RACEWAY", Vector3(90, 11, -28), "race_c"], ["CAM 10  SUNNYSIDE DAYCARE", Vector3(14, 9.5, 66), "day"], ["CAM 11  LASER TAG", Vector3(-42, 7, 28), "lz"]])
	# --- environment: crazy neon + volumetrics
	env = Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.45, 0.42, 0.6); env.ambient_light_energy = 0.3; env.ambient_light_sky_contribution = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.1
	env.glow_enabled = true; env.glow_intensity = 0.8; env.glow_bloom = 0.08; env.glow_hdr_threshold = 1.0; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(2, 1.0); env.set_glow_level(4, 0.8); env.set_glow_level(6, 0.5)
	env.ssao_enabled = true; env.ssao_intensity = 2.5; env.ssil_enabled = g.E.quality >= 3; env.ssr_enabled = g.E.quality >= 2; env.ssr_max_steps = 48
	env.volumetric_fog_enabled = true; env.volumetric_fog_density = 0.006; env.volumetric_fog_albedo = Color(0.9, 0.9, 0.95); env.volumetric_fog_emission = Color(0.0, 0.0, 0.0); env.volumetric_fog_length = 48.0; env.volumetric_fog_anisotropy = 0.4
	env.adjustment_enabled = true; env.adjustment_contrast = 1.22; env.adjustment_saturation = 1.4
	chase_p = _player("chase", true, -80.0); chase_p.play()
	amb = _player("pz_amb", true, -8.0); heart = _player("heart", true, -80.0); mbox = _player("musicbox", true, -16.0); music = _player("radio_phonk", true, -6.0)
	flash = SpotLight3D.new(); flash.spot_angle = 26.0; flash.spot_range = 26.0; flash.light_energy = 0.0; flash.shadow_enabled = true; flash.light_color = Color(1, 0.95, 0.85); flash.spot_attenuation = 0.8; flash.light_volumetric_fog_energy = 2.0; add_child(flash)
	_build_ui()

func _player(n: String, loop: bool, vol: float) -> AudioStreamPlayer:
	var p = AudioStreamPlayer.new(); p.stream = g.au._stream(n, loop); p.volume_db = vol; add_child(p); return p

func _locker(p: Vector3, yaw_: float) -> void:
	var n = Node3D.new(); n.position = p; n.rotation.y = yaw_; root.add_child(n)
	var body = Kit.flat(Color(0.25, 0.35, 0.5), 0.35, 0.75)
	var mk = func(sz: Vector3, at: Vector3, m: Material):
		var mi = MeshInstance3D.new(); var bm = BoxMesh.new(); bm.size = sz; mi.mesh = bm; mi.material_override = m; mi.position = at; n.add_child(mi); return mi
	mk.call(Vector3(0.9, 2.1, 0.05), Vector3(0, 1.05, -0.3), body); mk.call(Vector3(0.05, 2.1, 0.6), Vector3(-0.45, 1.05, 0), body); mk.call(Vector3(0.05, 2.1, 0.6), Vector3(0.45, 1.05, 0), body); mk.call(Vector3(0.9, 0.05, 0.6), Vector3(0, 2.1, 0), body)
	var door = Node3D.new(); door.position = Vector3(-0.45, 0, 0.3); n.add_child(door)
	var dm = MeshInstance3D.new(); var bm = BoxMesh.new(); bm.size = Vector3(0.88, 2.06, 0.04); dm.mesh = bm; dm.material_override = body; dm.position = Vector3(0.44, 1.05, 0); door.add_child(dm)
	for i in 5: var s = MeshInstance3D.new(); var sb = BoxMesh.new(); sb.size = Vector3(0.5, 0.03, 0.01); s.mesh = sb; s.material_override = Kit.flat(Color(0.02, 0.02, 0.02)); s.position = Vector3(0.44, 1.55 + i * 0.07, 0.025); door.add_child(s)
	var sbd = StaticBody3D.new(); var cs = CollisionShape3D.new(); var bs = BoxShape3D.new(); bs.size = Vector3(0.95, 2.1, 0.65); cs.shape = bs; cs.position = Vector3(0, 1.05, 0); sbd.add_child(cs); n.add_child(sbd)
	lockers.append({"n": n, "door": door, "pos": p, "yaw": yaw_})

func _build_ui() -> void:
	ui = CanvasLayer.new(); ui.layer = 8; add_child(ui); ui.visible = false
	tablet = ColorRect.new(); tablet.set_anchors_preset(Control.PRESET_FULL_RECT); tablet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tablet.material = _canvas("shader_type canvas_item; uniform sampler2D s : hint_screen_texture, filter_linear; float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898,78.233)))*43758.5453); } void fragment(){ vec2 uv = SCREEN_UV; uv.x += sin(uv.y*300.0+TIME*20.0)*0.0015; vec3 c = texture(s, uv).rgb; float l = dot(c, vec3(0.3,0.59,0.11)); c = mix(c, vec3(l)*vec3(0.75,1.0,0.8), 0.55); c = mix(c, vec3(h(uv*vec2(640.0,360.0)+TIME)), 0.12); c *= 0.85 + 0.15*sin(uv.y*900.0); float v = smoothstep(0.9, 0.3, length(uv-0.5)); COLOR = vec4(c*mix(0.5,1.25,v), 1.0); }")
	tablet.visible = false; ui.add_child(tablet)
	slats = ColorRect.new(); slats.set_anchors_preset(Control.PRESET_FULL_RECT); slats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slats.material = _canvas("shader_type canvas_item; void fragment(){ float s = step(0.55, fract(UV.y * 9.0)); float side = smoothstep(0.18, 0.3, UV.x) * smoothstep(0.82, 0.7, UV.x); float a = max(1.0 - s * side, smoothstep(0.35, 0.75, length((UV - 0.5) * vec2(1.6, 1.0)))); COLOR = vec4(0.0, 0.0, 0.01, a); }")
	slats.visible = false; ui.add_child(slats)
	vign = ColorRect.new(); vign.set_anchors_preset(Control.PRESET_FULL_RECT); vign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vign.material = _canvas("shader_type canvas_item; uniform float danger = 0.0; uniform float t = 0.0; float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898,78.233)))*43758.5453); } void fragment(){ float v = smoothstep(0.35, 0.95, length(UV - 0.5) * 1.3); float gr = h(UV * vec2(800.0, 450.0) + t) * 0.06; float pulse = danger * (0.6 + 0.4 * sin(t * 9.0)); COLOR = vec4(mix(vec3(0.0), vec3(0.45, 0.0, 0.02), pulse), clamp(v * (0.6 + pulse * 0.25) + gr, 0.0, 1.0)); }")
	ui.add_child(vign)
	lbl_time = g.hud._label("12 AM", 34, Color(1, 1, 1)); lbl_time.anchor_left = 1; lbl_time.anchor_right = 1; lbl_time.offset_left = -360; lbl_time.offset_right = -30; lbl_time.offset_top = 24; lbl_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; ui.add_child(lbl_time)
	lbl_power = g.hud._label("", 20, Color(1, 1, 1)); lbl_power.position = Vector2(30, 0); lbl_power.anchor_top = 1; lbl_power.anchor_bottom = 1; lbl_power.offset_top = -110; ui.add_child(lbl_power)
	lbl_tasks = g.hud._label("", 19, Color(1, 0.95, 0.85)); lbl_tasks.position = Vector2(30, 28); ui.add_child(lbl_tasks)
	lbl_cam = g.hud._label("", 28, Color(1, 1, 1)); lbl_cam.position = Vector2(40, 30); ui.add_child(lbl_cam)
	lbl_prompt = g.hud._label("", 22, Color(1, 1, 1)); lbl_prompt.anchor_left = 0.5; lbl_prompt.anchor_right = 0.5; lbl_prompt.offset_left = -400; lbl_prompt.offset_right = 400; lbl_prompt.anchor_top = 0.5; lbl_prompt.anchor_bottom = 0.5; lbl_prompt.offset_top = 60; lbl_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ui.add_child(lbl_prompt)
	lbl_help = g.hud._label("", 16, Color(1, 1, 1, 0.75)); lbl_help.anchor_left = 0.5; lbl_help.anchor_right = 0.5; lbl_help.offset_left = -560; lbl_help.offset_right = 560; lbl_help.anchor_top = 1; lbl_help.anchor_bottom = 1; lbl_help.offset_top = -38; lbl_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ui.add_child(lbl_help)
	lbl_obj = g.hud._label("", 18, Color(1, 0.9, 0.4)); lbl_obj.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lbl_obj.size = Vector2(160, 30); ui.add_child(lbl_obj)
	boss_lbl = g.hud._label("LAITH-BOT  ·  PHONK OVERLORD", 26, Color(1, 0.3, 0.4)); boss_lbl.anchor_left = 0.5; boss_lbl.anchor_right = 0.5; boss_lbl.offset_left = -400; boss_lbl.offset_right = 400; boss_lbl.offset_top = 30; boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ui.add_child(boss_lbl)
	boss_bar = ProgressBar.new(); boss_bar.anchor_left = 0.5; boss_bar.anchor_right = 0.5; boss_bar.offset_left = -400; boss_bar.offset_right = 400; boss_bar.offset_top = 70; boss_bar.offset_bottom = 92; boss_bar.max_value = BOSS_MAX; boss_bar.show_percentage = false
	var fg = StyleBoxFlat.new(); fg.bg_color = Color(0.9, 0.1, 0.25); var bg = StyleBoxFlat.new(); bg.bg_color = Color(0, 0, 0, 0.6)
	boss_bar.add_theme_stylebox_override("fill", fg); boss_bar.add_theme_stylebox_override("background", bg); ui.add_child(boss_bar)
	boss_bar.visible = false; boss_lbl.visible = false

func _canvas(code: String) -> ShaderMaterial:
	var m = ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = code; return m

# ================================================================== ENTER / NIGHT SETUP
func enter() -> void:
	if not built:
		var t0 = Time.get_ticks_msec(); _build(); print("pz build ms ", Time.get_ticks_msec() - t0)
	night = clampi(int(g.save.get("pz_night", 1)), 1, 5)
	g.mode = "fnag"
	g.P.h.hide_model(true)
	g.cam.environment = env; g.E.enter_interior()
	g.au.set_radio(false); g.hud.visible = false; g.hud.prompt(""); g.hud.minimal = true
	ui.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	g.au.sfx("slam", null, 2.0)
	_menu()

func _menu() -> void:
	mode = "menu"; _clear_bots(); amb.play(); mbox.play(); heart.volume_db = -80.0; music.stop(); flash_on = false; flash.light_energy = 0.0; slats.visible = false; tablet.visible = false
	g.mode = "fnag"; g.P.h.hide_model(true); g.cam.environment = env; g.hud.minimal = true; boss_bar.visible = false; boss_lbl.visible = false
	for o in obots:
		if is_instance_valid(o.n): o.n.queue_free()
	obots.clear()
	g.body.process_mode = Node.PROCESS_MODE_DISABLED
	g.cam.global_position = PZ + Vector3(0, 3.0, -12); g.cam.look_at(PZ + Vector3(0, 4.5, 4)); g.cam.fov = 70
	var done = int(g.save.get("pz_max", 0))
	var lines = []
	for n in range(1, 6):
		var ok = n <= max(night, done + 1)
		lines.append(("[%d]  %s" % [n, NIGHTS[n].name]) if ok else "[%d]  ??????" % n)
	lbl_tasks.text = "GLENN'S MEGA PIZZAPLEX\n\n" + "\n".join(PackedStringArray(lines)) + "\n\nENTER = start Night %d   ·   ESC = leave" % night
	lbl_time.text = ""; lbl_power.text = ""; lbl_cam.text = ""; lbl_prompt.text = ""
	lbl_help.text = "WASD move · Shift sprint · C crouch · F flashlight · E interact / hide · Mouse look"

func _start_night(n: int) -> void:
	if statue: statue.visible = true
	night = n; t = 0.0; exit_open = false; breath = 100.0; exposed_t = 0.0; fuses_held = 0; battery = 100.0; stamina = 100.0; hidden_in = null; hold_t = 0.0; shadow_t = 35.0
	mbox.stop(); music.stop(); amb.play(); amb.volume_db = -8.0; tablet.visible = false; cam_up = false; slats.visible = false; lbl_cam.text = ""
	for tk in tasks:
		if is_instance_valid(tk.node): tk.node.queue_free()
	tasks.clear()
	exit_door.position.y = 2.0; exit_door.get_child(0).process_mode = Node.PROCESS_MODE_INHERIT
	_set_blackout(n == 4)
	_clear_bots()
	var spec = NIGHTS[n]
	if spec.tasks == "office": _start_office(); _phone(3); return
	if spec.tasks == "boss": _start_boss(); return
	match spec.tasks:
		"breakers3": for p in [Vector3(-39.6, 1.4, 18), Vector3(39.6, 1.4, 25), Vector3(24, 1.4, 47.6)]: _add_task("breaker", p)
		"tokens":
			for p in [Vector3(-36, 0.4, 12), Vector3(33, 0.4, 20), Vector3(0, 1.6, 36), Vector3(28, 0.4, -6), Vector3(-17, 0.4, -21)]: _add_task("token", p)
			for p in [Vector3(9.6, 1.4, -27), Vector3(39.6, 1.4, -6)]: _add_task("breaker", p)
		"fuses":
			for p in [Vector3(-38, 0.4, -6), Vector3(36, 0.4, 12), Vector3(-12, 1.6, 30), Vector3(-34, 0.4, -24)]: _add_task("fuse", p)
			_add_task("generator", Vector3(30, 0.0, 46.5))
	for k in spec.bots: _spawn_bot(k)
	var spots = {"glenn": [Vector3(0, 1.2, 34), PI], "laith": [Vector3(38.5, 0, 12), -PI / 2], "gator": [Vector3(-33, 0, 21), PI]}   # stage / party room / prize corner
	for k in spots:
		if k in spec.bots: continue
		var d = Anim.new(); root.add_child(d); d.setup(k, 1.05); d.position = spots[k][0]; d.yaw = spots[k][1]; d.set_eyes(1.2); decor.append(d)
	g.body.process_mode = Node.PROCESS_MODE_INHERIT   # must stay in the physics space or move_and_slide does nothing
	g.body.global_position = PZ + Vector3(0, 0.2, -26); g.body.velocity = Vector3.ZERO
	yaw = PI; pitch = 0.0
	mode = "roam"; boss_bar.visible = false; boss_lbl.visible = false; tablet.visible = false; slats.visible = false
	g.hud.visible = true; g.hud.center(spec.name, spec.sub, Color(1, 0.4, 0.9), 5.0, true)
	g.au.sfx("chime", null, -6.0, 0.7)
	_phone(n)

func _set_blackout(on: bool) -> void:
	for L in room_lights:
		var l: Light3D = L[0]
		if l == office_light: continue
		l.light_energy = L[1] * (0.0 if on else 1.0)
		if on and randf() < 0.25: l.light_energy = L[1] * 0.35; l.light_color = Color(1, 0.1, 0.08)
		elif not on: l.light_color = L[2]
	for nm in neon: nm[0].emission_energy_multiplier = nm[1] * (0.08 if on else 1.0)
	env.ambient_light_energy = 0.04 if on else 0.3

func _add_task(kind: String, p: Vector3) -> void:
	var n = Node3D.new(); n.position = p; root.add_child(n)
	match kind:
		"breaker":
			var b = MeshInstance3D.new(); var bm = BoxMesh.new(); bm.size = Vector3(0.7, 0.9, 0.7); b.mesh = bm; b.material_override = Kit.flat(Color(0.4, 0.42, 0.4), 0.4, 0.8); n.add_child(b)
			var lt = MeshInstance3D.new(); var sm = SphereMesh.new(); sm.radius = 0.06; sm.height = 0.12; lt.mesh = sm; var lm = StandardMaterial3D.new(); lm.albedo_color = Color(1, 0.1, 0.1); lm.emission_enabled = true; lm.emission = Color(1, 0.1, 0.1); lm.emission_energy_multiplier = 6.0; lt.material_override = lm; lt.position = Vector3(0, 0.3, 0.36); n.add_child(lt)
			var lever = MeshInstance3D.new(); var lb = BoxMesh.new(); lb.size = Vector3(0.08, 0.35, 0.08); lever.mesh = lb; lever.material_override = Kit.flat(Color(0.8, 0.1, 0.1), 0.4); lever.position = Vector3(0.15, 0.0, 0.4); n.add_child(lever)
			var ol = OmniLight3D.new(); ol.light_color = Color(1, 0.15, 0.1); ol.light_energy = 0.8; ol.omni_range = 3.0; ol.position = Vector3(0, 0.3, 0.7); n.add_child(ol)
			n.set_meta("lamp", lm); n.set_meta("lever", lever); n.set_meta("ol", ol)
		"token", "fuse":
			var mi = MeshInstance3D.new(); var cm = CylinderMesh.new(); cm.top_radius = 0.16 if kind == "token" else 0.06; cm.bottom_radius = cm.top_radius; cm.height = 0.04 if kind == "token" else 0.28; mi.mesh = cm
			var c = Color(1, 0.8, 0.1) if kind == "token" else Color(0.2, 0.8, 1.0)
			var m = StandardMaterial3D.new(); m.albedo_color = c; m.metallic = 0.8; m.roughness = 0.2; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = 2.0; mi.material_override = m
			if kind == "token": mi.rotation.x = PI / 2
			n.add_child(mi); var ol = OmniLight3D.new(); ol.light_color = c; ol.light_energy = 0.7; ol.omni_range = 2.5; n.add_child(ol)
		"generator":
			var b = MeshInstance3D.new(); var bm = BoxMesh.new(); bm.size = Vector3(2.2, 1.6, 1.2); b.mesh = bm; b.material_override = Kit.flat(Color(0.75, 0.6, 0.1), 0.5, 0.5); b.position.y = 0.8; n.add_child(b)
			var lb = Label3D.new(); lb.text = "GENERATOR\n0 / 4 FUSES"; lb.font_size = 48; lb.pixel_size = 0.008; lb.position = Vector3(0, 1.9, 0.62); lb.modulate = Color(1.6, 1.3, 0.3); lb.shaded = false; n.add_child(lb); n.set_meta("lbl", lb)
	tasks.append({"kind": kind, "pos": p, "done": false, "node": n})

func _spawn_bot(kind: String) -> void:
	var a = Anim.new(); root.add_child(a); a.setup(kind, 1.05, kind == "shadow")
	var start = {"glenn": "stage", "gator": "parts", "laith": "kitchen", "shadow": "atr_n"}[kind]
	a.position = NODES[start]; a.yaw = PI
	if kind == "shadow": a.visible = false
	bots.append({"n": a, "kind": kind, "state": "patrol", "path": [], "last": Vector3.ZERO, "lose": 0.0, "search": 0.0, "step": 0.0, "saw_hide": false, "lit": 0.0, "home": start})

func _clear_bots() -> void:
	for b in bots: b.n.queue_free()
	bots.clear()
	for d in decor: d.queue_free()
	decor.clear()

func leave(msg := "") -> void:
	mode = ""
	_clear_bots()
	for m in minions: m.n.queue_free()
	minions.clear()
	for p in projectiles: p.n.queue_free()
	projectiles.clear()
	for r in rings: r.n.queue_free()
	rings.clear()
	if boss: boss.queue_free(); boss = null
	if laser: laser.visible = false
	music.stop(); amb.stop(); mbox.stop(); heart.stop(); chase_p.volume_db = -80.0; ui.visible = false; flash.light_energy = 0.0
	g.cam.environment = null; g.E.exit_interior(); g.cam.fov = 62
	g.body.process_mode = Node.PROCESS_MODE_INHERIT
	g.body.global_position = entrance + Vector3(0, 0.5, 6); g.body.velocity = Vector3.ZERO
	g.P.h.hide_model(false); g.hud.visible = true; g.hud.minimal = false; g.mode = "play"
	if msg != "": g.hud.center("", msg, Color(1, 1, 1), 3.5)
	g.ai.populate(true)

# ================================================================== INPUT
func handle_input(ev: InputEvent) -> void:
	if mode == "menu":
		if ev is InputEventKey and ev.pressed and not ev.echo:
			var mx = max(night, int(g.save.get("pz_max", 0)) + 1)
			if ev.physical_keycode == KEY_ENTER or ev.physical_keycode == KEY_SPACE: _start_night(night)
			elif ev.physical_keycode == KEY_ESCAPE: leave()
			elif ev.physical_keycode >= KEY_1 and ev.physical_keycode <= KEY_5 and ev.physical_keycode - KEY_0 <= mx: _start_night(ev.physical_keycode - KEY_0)
		return
	if mode == "roam" or mode == "hide":
		if ev is InputEventMouseMotion:
			yaw -= ev.relative.x * g.sens; pitch = clampf(pitch - ev.relative.y * g.sens, -1.3, 1.3)
			if mode == "hide": yaw = clampf(yaw, hidden_in.yaw - 0.6, hidden_in.yaw + 0.6); pitch = clampf(pitch, -0.4, 0.3)
		if ev is InputEventKey and ev.pressed and not ev.echo:
			match ev.physical_keycode:
				KEY_F: flash_on = not flash_on and battery > 0.0; g.au.sfx("door", null, -14.0, 2.6)
				KEY_C, KEY_CTRL: crouch = not crouch
				KEY_E: _interact()
				KEY_ESCAPE: _menu()
		return
	if mode == "night":
		if ev is InputEventMouseMotion: cam_yaw = clampf(cam_yaw - ev.relative.x * 0.003, -0.5, 1.75)
		if ev is InputEventKey and ev.pressed and not ev.echo:
			match ev.physical_keycode:
				KEY_Q: _door(0)
				KEY_E: _door(1)
				KEY_SPACE, KEY_TAB: cam_up = not cam_up; g.au.sfx("ticks", null, -6.0)
				KEY_ESCAPE: _menu()
				_:
					var k = ev.physical_keycode - KEY_1
					if cam_up and k >= 0 and k < CAMS.size(): cam_i = k; g.au.sfx("static", null, -14.0)
		return
	if mode == "jumpscare" or mode == "won":
		if ev is InputEventKey and ev.pressed and not ev.echo:
			if ev.physical_keycode == KEY_R and mode == "jumpscare": g.hud.center("", "", Color.WHITE, 0.01); _start_night(night)
			elif ev.physical_keycode == KEY_ENTER and mode == "won" and night < 5: g.hud.center("", "", Color.WHITE, 0.01); _start_night(night + 1)
			elif ev.physical_keycode in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE]: g.hud.center("", "", Color.WHITE, 0.01); _menu()

func _door(i: int) -> void:
	if power <= 0.0: return
	doors[i] = not doors[i]; g.au.sfx("lclose" if doors[i] else "lopen", null, -2.0)

func _interact() -> void:
	var pp = g.body.global_position - PZ
	if mode == "hide":
		_unhide(); return
	for l in lockers:
		if Vector2(pp.x - l.pos.x, pp.z - l.pos.z).length() < 1.3: _hide(l); return
	for tk in tasks:
		if tk.done: continue
		if tk.kind == "generator" and Vector2(pp.x - tk.pos.x, pp.z - tk.pos.z).length() < 2.0 and fuses_held > 0:
			var have = int(tk.node.get_meta("fuses", 0)) + fuses_held; fuses_held = 0; tk.node.set_meta("fuses", have)
			tk.node.get_meta("lbl").text = "GENERATOR\n%d / 4 FUSES" % have; g.au.sfx("breaker", tk.pos + PZ, 0.0)
			if have >= 4: tk.done = true; _set_blackout(false); g.hud.center("POWER RESTORED", "The lights are back. Get to the lobby!", Color(0.4, 1, 0.6), 3.0); var gen = _player("generator", true, -10.0); gen.play()
			_check_done(); return

func _hide(l) -> void:
	mode = "hide"; hidden_in = l; g.au.sfx("locker", l.pos + PZ, -2.0)
	# a bot that is chasing you in plain sight sees where you went
	for b in bots:
		b.saw_hide = b.state == "chase" and b.n.position.distance_to(l.pos) < 9.0 and _los(b.n.position + Vector3(0, 1.7, 0), l.pos + Vector3(0, 1.3, 0))
	var tw = create_tween(); tw.tween_property(l.door, "rotation:y", -1.6, 0.18); tw.tween_property(l.door, "rotation:y", 0.0, 0.25)
	yaw = l.yaw + PI if false else l.yaw; pitch = 0.0
	slats.visible = true; flash_on = false

func _unhide() -> void:
	var l = hidden_in; mode = "roam"; hidden_in = null; slats.visible = false; g.au.sfx("locker", l.pos + PZ, -2.0, 1.2)
	var tw = create_tween(); tw.tween_property(l.door, "rotation:y", -1.6, 0.18); tw.tween_property(l.door, "rotation:y", 0.0, 0.3)
	var out = l.pos + Vector3(sin(l.yaw), 0, cos(l.yaw)) * 1.0
	g.body.global_position = PZ + out + Vector3(0, 0.2, 0); g.body.velocity = Vector3.ZERO

# ================================================================== PER FRAME
func tick(dt: float) -> void:
	if mode == "": return
	t += dt
	if mode != "night":
		var dim = 0.08 if night == 4 and not _power_back() else 1.0
		for nm in neon: nm[0].emission_energy_multiplier = nm[1] * dim * (0.85 + 0.15 * sin(t * 7.0 + nm[1]))
	match mode:
		"menu":
			var a = t * 0.12
			g.cam.global_position = PZ + Vector3(sin(a) * 11.0, 3.0 + sin(t * 0.3) * 0.6, 4 + cos(a) * 11.0); g.cam.look_at(PZ + Vector3(0, 4.0, 4))
		"roam", "hide": _roam(dt)
		"night": _office(dt)
		"jumpscare": _jumpscare(dt)
		"boss": _boss(dt)
	vign.material.set_shader_parameter("t", t)
	if lbl_obj and mode != "roam": lbl_obj.visible = false

func _power_back() -> bool:
	for tk in tasks:
		if tk.kind == "generator": return tk.done
	return true

func _los(a: Vector3, b: Vector3) -> bool:
	var q = PhysicsRayQueryParameters3D.create(PZ + a, PZ + b); q.exclude = [g.body.get_rid()]
	return g.body.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _roam(dt: float) -> void:
	var body: CharacterBody3D = g.body
	var pp = body.global_position - PZ
	# --- movement (first person)
	if mode == "roam":
		var inp = Vector2(Input.get_action_strength("right") - Input.get_action_strength("left"), Input.get_action_strength("back") - Input.get_action_strength("fwd"))
		var sprint = Input.is_action_pressed("sprint") and stamina > 1.0 and inp.length() > 0.1 and not crouch
		var spd = 1.6 if crouch else (5.6 if sprint else 3.0)
		stamina = clampf(stamina + dt * (-24.0 if sprint else 12.0), 0.0, 100.0)
		var dir = Basis(Vector3.UP, yaw) * Vector3(inp.x, 0, inp.y)
		if dir.length() > 1.0: dir = dir.normalized()
		body.velocity.x = lerpf(body.velocity.x, dir.x * spd, dt * 10.0); body.velocity.z = lerpf(body.velocity.z, dir.z * spd, dt * 10.0)
		body.velocity.y -= 22.0 * dt
		if body.is_on_floor() and body.velocity.y < 0: body.velocity.y = -1.0
		body.move_and_slide()
		var hs = Vector2(body.velocity.x, body.velocity.z).length()
		bob += dt * hs * 2.2
		step_t -= dt * hs
		if step_t <= 0.0 and hs > 0.5: step_t = 1.6; g.au.sfx("step", body.global_position, -14.0 + (6.0 if sprint else 0.0) - (8.0 if crouch else 0.0), randf_range(0.9, 1.1))
		var eye = 1.0 if crouch else 1.62
		g.cam.global_position = body.global_position + Vector3(0, eye + sin(bob) * 0.04 * clampf(hs / 3.0, 0, 1.5), 0)
		g.cam.rotation = Vector3(pitch, yaw, sin(bob * 0.5) * 0.008 * hs)
		set_meta("noise", 14.0 if sprint else (2.0 if crouch else 6.0) if hs > 0.5 else 0.0)
	else:
		var l = hidden_in
		g.cam.global_position = PZ + l.pos + Vector3(0, 1.55, 0) + Vector3(sin(l.yaw), 0, cos(l.yaw)) * 0.12
		g.cam.rotation = Vector3(pitch, yaw + PI, 0)
		set_meta("noise", 0.0)
	g.cam.fov = 75
	# --- flashlight
	if flash_on: battery = max(0.0, battery - dt * 0.9)
	if battery <= 0.0: flash_on = false
	flash.global_transform = g.cam.global_transform.translated_local(Vector3(0.18, -0.15, 0))
	flash.light_energy = (5.0 * (0.25 if randf() < 0.015 or battery < 10.0 and randf() < 0.2 else 1.0)) if flash_on else 0.0
	# --- objectives
	pp = body.global_position - PZ
	var near = ""
	for tk in tasks:
		if tk.done: continue
		var d = Vector2(pp.x - tk.pos.x, pp.z - tk.pos.z).length()
		match tk.kind:
			"token", "fuse":
				tk.node.rotation.y += dt * 2.0; tk.node.position.y = tk.pos.y + sin(t * 2.0) * 0.06
				if d < 1.1 and mode == "roam":
					tk.done = true; tk.node.queue_free(); g.au.sfx("pickup", body.global_position, -4.0)
					if tk.kind == "fuse": fuses_held += 1
					_check_done()
			"breaker":
				if d < 1.8 and mode == "roam":
					near = "Hold [E] to flip the breaker"
					if Input.is_action_pressed("special"):
						hold_t += dt; near = "Flipping breaker… %d%%" % int(hold_t / 2.5 * 100.0); set_meta("noise", 9.0)
						if hold_t >= 2.5:
							hold_t = 0.0; tk.done = true; g.au.sfx("breaker", tk.pos + PZ, 2.0)
							var lm: StandardMaterial3D = tk.node.get_meta("lamp"); lm.albedo_color = Color(0.1, 1, 0.2); lm.emission = Color(0.1, 1, 0.2)
							tk.node.get_meta("ol").light_color = Color(0.2, 1, 0.3); tk.node.get_meta("lever").rotation.x = -1.2
							_check_done()
					else: hold_t = 0.0
			"generator":
				if d < 2.2: near = "[E] insert fuses (%d held)" % fuses_held if fuses_held > 0 else "Find fuses for the generator"
	if mode == "roam":
		for l in lockers:
			if Vector2(pp.x - l.pos.x, pp.z - l.pos.z).length() < 1.3: near = "[E] hide in locker"
	else:
		hold_breath = Input.is_action_pressed("jump") and breath > 0.0
		breath = clampf(breath + dt * (-22.0 if hold_breath else 18.0), 0.0, 100.0)
		var close = 1e9
		for b in bots:
			if b.has("dummy") or not b.n.visible: continue
			close = min(close, b.n.position.distance_to(hidden_in.pos))
		near = "[E] leave the locker"
		if close < 6.0: near = "HOLD [SPACE] — hold your breath!  " + "▮".repeat(int(breath / 10.0))
		if close < 3.2 and not hold_breath:
			exposed_t += dt
			if exposed_t > 1.4:
				for b in bots:
					if not b.has("dummy") and b.n.position.distance_to(hidden_in.pos) < 3.5: b.saw_hide = true
				g.au.sfx("breath", null, 2.0, 1.3)
		else: exposed_t = max(0.0, exposed_t - dt)
		if breath <= 0.0 and close < 5.0: g.au.sfx("breath", null, 4.0, 1.5); breath = 30.0; exposed_t = 2.0
	if exit_open and pp.z < -28.6 and abs(pp.x) < 3.0: _night_done(); return
	lbl_prompt.text = near
	_task_text()
	_objective_marker(pp)
	_events(dt)
	# --- animatronics
	for d in decor: d.tick(dt, g.cam.global_position if d.global_position.distance_to(g.cam.global_position) < 22.0 else null)
	var danger = 0.0
	for b in bots:
		_bot(b, dt, pp)
		if b.n.visible: danger = max(danger, clampf(1.0 - b.n.position.distance_to(pp) / 14.0, 0.0, 1.0) * (1.0 if b.state == "chase" else 0.5))
		if mode != "roam" and mode != "hide": return
	vign.material.set_shader_parameter("danger", danger)
	heart.volume_db = lerpf(-60.0, 0.0, danger); if not heart.playing: heart.play()
	heart.pitch_scale = 1.0 + danger * 0.6
	amb.volume_db = lerpf(-8.0, -16.0, danger)
	var chasing = false
	for b in bots:
		if b.get("state", "") == "chase": chasing = true
	chase_p.volume_db = lerpf(chase_p.volume_db, -4.0 if chasing else -80.0, dt * (3.0 if chasing else 0.6))
	lbl_power.text = "FLASHLIGHT  %s %d%%\nSTAMINA     %s" % ["▮".repeat(int(battery / 10.0)), int(battery), "▮".repeat(int(stamina / 10.0))]
	lbl_time.text = "%s\n%s" % [NIGHTS[night].name.split(" · ")[0], NIGHTS[night].name.split(" · ")[1]]
	lbl_help.text = "WASD · Shift sprint · C crouch · F flashlight · E interact / hide · Esc menu"

func _objective_marker(pp: Vector3) -> void:
	var best = null; var bd = 1e9
	for tk in tasks:
		if tk.done: continue
		if tk.kind == "generator" and fuses_held == 0 and _fuses_left() > 0: continue
		var d = tk.pos.distance_to(pp)
		if d < bd: bd = d; best = tk.pos
	if exit_open: best = Vector3(0, 1.5, -29); bd = best.distance_to(pp)
	if best == null or mode != "roam": lbl_obj.visible = false; return
	var wp = PZ + best + Vector3(0, 0.6, 0)
	var cam: Camera3D = g.cam
	var vs = get_viewport().get_visible_rect().size
	var sp: Vector2
	if cam.is_position_behind(wp):
		var lp = cam.global_transform.affine_inverse() * wp
		sp = Vector2(vs.x * 0.5 + signf(lp.x) * vs.x * 0.45, vs.y * 0.5)
	else: sp = cam.unproject_position(wp)
	sp = sp.clamp(Vector2(60, 90), vs - Vector2(60, 90))
	lbl_obj.visible = true; lbl_obj.position = sp - Vector2(80, 15); lbl_obj.text = "◆ %dm" % int(bd)

func _fuses_left() -> int:
	var n = 0
	for tk in tasks:
		if tk.kind == "fuse" and not tk.done: n += 1
	return n

func _events(dt: float) -> void:
	event_t -= dt
	if event_t > 0.0: return
	event_t = randf_range(14.0, 32.0)
	var r = randf()
	if r < 0.35:   # a light dies for a moment
		var L = room_lights[randi() % room_lights.size()]; var l: Light3D = L[0]
		if l == office_light: return
		var e0 = l.light_energy; l.light_energy = 0.0; g.au.sfx("static", l.global_position, -10.0, 0.6)
		get_tree().create_timer(randf_range(0.8, 2.5)).timeout.connect(func(): if is_instance_valid(l) and mode in ["roam", "hide"]: l.light_energy = e0)
	elif r < 0.6: g.au.sfx("laugh", PZ + NODES.values()[randi() % NODES.size()] + Vector3(0, 2, 0), -6.0, randf_range(0.6, 0.8))
	elif r < 0.8: g.au.sfx("servo", PZ + NODES.values()[randi() % NODES.size()] + Vector3(0, 2, 0), -4.0, 0.7)
	elif r < 0.9: g.au.sfx("astep", g.cam.global_position + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8)), -8.0, 0.8)
	else: g.au.sfx("whisper", g.cam.global_position - g.cam.global_transform.basis.z * -1.5, -4.0)

func _task_text() -> void:
	var lines = []
	var nb = 0; var nbd = 0; var nt = 0; var ntd = 0; var nf = 0; var nfd = 0
	for tk in tasks:
		match tk.kind:
			"breaker": nb += 1; nbd += int(tk.done)
			"token": nt += 1; ntd += int(tk.done)
			"fuse": nf += 1; nfd += int(tk.done)
	if nb: lines.append(("☑" if nbd == nb else "☐") + " Breakers %d / %d" % [nbd, nb])
	if nt: lines.append(("☑" if ntd == nt else "☐") + " Faz-Tokens %d / %d" % [ntd, nt])
	if nf: lines.append(("☑" if nfd == nf else "☐") + " Fuses %d / %d  (holding %d)" % [nfd, nf, fuses_held])
	for tk in tasks:
		if tk.kind == "generator": lines.append(("☑" if tk.done else "☐") + " Power the generator (Parts & Service)")
	if exit_open: lines.append("➜ ESCAPE THROUGH THE LOBBY DOORS")
	lbl_tasks.text = "\n".join(PackedStringArray(lines))

func _check_done() -> void:
	for tk in tasks:
		if not tk.done: return
	exit_open = true
	g.au.sfx("alarm", null, -6.0); g.hud.center("EXIT UNLOCKED", "Get to the lobby doors. They know where you're going.", Color(1, 0.9, 0.3), 3.5)
	var tw = create_tween(); tw.tween_property(exit_door, "position:y", 6.0, 2.5)
	exit_door.get_child(0).process_mode = Node.PROCESS_MODE_DISABLED
	for b in bots:
		if b.kind != "shadow" and not b.has("dummy"): b.state = "search"; b.last = NODES.lobby; b.search = 0.0   # final rush

# ------------------------------------------------------------------ animatronic AI
func _path_to(b, target: Vector3) -> void:
	var ids = get_meta("ids")
	var a = graph.get_closest_point(b.n.position); var z = graph.get_closest_point(target)
	b.path = Array(graph.get_point_path(a, z)); b.path.append(target)

func _bot(b, dt: float, pp: Vector3) -> void:
	var n = b.n; var bp: Vector3 = n.position
	var to = pp - bp; to.y = 0; var dist = to.length()
	var head = bp + Vector3(0, 1.75, 0); var eye = pp + Vector3(0, 1.0 if crouch else 1.55, 0)
	var los = dist < 26.0 and _los(head, eye)
	var fwd = Vector3(sin(n.yaw), 0, cos(n.yaw))
	var cam_f = -g.cam.global_transform.basis.z
	var to_bot = (head - (g.cam.global_position - PZ)).normalized()
	var looked_at = cam_f.dot(to_bot) > 0.55 and los and mode == "roam"
	var in_beam = flash_on and cam_f.dot(to_bot) > 0.93 and los and dist < 22.0
	var seen = mode == "roam" and los and (dist < 2.5 or (fwd.dot(to.normalized()) > 0.3 and dist < (11.0 if crouch else 20.0)) or (flash_on and dist < 24.0 and fwd.dot(to.normalized()) > -0.2))
	var heard = mode == "roam" and dist < float(get_meta("noise", 0.0))
	var spd = 0.0; var target = null
	# kind-specific rules
	var frozen = false
	if b.kind == "gator" and in_beam: b.lit += dt; frozen = true
	else: b.lit = max(0.0, b.lit - dt)
	if b.kind == "laith" and looked_at: frozen = true
	if b.kind == "shadow":
		_shadow(b, dt, pp, in_beam); return
	if seen:
		if b.state != "chase": g.au.sfx("sting", null, -2.0, randf_range(0.95, 1.05))
		b.state = "chase"; b.last = pp; b.lose = 0.0
	elif heard and b.state != "chase": b.state = "search"; b.last = pp; b.search = 0.0
	match b.state:
		"chase":
			if not seen:
				b.lose += dt
				if b.lose > (5.0 if b.kind == "laith" else 3.0): b.state = "search"; b.search = 0.0
			target = b.last
			spd = {"glenn": 3.9, "gator": 5.1, "laith": 4.6}[b.kind]
		"search":
			b.search += dt
			if b.path.is_empty() or b.path[-1].distance_to(b.last) > 1.0: _path_to(b, b.last)
			spd = 2.6
			if bp.distance_to(b.last) < 1.2:
				spd = 0.0; n.look_target = null
				if b.search > 6.0: b.state = "patrol"; b.path = []
		"patrol":
			if b.path.is_empty():
				var keys = NODES.keys(); var k = keys[randi() % keys.size()]
				if k == "office" and night != 4: k = "atrium"
				_path_to(b, NODES[k])
			spd = {"glenn": 1.7, "gator": 2.2, "laith": 2.4}[b.kind]
	if frozen: spd = 0.0
	if exit_open: spd *= 1.25
	# hidden player: walk past, or rip the locker open if it saw you get in
	if mode == "hide":
		if b.saw_hide and bp.distance_to(hidden_in.pos) < 1.8: _scare(b); return
		if b.saw_hide: target = hidden_in.pos; spd = 3.0
		elif b.state == "chase": b.state = "search"; b.last = hidden_in.pos + Vector3(sin(hidden_in.yaw), 0, cos(hidden_in.yaw)) * 2.0
	# steering
	var goal: Vector3
	if target != null and b.state == "chase": goal = target
	elif target != null and mode == "hide" and b.saw_hide: goal = target
	elif not b.path.is_empty():
		goal = b.path[0]
		if Vector2(goal.x - bp.x, goal.z - bp.z).length() < 0.8: b.path.pop_front()
	else: goal = bp
	var mv = goal - bp; mv.y = 0
	if mv.length() > 0.05 and spd > 0.0:
		var d = mv.normalized()
		n.position += d * min(spd * dt, mv.length()); n.yaw = lerp_angle(n.yaw, atan2(d.x, d.z), dt * 6.0)
	n.speed = spd if mv.length() > 0.05 else 0.0
	n.position.y = 0.0
	n.tick(dt, g.cam.global_position if (los and dist < 14.0) else null)
	if frozen and b.kind == "gator": n.set_eyes(1.0 + randf() * 6.0)
	else: n.set_eyes(5.0 if b.state == "chase" else 2.6)
	b.step += dt * n.speed
	if b.step > 1.1: b.step = 0.0; g.au.sfx("astep", n.global_position, clampf(4.0 - dist * 0.6, -30.0, 4.0), randf_range(0.85, 1.05))
	if b.state == "chase" and randf() < dt * 0.25: g.au.sfx("servo", n.global_position, -6.0, randf_range(0.8, 1.2))
	# catch
	if mode == "roam" and dist < 1.25 and los and not frozen: _scare(b)

func _shadow(b, dt: float, pp: Vector3, in_beam: bool) -> void:
	var n = b.n
	if not n.visible:
		shadow_t -= dt * (2.0 if not flash_on else 1.0)
		if shadow_t <= 0.0:
			# appear somewhere behind the player
			var back = Basis(Vector3.UP, yaw) * Vector3(0, 0, 5.5)
			var p = pp + back; p.y = 0
			if _los(pp + Vector3(0, 1.4, 0), p + Vector3(0, 1.4, 0)): n.position = p; n.visible = true; b.lit = 0.0; n.yaw = atan2(pp.x - p.x, pp.z - p.z); g.au.sfx("static", null, -2.0)
			shadow_t = randf_range(25.0, 45.0)
		return
	var to = pp - n.position; to.y = 0
	if in_beam:
		b.lit += dt
		n.set_eyes(10.0)
		if b.lit > 1.2: n.visible = false; g.au.sfx("whoosh", n.global_position, -2.0, 0.6); return
	else:
		n.position += to.normalized() * 1.6 * dt; n.speed = 1.6
	n.yaw = atan2(to.x, to.z); n.tick(dt, g.cam.global_position)
	if to.length() < 1.2 and mode == "roam": _scare(b)
	if mode == "hide" and to.length() < 2.0: n.visible = false

# ------------------------------------------------------------------ jumpscare / night end
func _scare(b) -> void:
	mode = "jumpscare"; scare_bot = b; scare_t = 0.0; cam_up = false; tablet.visible = false; slats.visible = false; flash_on = false
	lbl_prompt.text = ""; heart.volume_db = -80.0
	b.n.visible = true
	g.au.sfx("jumpscare", null, 8.0); chase_p.volume_db = -80.0

var scare_light: OmniLight3D
func _jumpscare(dt: float) -> void:
	scare_t += dt
	var b = scare_bot; var cam: Camera3D = g.cam
	var f = -cam.global_transform.basis.z; f.y = 0; f = f.normalized()
	var p = cam.global_position + f * lerpf(2.2, 1.05, clampf(scare_t * 5.0, 0.0, 1.0))
	b.n.global_position = Vector3(p.x, cam.global_position.y - b.n.head_h * b.n.scale.y, p.z)
	b.n.yaw = atan2(-f.x, -f.z); b.n.jumpscare_pose(1.0); b.n.tick(dt, cam.global_position)
	# harsh flickering key light on its face + a slight lunge zoom
	if scare_light == null:
		scare_light = OmniLight3D.new(); add_child(scare_light); scare_light.omni_range = 4.0; scare_light.shadow_enabled = false
	scare_light.visible = scare_t < 1.3
	scare_light.global_position = cam.global_position + f * 0.45 + Vector3(0, -0.25, 0)
	scare_light.light_color = Color(1.0, 0.92, 0.85) if fmod(scare_t, 0.12) < 0.07 else Color(1.0, 0.15, 0.1)
	scare_light.light_energy = (5.0 if fmod(scare_t, 0.12) < 0.07 else 1.5) * (1.0 if scare_t < 1.3 else 0.0)
	cam.fov = lerpf(cam.fov, 48.0, dt * 10.0) if scare_t < 1.3 else 70.0
	cam.rotation += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.025 * max(0.0, 1.3 - scare_t)
	g.hud.flash(Color(1, 1, 1), 0.25 if scare_t < 0.08 else 0.0)
	tablet.visible = scare_t > 1.0 or fmod(scare_t, 0.18) < 0.03
	if scare_t > 1.3 and scare_t < 1.36:
		b.n.visible = false; tablet.visible = true
		g.hud.visible = true; g.hud.center("GAME OVER", "%s got you.   R = retry night · Esc = menu" % b.kind.to_upper(), Color(1, 0.2, 0.3), 60.0, true)

func _night_done() -> void:
	mode = "won"; g.au.sfx("chime", null, 2.0); heart.stop(); flash_on = false; flash.light_energy = 0.0
	g.save.pz_max = max(int(g.save.get("pz_max", 0)), night); g.save.pz_night = min(night + 1, 5); g.write_save()
	g.add_money(500 * night)
	g.hud.visible = true
	g.hud.center("6:00 AM", "%s complete!  +$%d\nENTER = next night · Esc = menu" % [NIGHTS[night].name, 500 * night], Color(0.5, 1, 0.6), 60.0, true)

# ================================================================== NIGHT 3: SECURITY OFFICE
var obots = []
func _start_office() -> void:
	mode = "night"; hour = 0.0; power = 100.0; doors = [false, false]; lights_on = [false, false]; cam_up = false; cam_yaw = 0.3
	for d in door_nodes: d.position.y = 4.6
	obots.clear()
	for spec in [["glenn", ["stage", "atr_n", "atrium", "atr_w", "arcade_e", "arcade", "arcade_s", "corr", "door_n"]], ["gator", ["parts", "parts_w", "stage_e", "stage", "atr_n", "atrium", "atr_s", "lobby", "lobby_w", "hall", "door_e"]],
		["laith", ["kitchen", "dining_n", "dining", "dining_w", "atr_e", "atr_c", "atr_s", "lobby", "lobby_w", "hall", "door_e"]]]:
		var a = Anim.new(); root.add_child(a); a.setup(spec[0], 1.05)
		a.position = NODES[spec[1][0]]; a.yaw = PI
		var b = {"n": a, "kind": spec[0], "path": spec[1], "i": 0, "t": randf_range(4, 8), "door_t": 0.0, "walk": 0.0, "from": NODES[spec[1][0]]}
		obots.append(b); bots.append({"n": a, "kind": spec[0], "dummy": true})
	g.body.process_mode = Node.PROCESS_MODE_DISABLED
	g.hud.visible = true; g.hud.center(NIGHTS[3].name, NIGHTS[3].sub, Color(1, 0.4, 0.9), 5.0, true)
	ui.visible = true; lbl_tasks.text = ""; lbl_prompt.text = ""
	vign.material.set_shader_parameter("danger", 0.0)

func _office(dt: float) -> void:
	hour += dt / 50.0
	lights_on = [Input.is_key_pressed(KEY_A) and power > 0.0, Input.is_key_pressed(KEY_D) and power > 0.0]
	var usage = 1 + int(doors[0]) + int(doors[1]) + int(lights_on[0]) + int(lights_on[1]) + int(cam_up)
	power = max(0.0, power - dt * usage * 0.1)
	if power <= 0.0:
		doors = [false, false]; cam_up = false; office_light.light_energy = 0.0
		if not has_meta("blackout"): set_meta("blackout", t); g.au.sfx("alarm", null, -4.0); mbox.play()
		if t - get_meta("blackout") > 9.0: remove_meta("blackout"); _scare({"n": obots[0].n, "kind": "glenn"}); return
	for i in 2:
		door_nodes[i].position.y = lerpf(door_nodes[i].position.y, 1.5 if doors[i] else 4.6, dt * 12.0)
		door_lights[i].light_energy = 4.0 if lights_on[i] else 0.0
	var level = 4 + int(hour * 2.5)
	for b in obots:
		var room = b.path[b.i]
		# walking between waypoints
		if b.walk > 0.0:
			b.walk -= dt
			var tgt = NODES[room]; var u = 1.0 - clampf(b.walk / 3.0, 0.0, 1.0)
			b.n.position = b.from.lerp(tgt, u); var d = tgt - b.from; if d.length() > 0.1: b.n.yaw = atan2(d.x, d.z)
			b.n.speed = 1.8
		else: b.n.speed = 0.0
		if room.begins_with("door") and b.walk <= 0.0:
			b.door_t += dt
			var closed = doors[0] if room == "door_n" else doors[1]
			if closed and b.door_t > 5.0:
				b.from = b.n.position; b.i = 2; b.walk = 3.0; b.door_t = 0.0; g.au.sfx("astep", b.n.global_position, -4.0)
			elif not closed and b.door_t > (4.0 if not cam_up else 1.5): _scare(b); return
		elif b.walk <= 0.0:
			b.t -= dt
			var cd = 4.5 if b.kind != "laith" else (2.5 if not cam_up else 9.0)
			if b.t <= 0.0:
				b.t = cd
				if randi() % 20 < level:
					b.from = b.n.position; b.i = min(b.i + 1, b.path.size() - 1); b.walk = 3.0; b.door_t = 0.0
					if cam_up and CAMS[cam_i][2] == room: g.au.sfx("static", null, -6.0)
		b.n.tick(dt, g.cam.global_position)
	if cam_up:
		var c = CAMS[cam_i]; g.cam.global_position = PZ + c[1]
		g.cam.look_at(PZ + NODES[c[2]] + Vector3(0, 1.0, 0)); g.cam.fov = 72
		lbl_cam.text = c[0] + "\n[1-8] switch camera"
	else:
		g.cam.global_position = PZ + Vector3(-30, 1.45, -21.5); g.cam.rotation = Vector3(-0.05, PI + cam_yaw, 0); g.cam.fov = 78
		lbl_cam.text = ""
	tablet.visible = cam_up
	var hh = int(hour); lbl_time.text = "%d AM\nNIGHT 3" % (12 if hh == 0 else hh)
	lbl_power.text = "POWER  %d%%\nUSAGE  %s" % [int(power), "█".repeat(usage)]
	lbl_help.text = "Mouse look · Q north door · E west-hall door · hold A / D door lights · SPACE cameras · Esc menu"
	if hour >= 6.0:
		for b in obots: b.n.queue_free()
		obots.clear(); bots.clear()
		_night_done()

# ================================================================== NIGHT 5: LAITH-BOT
func _start_boss() -> void:
	mode = "boss"; phase = 1; boss_hp = BOSS_MAX; atk_t = 3.0; t = 0.0
	_clear_bots()
	ui.visible = true; lbl_time.text = "NIGHT 5"; lbl_power.text = ""; lbl_cam.text = ""; lbl_tasks.text = ""; lbl_prompt.text = ""
	lbl_help.text = "Shoot him (RMB aim, LMB fire, 1/2/3 weapons) · SPACE jump the shockwaves & laser · Shift sprint"
	vign.material.set_shader_parameter("danger", 0.0)
	boss_bar.visible = true; boss_lbl.visible = true
	if statue: statue.visible = false
	boss = HumanS.new(); root.add_child(boss); boss.setup({"robot": "laith", "boss": true, "scale": 3.2}); boss.position = Vector3(0, 0, 16); boss.yaw = PI
	g.mode = "play"; g.hud.visible = true; g.hud.minimal = false
	env.ambient_light_energy = 0.3
	_spot(Vector3(0, 13, 4), Vector3(0, 4, 16), Color(1, 0.2, 0.6), 30.0, 28.0, 30.0, true)
	g.body.process_mode = Node.PROCESS_MODE_INHERIT; g.body.global_position = PZ + Vector3(0, 0.3, -9); g.body.velocity = Vector3.ZERO
	g.P.h.hide_model(false); g.P.h.yaw = 0.0; g.cam_yaw = PI; g.cam_pitch = 0.2; g.cam.fov = 62
	g.P.ammo.rifle = max(g.P.ammo.rifle, 400); g.P.ammo.pistol = max(g.P.ammo.pistol, 120); g.equip("rifle")
	g.P.hp = 100.0; g.P.armor = 100.0
	music.volume_db = -6; music.play(); amb.stop(); mbox.stop()
	if laser == null:
		laser = MeshInstance3D.new(); var cm = CylinderMesh.new(); cm.top_radius = 0.12; cm.bottom_radius = 0.12; cm.height = 40.0; laser.mesh = cm
		var lm = StandardMaterial3D.new(); lm.albedo_color = Color(1, 0.05, 0.1); lm.emission_enabled = true; lm.emission = Color(1, 0.05, 0.1); lm.emission_energy_multiplier = 8.0; lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		laser.material_override = lm; root.add_child(laser)
	laser.visible = false
	g.hud.center("LAITH-BOT", "\"bro you thought the night was OVER?\"", Color(1, 0.25, 0.35), 4.0, true)
	g.hud.say("Laith-Bot", "PHONK. MODE. ACTIVATED.")

func boss_ray(a: Vector3, b: Vector3) -> Dictionary:
	if mode != "boss": return {}
	var targets = []
	if boss: targets.append([boss, 0.32 * boss.scale.x, 1.85 * boss.scale.x])
	for m in minions: targets.append([m.n, 0.4, 1.9])
	var d = (b - a); var L = d.length(); d /= max(L, 0.001)
	var best = {}; var bt = 1e9
	for tg in targets:
		var feet = tg[0].global_position; var top = feet + Vector3(0, tg[2], 0)
		var c = (feet + top) * 0.5; var tt = (c - a).dot(d)
		if tt < 0 or tt > L or tt > bt: continue
		var q = a + d * tt; var seg = top - feet; var u = clampf((q - feet).dot(seg) / seg.length_squared(), 0.0, 1.0)
		if (feet + seg * u).distance_to(q) < tg[1]: bt = tt; best = {"node": tg[0], "pos": q}
	return best

func boss_hit(node, dmg: float) -> void:
	if node == boss:
		boss_hp -= dmg; boss.flinch()
		if boss_hp <= 0.0: _boss_dead(); return
		var np = 1 if boss_hp > BOSS_MAX * 0.66 else (2 if boss_hp > BOSS_MAX * 0.33 else 3)
		if np != phase:
			phase = np
			if phase == 2: g.hud.center("PHASE 2", "Laith-Bot called his Glenn-bots", Color(1, 0.3, 0.4), 2.5); g.hud.say("Laith-Bot", "GLENN-BOTS. SICK EM.")
			if phase == 3:
				g.hud.center("PHONK MODE", "", Color(1, 0.1, 0.3), 3.0, true); music.volume_db = 2.0; g.hud.say("Laith-Bot", "TURN IT UPPPP")
				var tw = create_tween(); tw.tween_property(boss, "scale", Vector3.ONE * 3.9, 1.5)
				if boss.core_mat: boss.core_mat.emission = Color(1, 0, 0.1); boss.core_mat.emission_energy_multiplier = 14.0
	else:
		for m in minions:
			if m.n == node:
				m.hp -= dmg; node.flinch()
				if m.hp <= 0.0: g._emit("explosion", node.global_position + Vector3(0, 1, 0), 1); g.au.sfx("explosion", node.global_position, -4.0, 1.4); node.queue_free(); minions.erase(m)
				return

func _boss(dt: float) -> void:
	if boss == null: return
	boss_bar.value = boss_hp
	var pp = g.body.global_position; var bp = boss.global_position
	var to = pp - bp; to.y = 0; var dist = to.length(); var dir = to.normalized()
	boss.yaw = lerp_angle(boss.yaw, atan2(dir.x, dir.z), dt * 4.0)
	var beat = fmod(t * 132.0 / 60.0, 1.0)
	for i in strobe.size():
		var l = strobe[i]
		if phase == 3: l.light_color = Color(1, 0.05, 0.2) if (int(t * 4.4) + i) % 2 == 0 else Color(0.1, 0.3, 1.0); l.light_energy = 0.6 + (1.0 - beat) * 5.0
		elif phase == 2: l.light_color = Color(1, 0.3, 0.6); l.light_energy = 2.0
	if charge.has("t"):
		charge.t -= dt
		if charge.t > 0.6: boss.speed = 0.0
		else:
			boss.speed = 6.0; boss.position += charge.dir * 26.0 * dt
			if bp.distance_to(pp) < 3.0 * boss.scale.x * 0.4 and not charge.get("hit", false): charge.hit = true; g.hurt_player(25.0); g.body.velocity = charge.dir * 14.0 + Vector3(0, 6, 0); g.shake = 0.8
		if charge.t <= 0.0: charge = {}
	else:
		if dist > 9.0: boss.position += dir * (3.0 if phase < 3 else 4.2) * dt; boss.speed = 1.8
		else: boss.speed = 0.0
	boss.position.x = clampf(boss.position.x, -19.0, 19.0); boss.position.z = clampf(boss.position.z, -11.0, 20.0); boss.position.y = 0.0
	boss.tick(dt, g.cam.global_position)
	atk_t -= dt
	if atk_t <= 0.0:
		var roll = randf()
		if phase == 1:
			if roll < 0.5: _charge(dir); atk_t = 3.2
			else: _slam(); atk_t = 2.8
		elif phase == 2:
			if roll < 0.35: _orbs(14, 0.0); atk_t = 2.4
			elif roll < 0.6: _slam(); atk_t = 2.4
			elif roll < 0.8 and minions.size() < 4: _summon(); atk_t = 3.0
			else: _charge(dir); atk_t = 2.6
		else:
			if roll < 0.3: _spiral(); atk_t = 3.0
			elif roll < 0.55: _laser(); atk_t = 4.5
			elif roll < 0.8: _slam(); _orbs(20, 0.3); atk_t = 2.2
			else: _charge(dir); atk_t = 2.0
	for p in projectiles.duplicate():
		p.t += dt; p.n.position += p.v * dt
		if p.n.global_position.distance_to(pp + Vector3(0, 1.0, 0)) < 0.9: g.hurt_player(9.0); g.au.sfx("punch", pp, -2.0); p.n.queue_free(); projectiles.erase(p)
		elif p.t > 6.0: p.n.queue_free(); projectiles.erase(p)
	for r in rings.duplicate():
		var old = r.r; r.r += 16.0 * dt; r.n.scale = Vector3(r.r, 1, r.r)
		r.n.material_override.albedo_color.a = clampf(1.0 - r.r / 30.0, 0.0, 1.0)
		var d2 = Vector2(pp.x - r.c.x, pp.z - r.c.z).length()
		if not r.hit and d2 > old - 0.6 and d2 < r.r + 0.6 and g.body.is_on_floor(): r.hit = true; g.hurt_player(14.0); g.body.velocity += Vector3(0, 5, 0)
		if r.r > 30.0: r.n.queue_free(); rings.erase(r)
	if laser_on:
		laser_ang += dt * 1.25 * (1.0 if phase == 3 else 0.8)
		var ld = Vector3(sin(laser_ang), 0, cos(laser_ang))
		laser.position = boss.position + Vector3(0, 1.0, 0) + ld * 20.0; laser.rotation = Vector3(PI / 2, laser_ang, 0)
		var rel = pp - (root.global_position + boss.position); rel.y = 0
		var side = rel.dot(Vector3(ld.z, 0, -ld.x))
		if abs(side) < 0.5 and rel.dot(ld) > 0.0 and pp.y - PZ.y < 0.9 and not has_meta("laser_cd"): set_meta("laser_cd", 1); g.hurt_player(20.0); get_tree().create_timer(0.6).timeout.connect(func(): remove_meta("laser_cd"))
	for m in minions:
		var mp = m.n.global_position; var md = pp - mp; md.y = 0
		var ml = md.length(); md = md.normalized()
		if ml > 1.3: m.n.position += md * 4.4 * dt; m.n.speed = 4.4
		else:
			m.n.speed = 0.0; m.cd -= dt
			if m.cd <= 0.0: m.cd = 1.0; m.n.do_punch(); g.hurt_player(6.0); g.au.sfx("punch", mp, -3.0)
		m.n.yaw = atan2(md.x, md.z); m.n.tick(dt, g.cam.global_position)
	if pp.y < PZ.y - 10.0: g.body.global_position = PZ + Vector3(0, 0.5, -9)

func _proj(from: Vector3, v: Vector3, col: Color) -> void:
	var mi = MeshInstance3D.new(); var sm = SphereMesh.new(); sm.radius = 0.32; sm.height = 0.64; mi.mesh = sm
	var m = StandardMaterial3D.new(); m.albedo_color = col; m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = 6.0; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mi.material_override = m
	root.add_child(mi); mi.global_position = from
	projectiles.append({"n": mi, "v": v, "t": 0.0})

func _orbs(n: int, off: float) -> void:
	var c = boss.global_position + Vector3(0, 2.5, 0)
	for i in n:
		var a = TAU * i / n + off + t
		_proj(c, Vector3(sin(a), 0, cos(a)) * 9.0, Color(1, 0.1, 0.3) if i % 2 == 0 else Color(0.2, 0.4, 1.0))
	g.au.sfx("whoosh", c, 0.0, 0.7)

func _spiral() -> void:
	for k in 5:
		get_tree().create_timer(k * 0.35).timeout.connect(func(): if boss: _orbs(10, k * 0.3))

func _slam() -> void:
	boss.do_kick()
	await get_tree().create_timer(0.45).timeout
	if boss == null: return
	var c = boss.global_position
	g.au.sfx("explosion", c, 2.0, 0.6); g.shake = 0.7; g._emit("shock", c + Vector3(0, 0.3, 0), 1)
	var mi = MeshInstance3D.new(); var tm = TorusMesh.new(); tm.inner_radius = 0.92; tm.outer_radius = 1.0; tm.rings = 48; mi.mesh = tm
	var m = StandardMaterial3D.new(); m.albedo_color = Color(1, 0.2, 0.4, 1); m.emission_enabled = true; m.emission = Color(1, 0.15, 0.35); m.emission_energy_multiplier = 5.0; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m; root.add_child(mi); mi.global_position = Vector3(c.x, PZ.y + 0.35, c.z)
	rings.append({"n": mi, "r": 1.0, "c": c, "hit": false})

func _charge(dir: Vector3) -> void:
	charge = {"t": 1.4, "dir": dir}
	g.au.sfx("growl", boss.global_position, 4.0); g.au.sfx("servo", boss.global_position, 2.0, 0.6)
	g.hud.help("He's charging — dodge sideways!", 1.2)

func _laser() -> void:
	laser_on = true; laser.visible = true; laser_ang = boss.yaw - 1.5
	g.au.sfx("alarm", null, -4.0)
	g.hud.help("LASER — jump over it! (SPACE)", 1.5)
	await get_tree().create_timer(4.0).timeout
	laser_on = false
	if laser: laser.visible = false

func _summon() -> void:
	for i in 2:
		var h = HumanS.new(); root.add_child(h); h.setup({"robot": "glenn", "scale": 1.15})
		h.position = boss.position + Vector3(randf_range(-6, 6), 0, randf_range(-3, 3)); h.position.y = 0.0
		minions.append({"n": h, "hp": 140.0, "cd": 1.0})
	g.au.sfx("laugh", boss.global_position, 2.0)

func _boss_dead() -> void:
	var p = boss.global_position
	for k in 6:
		get_tree().create_timer(k * 0.3).timeout.connect(func(): g._emit("explosion", p + Vector3(randf_range(-3, 3), randf_range(1, 6), randf_range(-3, 3)), 1); g.au.sfx("explosion", p, 6.0, randf_range(0.7, 1.2)); g.shake = 1.0)
	boss.knock(999.0)
	var b = boss; boss = null
	for m in minions: m.n.queue_free()
	minions.clear(); laser_on = false; laser.visible = false
	boss_bar.visible = false; boss_lbl.visible = false
	mode = "won"; music.volume_db = -14
	g.add_money(10000)
	g.save.pizzaplex = true; g.save.pz_max = 5; g.write_save()
	g.hud.center("LAITH-BOT DEFEATED", "+$10,000   ·   you beat GLENN'S MEGA PIZZAPLEX   ·   ENTER to leave", Color(1, 0.82, 0.25), 30.0, true)
	g.hud.feed("bro why did my robot clone have a LASER", "laith")
	await get_tree().create_timer(3.0).timeout
	if is_instance_valid(b): b.queue_free()
