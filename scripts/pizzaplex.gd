extends Node3D
## Glenn's Mega Pizzaplex: walk in, get locked in, survive 12AM-6AM as the night guard (cameras, doors, lights, power),
## then the FINAL NIGHT: a three-phase phonk boss fight against LAITH-BOT.

const HumanS = preload("res://scripts/human.gd")
const PZ = Vector3(0, -1600, 0)
var g
var built = false
var mode = ""          # "", "night", "jumpscare", "boss", "won"
var env: Environment
var root: Node3D
var ui: CanvasLayer
var lbl_time: Label
var lbl_power: Label
var lbl_cam: Label
var lbl_help: Label
var tablet: ColorRect
var boss_bar: ProgressBar
var boss_lbl: Label
var cam_yaw = 0.0
var hour = 0.0
var power = 100.0
var doors = [false, false]   # left, right closed?
var lights_on = [false, false]
var door_nodes = []
var door_lights = []
var cam_up = false
var cam_i = 0
var CAMS = []
var ROOMS = {}
var bots = []
var scare_t = 0.0
var scare_bot = null
var amb: AudioStreamPlayer
var office_light: OmniLight3D
var strobe = []
var entrance = Vector3(-778, 0, -64)
var marker: Node3D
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
var music: AudioStreamPlayer
var t = 0.0

func setup(game) -> void:
	g = game
	if g.W.OSM: entrance = Vector3(float(g.W.spot.mall[0]), 0, float(g.W.spot.mall[1]))
	# neon sign on the mall + entrance marker
	var l = Label3D.new(); l.text = "GLENN'S MEGA PIZZAPLEX"; l.font_size = 200; l.pixel_size = 0.03; l.modulate = Color(2.2, 0.5, 1.6); l.outline_size = 20
	l.position = entrance + Vector3(0, 16, 0) if g.W.OSM else Vector3(-778, 20, -121.6); l.shaded = false; if g.W.OSM: l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; g.add_child(l)
	marker = g.mis._marker(entrance, "P", Color(1, 0.3, 0.9))

func near_entrance() -> bool: return mode == "" and g.P.car == null and g.body.global_position.distance_to(entrance) < 3.0

# ------------------------------------------------------------------ building the interior
func _std(c: Color, r = 0.7, m = 0.0, e = 0.0) -> StandardMaterial3D:
	var s = StandardMaterial3D.new(); s.albedo_color = c; s.roughness = r; s.metallic = m
	if e > 0.0: s.emission_enabled = true; s.emission = c; s.emission_energy_multiplier = e
	return s

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, col = true) -> MeshInstance3D:
	var mi = MeshInstance3D.new(); var b = BoxMesh.new(); b.size = size; mi.mesh = b; mi.material_override = mat; mi.position = pos; parent.add_child(mi)
	if col:
		var cs = CollisionShape3D.new(); var sh = BoxShape3D.new(); sh.size = size; cs.shape = sh; cs.position = pos; parent.get_node("Col").add_child(cs)
	return mi

