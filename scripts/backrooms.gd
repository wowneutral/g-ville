extends Node3D
## The Backrooms: Levels 0-30, streamed as infinite deterministic chunks. Lore from backrooms-wiki.wikidot.com.
## Core: level loading, chunk streaming, light pool, sanity + almond water, exits, entities, swimming, HUD.

const Kit = preload("res://scripts/br/kit.gd")
const LA = preload("res://scripts/br/levels_a.gd")
const LB = preload("res://scripts/br/levels_b.gd")
const ENT = preload("res://scripts/br/entities.gd")
const BASE = Vector3(0, -800, 0)
var g
var active = false
var loading = false
var level = 0
var cfg = {}
var gen
var chunks = {}
var exits = []        # [pos, target, radius, label]
var items = []        # {pos, node, type}
var light_pts = []    # [pos, color, energy]
var lights = []
var env: Environment
var hum: AudioStreamPlayer
var amb2: AudioStreamPlayer
var overlay: ColorRect
var return_pos = Vector3.ZERO
var t = 0.0
var sanity = 100.0
var bottles = 0
var entities = []
var ent_t = 0.0
var flash: SpotLight3D
var flash_on = false
var swim = false
var stream_t = 0.0
var hud_lbl: Label
var transition_t = 0.0
var visited = {}
var rain: GPUParticles3D
var scare_e = null
var scare_t = 0.0

func setup(game) -> void:
	g = game
	Kit.noise_tex = g.W.noise_tex; Kit.noise_nrm = g.W.noise_nrm
	RenderingServer.global_shader_parameter_add("br_flicker", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)
	env = Environment.new()
	for i in 10:
		var l = OmniLight3D.new(); l.omni_range = 10.0; l.light_energy = 1.4; l.shadow_enabled = i < 3; l.omni_attenuation = 1.2; l.visible = false; add_child(l); lights.append(l)
	hum = AudioStreamPlayer.new(); add_child(hum)
	amb2 = AudioStreamPlayer.new(); add_child(amb2)
	overlay = ColorRect.new(); overlay.set_anchors_preset(Control.PRESET_FULL_RECT); overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm = ShaderMaterial.new(); sm.shader = Shader.new()
	sm.shader.code = """shader_type canvas_item;
uniform sampler2D s : hint_screen_texture, filter_linear;
uniform float amount = 0.0;
uniform float censor = 0.0;
uniform float under = 0.0;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment(){
	vec2 uv = SCREEN_UV;
	float wob = sin(uv.y * 180.0 + TIME * 25.0) * 0.0006 * (1.0 + amount * 10.0) + under * sin(uv.y * 20.0 + TIME * 2.0) * 0.004;
	float ca = 0.0012 + amount * 0.012;
	vec3 c = vec3(texture(s, uv + vec2(wob + ca, 0)).r, texture(s, uv + vec2(wob, 0)).g, texture(s, uv - vec2(ca - wob, 0)).b);
	float n = h(uv * vec2(960.0, 540.0) + fract(TIME) * 100.0);
	c = mix(c, vec3(n), 0.045 + amount * 0.5);
	c = mix(c, vec3(n * 0.9 + 0.1), censor);
	float vig = smoothstep(1.0, 0.3, length(uv - 0.5));
	c *= mix(0.45, 1.0, vig);
	c = mix(c, c * vec3(0.4, 0.75, 0.85), under);
	COLOR = vec4(c, 1.0);
}"""
	overlay.material = sm; overlay.visible = false
	g.hud.add_child(overlay); g.hud.move_child(overlay, 0)
	hud_lbl = g.hud._label("", 18, Color(1, 1, 0.85)); hud_lbl.position = Vector2(28, 230); g.hud.root.add_child(hud_lbl); hud_lbl.visible = false
	flash = SpotLight3D.new(); flash.spot_range = 26.0; flash.spot_angle = 26.0; flash.light_energy = 0.0; flash.light_color = Color(1, 0.95, 0.85); flash.shadow_enabled = true; add_child(flash)
	if g.save.has("br_visited"): visited = g.save.br_visited