func _build() -> void:
	built = true
	root = Node3D.new(); root.position = PZ; add_child(root)
	var col = StaticBody3D.new(); col.name = "Col"; root.add_child(col)
	var tile = ShaderMaterial.new(); tile.shader = Shader.new()
	tile.shader.code = "shader_type spatial; varying vec3 wp; void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; } void fragment(){ vec2 c = floor(wp.xz / 1.0); float k = mod(c.x + c.y, 2.0); ALBEDO = mix(vec3(0.05), vec3(0.85), k); ROUGHNESS = 0.25; SPECULAR = 0.6; }"
	var wallm = _std(Color(0.22, 0.12, 0.3), 0.8); var trim = _std(Color(0.9, 0.35, 0.8), 0.4, 0.0, 2.5); var ceil = _std(Color(0.06, 0.05, 0.08), 0.9)
	var desk = _std(Color(0.3, 0.3, 0.33), 0.5, 0.4)
	# floor + ceiling over the whole complex
	_box(root, Vector3(60, 1, 70), Vector3(0, -0.5, 20), tile)
	_box(root, Vector3(60, 0.5, 70), Vector3(0, 6.25, 20), ceil)
	# office (center 0,0,0), doors at x=+-3
	_box(root, Vector3(8, 3.2, 0.3), Vector3(0, 1.6, -2.6), wallm)          # back wall (south)
	_box(root, Vector3(0.3, 3.2, 1.6), Vector3(-3.2, 1.6, -1.8), wallm); _box(root, Vector3(0.3, 3.2, 1.6), Vector3(3.2, 1.6, -1.8), wallm)
	_box(root, Vector3(0.3, 3.2, 1.4), Vector3(-3.2, 1.6, 1.9), wallm); _box(root, Vector3(0.3, 3.2, 1.4), Vector3(3.2, 1.6, 1.9), wallm)
	_box(root, Vector3(2.6, 3.2, 0.3), Vector3(-1.9, 1.6, 2.6), wallm); _box(root, Vector3(2.6, 3.2, 0.3), Vector3(1.9, 1.6, 2.6), wallm)
	_box(root, Vector3(1.2, 1.2, 0.2), Vector3(0, 2.4, 2.6), _std(Color(0.4, 0.5, 0.55, 0.3), 0.05), false)   # front window
	_box(root, Vector3(8, 0.3, 6), Vector3(0, 3.35, 0), ceil)
	_box(root, Vector3(3.0, 0.9, 1.0), Vector3(0, 0.45, 1.4), desk)
	for i in 3:
		var mon = _box(root, Vector3(0.7, 0.45, 0.08), Vector3(-0.9 + i * 0.9, 1.2, 1.6), _std(Color(0.2, 0.8, 1.0), 0.3, 0.0, 1.5), false); mon.rotation.y = PI
	_box(root, Vector3(0.6, 0.05, 0.4), Vector3(0.5, 0.92, 1.2), _std(Color(0.9, 0.9, 0.8)), false)
	var fan = _box(root, Vector3(0.4, 0.4, 0.1), Vector3(-1.1, 1.15, 1.3), _std(Color(0.2, 0.2, 0.22), 0.5, 0.6), false)
	var poster = Label3D.new(); poster.text = "CELEBRATE!\n— GLENN"; poster.font_size = 64; poster.pixel_size = 0.006; poster.modulate = Color(1, 0.8, 0.2); poster.position = Vector3(0, 1.8, -2.44); root.add_child(poster)
	# doors (slabs that drop) + door lights
	for sgn in [-1, 1]:
		var d = _box(root, Vector3(0.2, 2.6, 1.0), Vector3(sgn * 3.2, 4.4, 0.2), _std(Color(0.35, 0.36, 0.38), 0.4, 0.8))
		door_nodes.append(d)
		var btn = _box(root, Vector3(0.12, 0.25, 0.25), Vector3(sgn * 3.0, 1.3, -0.9), _std(Color(1, 0.2, 0.2), 0.4, 0.0, 2.0), false)
		var lb = _box(root, Vector3(0.12, 0.2, 0.2), Vector3(sgn * 3.0, 0.95, -0.9), _std(Color(0.9, 0.9, 0.9), 0.4, 0.0, 1.0), false)
		var sl = SpotLight3D.new(); sl.position = Vector3(sgn * 3.6, 2.8, 0.2); sl.rotation = Vector3(-PI / 2, 0, 0); sl.spot_range = 6.0; sl.spot_angle = 50.0; sl.light_energy = 0.0; sl.light_color = Color(1, 0.95, 0.8); root.add_child(sl)
		door_lights.append(sl)
	office_light = OmniLight3D.new(); office_light.position = Vector3(0, 2.9, 0); office_light.light_color = Color(1, 0.85, 0.6); office_light.light_energy = 0.45; office_light.omni_range = 7.0; office_light.shadow_enabled = true; root.add_child(office_light)
	# halls going north from the doors
	for sgn in [-1, 1]:
		_box(root, Vector3(0.3, 6, 18), Vector3(sgn * 6.2, 3, 11), wallm)
		_box(root, Vector3(0.3, 6, 14), Vector3(sgn * 3.4, 3, 13.4), wallm)
		_box(root, Vector3(2.6, 0.06, 18), Vector3(sgn * 4.8, 3.2, 11), trim, false)
		var hl = OmniLight3D.new(); hl.position = Vector3(sgn * 4.8, 3.0, 12); hl.light_color = Color(0.7, 0.3, 1.0); hl.light_energy = 0.7; hl.omni_range = 10.0; root.add_child(hl); strobe.append(hl)
	_box(root, Vector3(5.2, 6, 0.3), Vector3(0, 3, 6.4), wallm)
	# atrium / show stage / dining
	_box(root, Vector3(60, 6, 0.4), Vector3(0, 3, 55), wallm); _box(root, Vector3(0.4, 6, 35), Vector3(-30, 3, 37.5), wallm); _box(root, Vector3(0.4, 6, 35), Vector3(30, 3, 37.5), wallm)
	_box(root, Vector3(23.6, 6, 0.4), Vector3(-18.2, 3, 20), wallm); _box(root, Vector3(23.6, 6, 0.4), Vector3(18.2, 3, 20), wallm)
	_box(root, Vector3(20, 1.0, 7), Vector3(0, 0.5, 50), _std(Color(0.12, 0.05, 0.2), 0.6))
	for i in 9: _box(root, Vector3(0.4, 0.4, 0.2), Vector3(-8 + i * 2, 1.2, 46.4), _std([Color(1, 0.2, 0.3), Color(0.2, 0.6, 1), Color(1, 0.9, 0.2)][i % 3], 0.3, 0.0, 4.0), false)
	var sign = Label3D.new(); sign.text = "GLENN'S MEGA PIZZAPLEX"; sign.font_size = 160; sign.pixel_size = 0.02; sign.modulate = Color(2.5, 0.6, 1.8); sign.outline_size = 16; sign.position = Vector3(0, 4.6, 54.6); sign.rotation.y = PI; root.add_child(sign)
	var r = RandomNumberGenerator.new(); r.seed = 4
	for i in 10:
		var p = Vector3(r.randf_range(-24, 24), 0, r.randf_range(25, 42))
		_box(root, Vector3(2.2, 0.08, 1.2), p + Vector3(0, 0.78, 0), _std(Color(0.9, 0.9, 0.95), 0.3)); _box(root, Vector3(0.15, 0.78, 0.15), p + Vector3(0, 0.39, 0), desk, false)
		for k in 3: _box(root, Vector3(0.16, 0.36, 0.16), p + Vector3(-0.7 + k * 0.7, 1.0, 0), _std([Color(1, 0.3, 0.3), Color(0.3, 0.6, 1), Color(1, 0.85, 0.2)][k], 0.5), false)
	for i in 6:  # arcade cabinets (prize corner, west side)
		var p = Vector3(-27.5, 0, 24 + i * 2.2)
		_box(root, Vector3(1.0, 1.9, 1.0), p + Vector3(0, 0.95, 0), _std(Color(0.08, 0.08, 0.1), 0.5))
		var sc = _box(root, Vector3(0.05, 0.6, 0.7), p + Vector3(0.52, 1.4, 0), _std([Color(0.2, 1, 0.5), Color(1, 0.3, 0.8), Color(0.3, 0.7, 1)][i % 3], 0.3, 0.0, 3.0), false)
	_box(root, Vector3(8, 3, 6), Vector3(24, 1.5, 24), _std(Color(0.7, 0.7, 0.72), 0.4, 0.6))   # kitchen block (east)
	for p in [Vector3(-15, 5.5, 30), Vector3(15, 5.5, 30), Vector3(0, 5.5, 45), Vector3(0, 5.5, 26)]:
		var lt = OmniLight3D.new(); lt.position = p; lt.light_color = Color(1, 0.4, 0.9); lt.light_energy = 1.2; lt.omni_range = 22.0; root.add_child(lt); strobe.append(lt)
	ROOMS = {"stage": Vector3(0, 1.0, 50), "dining": Vector3(-6, 0, 34), "prize": Vector3(-25, 0, 28), "kitchen": Vector3(22, 0, 28), "whall": Vector3(-4.8, 0, 14), "ehall": Vector3(4.8, 0, 14), "wdoor": Vector3(-4.3, 0, 0.6), "edoor": Vector3(4.3, 0, 0.6)}
	CAMS = [["CAM 1  SHOW STAGE", Vector3(0, 5, 38), "stage"], ["CAM 2  DINING AREA", Vector3(10, 5, 24), "dining"], ["CAM 3  PRIZE CORNER", Vector3(-18, 5, 22), "prize"], ["CAM 4  KITCHEN", Vector3(14, 5, 36), "kitchen"], ["CAM 5  WEST HALL", Vector3(-4.8, 5, 19), "whall"], ["CAM 6  EAST HALL", Vector3(4.8, 5, 19), "ehall"]]
	env = Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.4, 0.3, 0.5); env.ambient_light_energy = 0.12
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.glow_enabled = true; env.glow_intensity = 0.6; env.glow_bloom = 0.0; env.glow_hdr_threshold = 1.2; env.ssao_enabled = true
	env.fog_enabled = false; env.adjustment_enabled = true; env.adjustment_contrast = 1.15; env.adjustment_saturation = 1.2
	env.ssr_enabled = true; env.ssao_intensity = 3.0
	amb = AudioStreamPlayer.new(); amb.stream = g.au._stream("hum", true); add_child(amb)
	music = AudioStreamPlayer.new(); music.stream = g.au._stream("radio_phonk", true); add_child(music)
	_build_ui()