# ------------------------------------------------------------------ enter / leave / level change
func enter(from: Vector3, lvl = 0) -> void:
	if not active:
		return_pos = from
		g.E.enter_interior(); g.au.set_radio(false)
		if g.wanted > 0: g.set_wanted(0)
		g.equip("fists")   # no guns in the Backrooms
		overlay.visible = true; hud_lbl.visible = true; g.hud.minimal = true
		sanity = 100.0
		g.hud.feed("guys glenn just fell through the floor at %s and hasn't come back" % g.W.district_at(from).capitalize(), "laith")
	active = true
	load_level(lvl)

func load_level(n: int) -> void:
	g.au.sfx("static", null, -4.0); g.au.sfx("whoosh", null, -2.0, 0.6)
	g.hud.flash(Color(1, 1, 0.85), 1.0)
	# let the white flash actually reach the screen before the heavy work
	loading = true
	await get_tree().process_frame; await get_tree().process_frame
	loading = false
	_clear()
	level = n; t = 0.0; ent_t = 0.0
	gen = LA if n <= 10 else LB
	cfg = gen.config(n)
	_apply_env()
	flash_on = cfg.get("amb_e", 0.4) < 0.25 and not cfg.get("no_flashlight", false)
	var sp: Vector3 = BASE + cfg.get("spawn", Vector3(2, 0.2, 2))
	g.body.global_position = sp; g.body.velocity = Vector3.ZERO
	_stream(sp, true)
	g.cam.global_position = sp + Vector3(0, 1.6, 3)
	visited[str(n)] = true; g.save.br_visited = visited; g.save.br_max = max(int(g.save.get("br_max", 0)), n); g.write_save()
	g.hud.center("LEVEL %d" % n, "\"%s\"\n%s" % [cfg.name, cfg.get("tip", "")], cfg.get("title_col", Color(0.95, 0.9, 0.6)), 5.5, false)
	hum.stream = g.au._stream(cfg.get("amb", "hum"), true); hum.volume_db = cfg.get("amb_db", -8.0); hum.pitch_scale = cfg.get("amb_pitch", 1.0); hum.play()
	if cfg.has("amb2"): amb2.stream = g.au._stream(cfg.amb2, true); amb2.volume_db = cfg.get("amb2_db", -14.0); amb2.pitch_scale = cfg.get("amb2_pitch", 1.0); amb2.play()
	else: amb2.stop()
	if rain: rain.queue_free(); rain = null
	if cfg.get("rain", false): _make_rain()

func _apply_env() -> void:
	env.background_mode = Environment.BG_COLOR; env.background_color = cfg.get("bg", Color(0.02, 0.02, 0.02))
	if cfg.has("sky_top"):
		var sky = Sky.new(); var pm = ProceduralSkyMaterial.new()
		pm.sky_top_color = cfg.sky_top; pm.sky_horizon_color = cfg.get("sky_hor", cfg.sky_top); pm.ground_horizon_color = cfg.get("sky_hor", cfg.sky_top); pm.ground_bottom_color = cfg.get("bg", Color.BLACK)
		pm.sun_angle_max = 0.0 if not cfg.get("sun", false) else 30.0; sky.sky_material = pm; env.sky = sky; env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_sky_contribution = 0.0; env.ambient_light_color = cfg.get("amb_col", Color(0.8, 0.75, 0.5)); env.ambient_light_energy = cfg.get("amb_e", 0.4)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = cfg.get("exposure", 1.0)
	env.fog_enabled = true; env.fog_light_color = cfg.get("fog_col", Color(0.5, 0.45, 0.3)); env.fog_density = cfg.get("fog", 0.02); env.fog_sky_affect = 0.3
	env.volumetric_fog_enabled = cfg.get("vfog", 0.0) > 0.0 and g.E.quality >= 2; env.fog_density = cfg.get("fog", 0.02) + (cfg.get("vfog", 0.0) * 0.6 if g.E.quality < 2 else 0.0); env.volumetric_fog_density = cfg.get("vfog", 0.0); env.volumetric_fog_albedo = cfg.get("fog_col", Color(0.5, 0.45, 0.3)); env.volumetric_fog_length = 64.0
	env.ssao_enabled = g.E.quality >= 2; env.ssao_intensity = 2.4; env.ssao_radius = 1.4
	env.ssr_enabled = cfg.get("ssr", true) and g.E.quality >= 2; env.ssr_max_steps = 32
	env.glow_enabled = true; env.glow_intensity = 0.55; env.glow_bloom = 0.0; env.glow_hdr_threshold = 1.0
	env.adjustment_enabled = true; env.adjustment_saturation = cfg.get("sat", 0.9); env.adjustment_contrast = 1.06
	g.cam.environment = env
	var sun = cfg.get("dir_light", null)
	if sun != null:
		if not has_node("Sun"):
			var d = DirectionalLight3D.new(); d.name = "Sun"; d.shadow_enabled = true; d.directional_shadow_max_distance = 120.0; add_child(d)
		var dl: DirectionalLight3D = get_node("Sun"); dl.visible = true; dl.light_color = sun[0]; dl.light_energy = sun[1]; dl.rotation_degrees = Vector3(-50, 30, 0)
	elif has_node("Sun"): get_node("Sun").visible = false
	g.body.floor_max_angle = deg_to_rad(55)