func _build_ui() -> void:
	ui = CanvasLayer.new(); ui.layer = 8; add_child(ui); ui.visible = false
	tablet = ColorRect.new(); tablet.set_anchors_preset(Control.PRESET_FULL_RECT); tablet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm = ShaderMaterial.new(); sm.shader = Shader.new()
	sm.shader.code = "shader_type canvas_item; uniform sampler2D s : hint_screen_texture, filter_linear; float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898,78.233)))*43758.5453); } void fragment(){ vec2 uv = SCREEN_UV; uv.x += sin(uv.y*300.0+TIME*20.0)*0.0015; vec3 c = texture(s, uv).rgb; float l = dot(c, vec3(0.3,0.59,0.11)); c = mix(c, vec3(l)*vec3(0.75,1.0,0.8), 0.6); c = mix(c, vec3(h(uv*vec2(640.0,360.0)+TIME)), 0.13); c *= 0.85 + 0.15*sin(uv.y*900.0); float v = smoothstep(0.9, 0.3, length(uv-0.5)); COLOR = vec4(c*mix(0.5,1.2,v), 1.0); }"
	tablet.material = sm; tablet.visible = false; ui.add_child(tablet)
	lbl_time = g.hud._label("12 AM", 40, Color(1, 1, 1)); lbl_time.anchor_left = 1; lbl_time.anchor_right = 1; lbl_time.offset_left = -300; lbl_time.offset_right = -30; lbl_time.offset_top = 24; lbl_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; ui.add_child(lbl_time)
	lbl_power = g.hud._label("", 24, Color(1, 1, 1)); lbl_power.position = Vector3(30, 0, 0) if false else Vector2(30, 0); lbl_power.anchor_top = 1; lbl_power.anchor_bottom = 1; lbl_power.offset_top = -90; ui.add_child(lbl_power)
	lbl_cam = g.hud._label("", 30, Color(1, 1, 1)); lbl_cam.position = Vector2(40, 30); ui.add_child(lbl_cam)
	lbl_help = g.hud._label("", 17, Color(1, 1, 1, 0.8)); lbl_help.anchor_left = 0.5; lbl_help.anchor_right = 0.5; lbl_help.offset_left = -500; lbl_help.offset_right = 500; lbl_help.anchor_top = 1; lbl_help.anchor_bottom = 1; lbl_help.offset_top = -40; lbl_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ui.add_child(lbl_help)
	boss_lbl = g.hud._label("LAITH-BOT  ·  PHONK OVERLORD", 26, Color(1, 0.3, 0.4)); boss_lbl.anchor_left = 0.5; boss_lbl.anchor_right = 0.5; boss_lbl.offset_left = -400; boss_lbl.offset_right = 400; boss_lbl.offset_top = 30; boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ui.add_child(boss_lbl)
	boss_bar = ProgressBar.new(); boss_bar.anchor_left = 0.5; boss_bar.anchor_right = 0.5; boss_bar.offset_left = -400; boss_bar.offset_right = 400; boss_bar.offset_top = 70; boss_bar.offset_bottom = 92; boss_bar.max_value = BOSS_MAX; boss_bar.show_percentage = false
	var fg = StyleBoxFlat.new(); fg.bg_color = Color(0.9, 0.1, 0.25); var bg = StyleBoxFlat.new(); bg.bg_color = Color(0, 0, 0, 0.6)
	boss_bar.add_theme_stylebox_override("fill", fg); boss_bar.add_theme_stylebox_override("background", bg); ui.add_child(boss_bar)
	boss_bar.visible = false; boss_lbl.visible = false

# ------------------------------------------------------------------ enter / exit
func enter() -> void:
	if not built: _build()
	env.ambient_light_energy = 0.12
	mode = "night"; hour = 0.0; power = 100.0; doors = [false, false]; lights_on = [false, false]; cam_up = false; cam_yaw = 0.0; t = 0.0
	for d in door_nodes: d.position.y = 4.4
	for b in bots: b.n.queue_free()
	bots.clear()
	for spec in [["glenn", "stage", ["stage", "dining", "prize", "whall", "wdoor"], 0], ["laith", "stage", ["stage", "dining", "kitchen", "ehall", "edoor"], 1], ["gator", "stage", ["stage", "dining", "whall", "wdoor"], 0]]:
		var h = HumanS.new(); root.add_child(h); h.setup({"robot": spec[0], "scale": 1.15})
		var b = {"n": h, "path": spec[2], "i": 0, "t": randf_range(3, 6), "side": spec[3], "door_t": 0.0, "name": spec[0]}
		bots.append(b); _place(b)
	g.mode = "fnag"
	g.P.h.hide_model(true); g.body.process_mode = Node.PROCESS_MODE_DISABLED
	g.cam.environment = env; g.E.enter_interior()
	g.au.set_radio(false); g.hud.visible = false; g.hud.prompt(""); g.hud.minimal = true
	ui.visible = true; boss_bar.visible = false; boss_lbl.visible = false
	amb.play(); amb.volume_db = -10
	g.au.sfx("slam", null, 2.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_banner("12:00 AM", "The doors locked behind you. You're the night guard now.\nSurvive until 6 AM.")

func _banner(a: String, b: String) -> void:
	g.hud.visible = true; g.hud.center(a, b, Color(1, 0.4, 0.9), 4.0, false)

func leave(msg := "") -> void:
	mode = ""
	for b in bots: b.n.queue_free()
	bots.clear()
	for m in minions: m.n.queue_free()
	minions.clear()
	for p in projectiles: p.n.queue_free()
	projectiles.clear()
	for r in rings: r.n.queue_free()
	rings.clear()
	if boss: boss.queue_free(); boss = null
	if laser: laser.visible = false
	music.stop(); amb.stop(); ui.visible = false
	g.cam.environment = null; g.E.exit_interior()
	g.body.process_mode = Node.PROCESS_MODE_INHERIT
	g.body.global_position = entrance + Vector3(0, 0.5, 6); g.body.velocity = Vector3.ZERO
	g.P.h.hide_model(false); g.hud.visible = true; g.hud.minimal = false; g.mode = "play"
	for l in strobe: l.light_color = Color(1, 0.4, 0.9)
	if msg != "": g.hud.center("", msg, Color(1, 1, 1), 3.5)
	g.ai.populate(true)

func _place(b) -> void:
	var room = b.path[b.i]; var p = ROOMS[room]
	var off = Vector3(-2.5 + bots.find(b) * 2.5, 0, 0) if room in ["stage", "dining"] else Vector3.ZERO
	b.n.position = p + off; b.n.yaw = PI if room == "stage" else atan2(-p.x, -p.z)

# ------------------------------------------------------------------ input
func handle_input(ev: InputEvent) -> void:
	if mode == "night":
		if ev is InputEventMouseMotion: cam_yaw = clampf(cam_yaw - ev.relative.x * 0.003, -1.35, 1.35)
		if ev is InputEventKey and ev.pressed and not ev.echo:
			match ev.physical_keycode:
				KEY_Q: _door(0)
				KEY_E: _door(1)
				KEY_SPACE, KEY_TAB:
					cam_up = not cam_up; g.au.sfx("ticks", null, -6.0)
				KEY_ESCAPE: leave("You broke out through the fire exit. Coward.")
				_:
					var k = ev.physical_keycode - KEY_1
					if cam_up and k >= 0 and k < CAMS.size(): cam_i = k; g.au.sfx("static", null, -14.0)
	elif mode == "jumpscare" or mode == "won":
		if ev is InputEventKey and ev.pressed:
			if ev.physical_keycode == KEY_R and mode == "jumpscare": enter()
			elif ev.physical_keycode in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE]: leave()