func leave(reason = "") -> void:
	active = false; scare_e = null
	if g.mode == "fnag" and (g.pz == null or g.pz.mode == ""): g.mode = "play"
	_clear()
	for e in entities: e.node.queue_free()
	entities.clear()
	g.cam.environment = null; g.E.exit_interior(); g.hud.minimal = false
	for l in lights: l.visible = false
	hum.stop(); amb2.stop(); overlay.visible = false; hud_lbl.visible = false; flash.light_energy = 0.0
	if rain: rain.queue_free(); rain = null
	if has_node("Sun"): get_node("Sun").visible = false
	var p = return_pos
	var ne = g.W.nearest_edge(p, true)
	if not ne.is_empty():
		var e = g.W.edges[ne.e]; var A = g.W.node_pos(int(e.a)); var d = g.W.edge_dir(e)
		p = A + d * ne.t + Vector3(-d.z, 0, d.x) * (float(e.w) * 0.5 + 1.7) * (1.0 if ne.d > 0 else -1.0)
	g.body.global_position = p + Vector3(0, 1.0, 0); g.body.velocity = Vector3.ZERO
	g.hud.flash(Color(1, 1, 1), 0.9)
	match reason:
		"caught":
			g.P.hp = 25.0; g.hud.center("YOU WOKE UP", "...on a Gainesville sidewalk. Was any of that real?", Color(1, 0.4, 0.3), 4.5, true)
		"escape":
			g.add_money(25000); g.hud.center("YOU ESCAPED THE BACKROOMS", "Level 30 → the Frontrooms.  +$25,000", Color(0.6, 1, 0.6), 6.0, true)
			g.save.br_escaped = true; g.write_save()
		_:
			g.hud.center("BACK IN GAINESVILLE", "", Color(1, 1, 1), 3.0, true)
	g.ai.populate(true)

func _clear() -> void:
	for k in chunks: chunks[k].queue_free()
	chunks.clear(); exits.clear(); items.clear(); light_pts.clear()
	for e in entities: e.node.queue_free()
	entities.clear()

# ------------------------------------------------------------------ streaming
func _ckey(p: Vector3) -> Vector2i:
	var S = cfg.get("chunk", 32.0)
	return Vector2i(floori((p.x - BASE.x) / S), floori((p.z - BASE.z) / S))