func _door(i: int) -> void:
	if power <= 0.0: return
	doors[i] = not doors[i]; g.au.sfx("lclose" if doors[i] else "lopen", null, -2.0)

# ------------------------------------------------------------------ per frame
func tick(dt: float) -> void:
	if mode == "": return
	t += dt
	if mode == "night": _night(dt)
	elif mode == "jumpscare": _jumpscare(dt)
	elif mode == "boss": _boss(dt)

func _night(dt: float) -> void:
	hour += dt / 42.0
	lights_on = [Input.is_key_pressed(KEY_A) and power > 0.0, Input.is_key_pressed(KEY_D) and power > 0.0]
	var usage = 1 + int(doors[0]) + int(doors[1]) + int(lights_on[0]) + int(lights_on[1]) + int(cam_up)
	power = max(0.0, power - dt * usage * 0.105)
	if power <= 0.0:
		doors = [false, false]; cam_up = false; office_light.light_energy = 0.0
		if not has_meta("blackout"): set_meta("blackout", t); g.au.sfx("alarm", null, -4.0)
		if t - get_meta("blackout") > 6.0: _scare(bots[0])
	for i in 2:
		door_nodes[i].position.y = lerpf(door_nodes[i].position.y, 1.3 if doors[i] else 4.4, dt * 12.0)
		door_lights[i].light_energy = 3.0 if lights_on[i] else 0.0
	# animatronic AI
	var level = 3 + int(hour * 3.0)
	for b in bots:
		var room = b.path[b.i]
		if room.ends_with("door"):
			b.door_t += dt
			var closed = doors[0] if room == "wdoor" else doors[1]
			if closed and b.door_t > 4.0:
				b.i = 1; b.door_t = 0.0; _place(b); g.au.sfx("lopen", null, -12.0, 0.6)
			elif not closed and b.door_t > (3.2 if not cam_up else 1.2): _scare(b); return
			continue
		b.t -= dt
		if b.t <= 0.0:
			b.t = 4.97
			if randi() % 20 < level:
				b.i = min(b.i + 1, b.path.size() - 1); b.door_t = 0.0; _place(b)
				if cam_up and CAMS[cam_i][2] == room: g.au.sfx("static", null, -6.0)
	for b in bots: b.n.tick(dt, g.cam.global_position)
	# camera
	if cam_up:
		var c = CAMS[cam_i]; g.cam.global_position = PZ + c[1]
		var tgt = PZ + ROOMS[c[2]] + Vector3(0, 1.2, 0); g.cam.look_at(tgt)
		g.cam.fov = 70
		lbl_cam.text = c[0] + "\n" + " · ".join(PackedStringArray(range(CAMS.size()).map(func(i): return str(i + 1)))) + "   (number keys)"
	else:
		g.cam.global_position = PZ + Vector3(0, 1.45, -0.6); g.cam.rotation = Vector3(-0.05, cam_yaw + PI, 0)
		g.cam.fov = 75
		lbl_cam.text = ""
	tablet.visible = cam_up
	var hh = int(hour); lbl_time.text = "%d AM\nNIGHT 1" % (12 if hh == 0 else hh)
	lbl_power.text = "POWER  %d%%\nUSAGE  %s" % [int(power), "█".repeat(usage)]
	lbl_help.text = "Mouse look · Q / E doors · hold A / D door lights · SPACE cameras · 1-6 switch cam · Esc run away"
	if hour >= 6.0: _win_night()

func _scare(b) -> void:
	mode = "jumpscare"; scare_bot = b; scare_t = 0.0; cam_up = false; tablet.visible = false
	b.n.position = PZ - PZ + Vector3(0, 0, 0.6)
	g.au.sfx("scream1", null, 8.0); g.au.sfx("scream2", null, 4.0)

func _jumpscare(dt: float) -> void:
	scare_t += dt
	var b = scare_bot
	g.cam.global_position = PZ + Vector3(0, 1.45, -0.6); g.cam.rotation = Vector3(0, PI, 0)
	b.n.position = Vector3(0, -0.4 - sin(scare_t * 30.0) * 0.05, -0.6 + 0.85 - min(scare_t * 4.0, 0.25))
	b.n.yaw = PI; b.n.tick(dt, g.cam.global_position)
	g.cam.rotation += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.03 * max(0.0, 1.2 - scare_t)
	if scare_t > 1.4 and scare_t < 1.5:
		g.hud.visible = true; g.hud.center("GAME OVER", "%s-BOT got you.   R = try again · Esc = leave" % b.name.to_upper(), Color(1, 0.2, 0.3), 30.0, true)

func _win_night() -> void:
	mode = "won"
	g.au.sfx("passed", null, 4.0)
	_banner("6:00 AM", "You survived the night!   ...wait. The power just went out.")
	await get_tree().create_timer(4.5).timeout
	_start_boss()