func _stream(p: Vector3, force = false) -> void:
	var S = cfg.get("chunk", 32.0); var R = cfg.get("radius", 2)
	var c = _ckey(p); var want = {}
	var limit = cfg.get("bounds", null)   # Rect2i in chunk coords for finite levels
	for dx in range(-R, R + 1):
		for dz in range(-R, R + 1):
			var k = Vector2i(c.x + dx, c.y + dz)
			if limit != null and not limit.has_point(k): continue
			want[k] = true
	var built = 0
	for k in chunks.keys():
		if not want.has(k):
			chunks[k].queue_free(); chunks.erase(k)
			exits = exits.filter(func(e): return e[4] != k); items = items.filter(func(i): return i.k != k); light_pts = light_pts.filter(func(l): return l[3] != k)
	# build nearest first, a couple per frame unless forced
	var order = want.keys(); order.sort_custom(func(a, b): return (a - c).length_squared() < (b - c).length_squared())
	for k in order:
		if chunks.has(k): continue
		# entering a level only builds the chunk you land in; the rest stream in over the next frames (no freeze)
		if built >= (1 if force else 2): break
		var n = Node3D.new(); n.position = BASE + Vector3(k.x * S, 0, k.y * S); add_child(n)
		chunks[k] = n
		var ctx = {"k": k, "S": S, "rng": RandomNumberGenerator.new(), "lights": [], "exits": [], "items": [], "level": level, "br": self}
		ctx.rng.seed = hash(Vector3i(k.x, k.y, level * 7919 + 13))
		gen.build(level, n, ctx)
		for l in ctx.lights: light_pts.append([n.position + l[0], l[1], l[2], k])
		for e in ctx.exits: exits.append([n.position + e[0], e[1], e[2], e[3], k])
		for it in ctx.items:
			var node = _item_node(it[1]); n.add_child(node); node.position = it[0]
			items.append({"pos": n.position + it[0], "node": node, "type": it[1], "k": k})
		built += 1

func _item_node(type: String) -> Node3D:
	var n = Node3D.new()
	if type == "almond":
		var b = _bottle(); n.add_child(b)
		var l = OmniLight3D.new(); l.light_color = Color(0.95, 0.9, 0.7); l.light_energy = 0.35; l.omni_range = 1.6; l.position.y = 0.3; n.add_child(l)
	return n

static func _bottle() -> Node3D:
	var n = Node3D.new()
	var glass = StandardMaterial3D.new(); glass.albedo_color = Color(0.95, 0.97, 1.0, 0.35); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glass.roughness = 0.05; glass.metallic = 0.0; glass.refraction_enabled = false
	var water = StandardMaterial3D.new(); water.albedo_color = Color(0.96, 0.93, 0.82, 0.75); water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; water.roughness = 0.1
	var cm = CylinderMesh.new(); cm.top_radius = 0.035; cm.bottom_radius = 0.038; cm.height = 0.2; cm.radial_segments = 16
	var b = MeshInstance3D.new(); b.mesh = cm; b.material_override = glass; b.position.y = 0.1; n.add_child(b)
	var wm = CylinderMesh.new(); wm.top_radius = 0.032; wm.bottom_radius = 0.035; wm.height = 0.15; wm.radial_segments = 16
	var w = MeshInstance3D.new(); w.mesh = wm; w.material_override = water; w.position.y = 0.08; n.add_child(w)
	var neck = CylinderMesh.new(); neck.top_radius = 0.014; neck.bottom_radius = 0.034; neck.height = 0.05
	var nk = MeshInstance3D.new(); nk.mesh = neck; nk.material_override = glass; nk.position.y = 0.225; n.add_child(nk)
	var cap = CylinderMesh.new(); cap.top_radius = 0.016; cap.bottom_radius = 0.016; cap.height = 0.022
	var cp = MeshInstance3D.new(); cp.mesh = cap; cp.material_override = Kit.flat(Color(0.85, 0.8, 0.6), 0.5); cp.position.y = 0.26; n.add_child(cp)
	var lab = Label3D.new(); lab.text = "ALMOND\nWATER"; lab.font_size = 22; lab.pixel_size = 0.0016; lab.modulate = Color(0.45, 0.3, 0.12); lab.position = Vector3(0, 0.11, 0.04); lab.outline_size = 0; n.add_child(lab)
	var lab2 = lab.duplicate(); lab2.rotation.y = PI; lab2.position.z = -0.04; n.add_child(lab2)
	return n

func _make_rain() -> void:
	rain = GPUParticles3D.new(); rain.amount = 3000; rain.lifetime = 1.2; rain.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	var pm = ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(25, 0.5, 25); pm.direction = Vector3(0, -1, 0); pm.initial_velocity_min = 16; pm.initial_velocity_max = 20; pm.gravity = Vector3(0, -9, 0)
	rain.process_material = pm
	var qm = QuadMesh.new(); qm.size = Vector2(0.015, 0.5); var m = StandardMaterial3D.new(); m.albedo_color = Color(0.7, 0.75, 0.8, 0.35); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = m; rain.draw_pass_1 = qm; add_child(rain)