# ------------------------------------------------------------------ FINAL NIGHT: LAITH-BOT boss
func _start_boss() -> void:
	mode = "boss"; phase = 1; boss_hp = BOSS_MAX; atk_t = 3.0; t = 0.0
	for b in bots: b.n.queue_free()
	bots.clear()
	ui.visible = true; lbl_time.text = "FINAL NIGHT"; lbl_power.text = ""; lbl_cam.text = ""; lbl_help.text = "Shoot him (RMB aim, LMB fire, 1/2/3 weapons) · SPACE jump the shockwaves & laser · Shift sprint"
	boss_bar.visible = true; boss_lbl.visible = true
	boss = HumanS.new(); root.add_child(boss); boss.setup({"robot": "laith", "scale": 3.0}); boss.position = Vector3(0, 1.0, 50); boss.yaw = PI
	g.mode = "play"; g.hud.visible = true; g.hud.minimal = false
	env.ambient_light_energy = 0.35
	g.body.process_mode = Node.PROCESS_MODE_INHERIT; g.body.global_position = PZ + Vector3(0, 0.3, 26); g.body.velocity = Vector3.ZERO
	g.P.h.hide_model(false); g.P.h.yaw = 0.0; g.cam_yaw = PI; g.cam_pitch = 0.2
	g.P.ammo.rifle = max(g.P.ammo.rifle, 400); g.P.ammo.pistol = max(g.P.ammo.pistol, 120); g.equip("rifle")
	g.P.hp = 100.0; g.P.armor = 100.0
	office_light.light_energy = 0.0
	music.volume_db = -6; music.play(); amb.stop()
	if laser == null:
		laser = MeshInstance3D.new(); var cm = CylinderMesh.new(); cm.top_radius = 0.12; cm.bottom_radius = 0.12; cm.height = 40.0; laser.mesh = cm
		var lm = StandardMaterial3D.new(); lm.albedo_color = Color(1, 0.05, 0.1); lm.emission_enabled = true; lm.emission = Color(1, 0.05, 0.1); lm.emission_energy_multiplier = 8.0; lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		laser.material_override = lm; root.add_child(laser)
	laser.visible = false
	g.hud.center("LAITH-BOT", "\"bro you thought the night was OVER?\"", Color(1, 0.25, 0.35), 4.0, true)
	g.hud.say("Laith-Bot", "PHONK. MODE. ACTIVATED.")