# ------------------------------------------------------------------ per frame
func tick(dt: float) -> void:
	if not active or loading or gen == null: return
	t += dt
	if scare_e != null:   # jumpscare: it's in your face, then you wake up back in Gainesville
		scare_t += dt
		var cam = g.cam; var f = -cam.global_transform.basis.z; f.y = 0; f = f.normalized()
		var n: Node3D = scare_e.node
		var hh = 1.75 if not scare_e.get("crawl", false) else 1.0
		if n.has_method("do_scare"): hh = 1.6 * n.scale.y * n.model.scale.y * (0.62 if n.monster == "hound" else 1.0)
		if scare_t <= dt * 1.5 and n.has_method("do_scare"): n.do_scare()
		n.global_position = cam.global_position + f * lerpf(1.6, 0.5, clampf(scare_t * 6.0, 0.0, 1.0)) - Vector3(0, hh, 0)
		n.rotation.y = atan2(-f.x, -f.z)
		if n.has_method("tick"): n.speed = 0.0; n.tick(dt, cam.global_position)
		cam.rotation += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.03 * max(0.0, 1.2 - scare_t)
		g.hud.flash(Color(1, 1, 1), 0.3 if scare_t < 0.07 else 0.0)
		overlay.material.set_shader_parameter("amount", 1.0)
		if scare_t > 1.4: scare_e = null; leave("caught")
		return
	var p = g.body.global_position
	stream_t -= dt
	if stream_t <= 0.0: stream_t = 0.05; _stream(p)
	if rain: rain.global_position = p + Vector3(0, 14, 0)
	# lights: flicker + pool nearest
	var fl = 1.0
	if cfg.get("flicker", 0.0) > 0.0:
		var ph = fmod(t * 6.1, 1.0); fl = 0.15 if ph < cfg.flicker * 0.12 else 1.0
		if cfg.get("blackouts", false) and fmod(t, 47.0) > 41.0: fl = 0.0
	RenderingServer.global_shader_parameter_set("br_flicker", fl)
	light_pts.sort_custom(func(a, b): return a[0].distance_squared_to(p) < b[0].distance_squared_to(p))
	for i in lights.size():
		var l = lights[i]
		if i < light_pts.size() and light_pts[i][0].distance_to(p) < 40.0:
			l.visible = true; l.global_position = light_pts[i][0]; l.light_color = light_pts[i][1]
			var fk = fl if (i % 3 != 1) else lerpf(fl, 1.0, 0.5)
			l.light_energy = light_pts[i][2] * fk; l.omni_range = cfg.get("light_range", 9.0)
		else: l.visible = false
	# flashlight (L)
	if Input.is_key_pressed(KEY_L) and not get_meta("lheld", false): flash_on = not flash_on; g.au.sfx("door", null, -12.0, 2.5)
	set_meta("lheld", Input.is_key_pressed(KEY_L))
	var fe = 0.0
	if flash_on and not cfg.get("no_flashlight", false): fe = cfg.get("flash_e", 3.0) * (0.3 if randf() < 0.01 else 1.0)
	flash.light_energy = fe
	flash.global_transform = g.cam.global_transform.translated_local(Vector3(0.3, -0.2, 0))
	# gravity / swimming
	var water_y = cfg.get("water_y", -1e9) + BASE.y
	swim = p.y < water_y - 0.6
	if swim:
		g.body.velocity.y = lerpf(g.body.velocity.y, (Input.get_action_strength("jump") * 3.0 - (1.6 if Input.is_key_pressed(KEY_CTRL) else 0.0)) + 0.4, dt * 3.0)
		g.body.velocity.x *= 0.96; g.body.velocity.z *= 0.96
	elif cfg.get("gravity", 1.0) < 1.0 and not g.body.is_on_floor():
		g.body.velocity.y += 15.0 * dt * (1.0 - cfg.gravity)
	if cfg.get("gravity", 1.0) < 1.0 and Input.is_action_just_pressed("jump") and g.body.is_on_floor(): g.body.velocity.y = 9.5
	overlay.material.set_shader_parameter("under", 1.0 if g.cam.global_position.y < water_y else 0.0)
	if g.cam.global_position.y < water_y:
		env.fog_light_color = Color(0.02, 0.1, 0.12); env.fog_density = clampf(0.04 + (water_y - g.cam.global_position.y) * 0.002, 0.04, 0.2)
	else:
		env.fog_light_color = cfg.get("fog_col", Color(0.5, 0.45, 0.3)); env.fog_density = cfg.get("fog", 0.02)
	if p.y < BASE.y - cfg.get("kill_y", 60.0): g.body.global_position = BASE + cfg.get("spawn", Vector3(2, 0.5, 2)); g.body.velocity = Vector3.ZERO
	# sanity
	sanity = clampf(sanity - dt * cfg.get("sanity_drain", 0.35) * (2.0 if light_pts.size() == 0 or fl < 0.2 else 1.0), 0.0, 100.0)
	var dist_ent = 1e9
	for e in entities: dist_ent = min(dist_ent, e.node.global_position.distance_to(p))
	var a = clampf((40.0 - sanity) / 40.0, 0.0, 1.0) * 0.4 + clampf(1.0 - dist_ent / 16.0, 0.0, 1.0) * 0.6
	overlay.material.set_shader_parameter("amount", a)
	overlay.material.set_shader_parameter("censor", 0.35 if cfg.get("censor", false) else 0.0)
	if sanity <= 0.0: g.hurt_player(dt * 4.0)
	# items
	for it in items.duplicate():
		if it.node and is_instance_valid(it.node): it.node.rotation.y += dt
		if it.pos.distance_to(p) < 1.3:
			bottles += 1; g.au.sfx("pickup", p, -6.0); g.hud.help("+1 Almond Water  (%d)  — press [E] to drink" % bottles, 2.0)
			if is_instance_valid(it.node): it.node.queue_free()
			items.erase(it)
	if Input.is_action_just_pressed("special") and bottles > 0 and not g.P.h.drinking(): _drink()
	# exits
	for e in exits:
		if e[0].distance_to(p) < e[2]:
			if e[1] == -1: leave("escape"); return
			if e[1] == -2: load_level(randi_range(0, 30)); return
			load_level(e[1]); return
	# entities
	ent_t += dt
	_entities(dt, p)
	var nearest_exit = 1e9
	for e in exits: nearest_exit = min(nearest_exit, e[0].distance_to(p))
	hud_lbl.text = "LEVEL %d · %s\nSANITY %d%%   ALMOND WATER ×%d   [L] flashlight%s" % [level, cfg.name, int(sanity), bottles, ("\nexit nearby…" if nearest_exit < 25.0 else "")]

func _drink() -> void:
	bottles -= 1
	g.P.h.do_drink()
	await get_tree().create_timer(0.7).timeout
	g.au.sfx("pickup", g.body.global_position, -10.0, 0.5)
	sanity = min(100.0, sanity + 45.0); g.P.hp = min(100.0, g.P.hp + 25.0)
	g.hud.help("Sanity restored. Tastes like vanilla and almonds.", 2.0)

func _entities(dt: float, p: Vector3) -> void:
	var types: Array = cfg.get("entities", [])
	# entities show up much sooner now (and one more of them per level)
	if types.size() > 0 and entities.size() < mini(cfg.get("max_ent", 1) + 1, 3) and ent_t > cfg.get("ent_delay", 40.0) * (0.35 if entities.is_empty() else 0.6):
		ent_t = 0.0
		var tp = types[randi() % types.size()]
		var e = ENT.spawn(tp, self, p, cfg)
		if e: entities.append(e); g.hud.help(e.get("warn", "Something is in here with you."), 3.0)
	for e in entities.duplicate():
		var r = ENT.update(e, dt, self, p)
		if r == "caught":
			g.au.sfx("jumpscare", null, 8.0); g.shake = 1.2
			scare_e = e; scare_t = 0.0; if g.mode == "play": g.mode = "fnag"
			return
		elif r == "gone": e.node.queue_free(); entities.erase(e)