func boss_ray(a: Vector3, b: Vector3) -> Dictionary:
	# returns hit position if the shot ray passes through the boss (or a minion)
	if mode != "boss": return {}
	var targets = []
	if boss: targets.append([boss, 1.1 * boss.scale.x * 0.5, 2.0 * boss.scale.x])
	for m in minions: targets.append([m.n, 0.4, 1.8])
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
				var tw = create_tween(); tw.tween_property(boss, "scale", Vector3.ONE * 3.7, 1.5)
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
	# strobe lights in phonk mode
	var beat = fmod(t * 132.0 / 60.0, 1.0)
	for i in strobe.size():
		var l = strobe[i]
		if phase == 3: l.light_color = Color(1, 0.05, 0.2) if (int(t * 4.4) + i) % 2 == 0 else Color(0.1, 0.3, 1.0); l.light_energy = 0.4 + (1.0 - beat) * 3.0
		elif phase == 2: l.light_color = Color(1, 0.3, 0.6); l.light_energy = 1.0
	# movement: hover-stomp toward player unless charging
	if charge.has("t"):
		charge.t -= dt
		if charge.t > 0.6: boss.speed = 0.0; boss.flinch_t = 0.0
		else:
			boss.speed = 9.0; boss.position += charge.dir * 26.0 * dt
			if bp.distance_to(pp) < 3.0 * boss.scale.x * 0.4 and not charge.get("hit", false): charge.hit = true; g.hurt_player(25.0); g.body.velocity = charge.dir * 14.0 + Vector3(0, 6, 0); g.shake = 0.8
		if charge.t <= 0.0: charge = {}
	else:
		if dist > 9.0: boss.position += dir * (3.2 if phase < 3 else 4.5) * dt; boss.speed = 3.0
		else: boss.speed = 0.0
	boss.position.x = clampf(boss.position.x, -27.0, 27.0); boss.position.z = clampf(boss.position.z, 22.0, 52.0)
	boss.tick(dt, g.cam.global_position)
	# attacks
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
	# projectiles
	for p in projectiles.duplicate():
		p.t += dt; p.n.position += p.v * dt
		if p.n.global_position.distance_to(pp + Vector3(0, 1.0, 0)) < 0.9: g.hurt_player(9.0); g.au.sfx("punch", pp, -2.0); p.n.queue_free(); projectiles.erase(p)
		elif p.t > 6.0: p.n.queue_free(); projectiles.erase(p)
	# shockwave rings: damage if grounded when the ring passes
	for r in rings.duplicate():
		var old = r.r; r.r += 16.0 * dt; r.n.scale = Vector3(r.r, 1, r.r)
		r.n.material_override.albedo_color.a = clampf(1.0 - r.r / 30.0, 0.0, 1.0)
		var d2 = Vector2(pp.x - r.c.x, pp.z - r.c.z).length()
		if not r.hit and d2 > old - 0.6 and d2 < r.r + 0.6 and g.body.is_on_floor(): r.hit = true; g.hurt_player(14.0); g.body.velocity += Vector3(0, 5, 0)
		if r.r > 30.0: r.n.queue_free(); rings.erase(r)
	# laser sweep (jump over it)
	if laser_on:
		laser_ang += dt * 1.25 * (1.0 if phase == 3 else 0.8)
		var ld = Vector3(sin(laser_ang), 0, cos(laser_ang))
		laser.position = boss.position + Vector3(0, 1.0, 0) + ld * 20.0; laser.rotation = Vector3(PI / 2, laser_ang, 0)
		var rel = pp - (root.global_position + boss.position); rel.y = 0
		var side = rel.dot(Vector3(ld.z, 0, -ld.x))
		if abs(side) < 0.5 and rel.dot(ld) > 0.0 and pp.y - PZ.y < 0.9 and not has_meta("laser_cd"): set_meta("laser_cd", 1); g.hurt_player(20.0); get_tree().create_timer(0.6).timeout.connect(func(): remove_meta("laser_cd"))
	# minions chase & punch
	for m in minions:
		var mp = m.n.global_position; var md = pp - mp; md.y = 0
		var ml = md.length(); md = md.normalized()
		if ml > 1.3: m.n.position += md * 4.6 * dt; m.n.speed = 4.6
		else:
			m.n.speed = 0.0; m.cd -= dt
			if m.cd <= 0.0: m.cd = 1.0; m.n.do_punch(); g.hurt_player(6.0); g.au.sfx("punch", mp, -3.0)
		m.n.yaw = atan2(md.x, md.z); m.n.tick(dt, g.cam.global_position)
	if pp.y < PZ.y - 10.0: g.body.global_position = PZ + Vector3(0, 0.5, 26)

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
	g.au.sfx("growl", boss.global_position, 4.0)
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
		var h = HumanS.new(); root.add_child(h); h.setup({"robot": "glenn", "scale": 1.1})
		h.position = boss.position + Vector3(randf_range(-6, 6), -1.0, randf_range(-3, 3)); h.position.y = 0.0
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
	g.hud.center("LAITH-BOT DEFEATED", "+$10,000   ·   press ENTER to leave the Pizzaplex", Color(1, 0.82, 0.25), 30.0, true)
	g.hud.feed("bro why did my robot clone have a LASER", "laith")
	g.save.pizzaplex = true; g.write_save()
	await get_tree().create_timer(2.5).timeout
	if is_instance_valid(b): b.queue_free()
