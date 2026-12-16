extends RefCounted
## Backrooms Levels 0-10 (lore: backrooms-wiki.wikidot.com/level-N)

const Kit = preload("res://scripts/br/kit.gd")

static func hf(i: int, j: int, salt: int) -> float: return float(abs(hash(Vector3i(i, j, salt))) % 10000) / 10000.0

static func panel_mat(c: Color, e = 3.2) -> ShaderMaterial:
	var key = "panel_%s_%.1f" % [c.to_html(), e]
	if Kit._mats.has(key): return Kit._mats[key]
	var m = ShaderMaterial.new(); m.shader = Shader.new()
	m.shader.code = "shader_type spatial; global uniform float br_flicker; uniform vec4 col : source_color; uniform float e; void fragment(){ vec2 g = abs(fract(UV * vec2(4.0, 1.0)) - 0.5); float louver = step(0.46, max(g.x, g.y)); ALBEDO = col.rgb; EMISSION = col.rgb * e * br_flicker * (1.0 - louver * 0.6); ROUGHNESS = 0.4; }"
	m.set_shader_parameter("col", c); m.set_shader_parameter("e", e); Kit._mats[key] = m; return m

static func glitch_mat() -> ShaderMaterial:
	if Kit._mats.has("glitch"): return Kit._mats.glitch
	var m = ShaderMaterial.new(); m.shader = Shader.new()
	m.shader.code = "shader_type spatial; render_mode unshaded, cull_disabled; float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898,78.233)))*43758.5453); } void fragment(){ float t = floor(TIME * 18.0); float n = h(floor(UV * vec2(40.0, 60.0)) + t); float band = step(0.8, h(vec2(floor(UV.y * 30.0), t))); ALBEDO = mix(vec3(0.85, 0.78, 0.45), vec3(n), 0.45 + band * 0.4); ALPHA = 0.85 + 0.15 * sin(TIME * 40.0); }"
	Kit._mats.glitch = m; return m

static func exit_chunk(ctx, mod: int, min_r = 2) -> bool:
	var k: Vector2i = ctx.k
	return max(abs(k.x), abs(k.y)) >= min_r and abs(hash(Vector3i(k.x, k.y, ctx.level * 31 + 7))) % mod == 0

static func label3d(root: Node3D, text: String, pos: Vector3, yaw: float, col: Color, size = 64, px = 0.008) -> Label3D:
	var l = Label3D.new(); l.text = text; l.font_size = size; l.pixel_size = px; l.modulate = col; l.position = pos; l.rotation.y = yaw; l.outline_size = 6; l.outline_modulate = Color(0, 0, 0, 0.8)
	root.add_child(l); return l

static func add_exit(B, ctx, wpos: Vector3, target: int, label: String, kind: String, yaw = 0.0) -> void:
	var pos = wpos - B.root.position
	var r = 1.8
	match kind:
		"glitch":
			var d = Vector3(sin(yaw), 0, cos(yaw)); var s = Vector3(d.z, 0, -d.x)
			B.quad(glitch_mat(), pos - s * 1.2, pos + s * 1.2, pos + s * 1.2 + Vector3(0, 2.9, 0), pos - s * 1.2 + Vector3(0, 2.9, 0))
			r = 1.3
		"stairs":
			var m = Kit.pbr("Concrete034", Color(0.7, 0.7, 0.7), 0.5)
			for i in 6: B.box(m, pos + Vector3(0, -0.15 - i * 0.3, i * 0.45), Vector3(2.4, 0.3, 0.45), false)
			B.box(m, pos + Vector3(-1.3, 1.2, 1.2), Vector3(0.2, 3.0, 3.0)); B.box(m, pos + Vector3(1.3, 1.2, 1.2), Vector3(0.2, 3.0, 3.0))
			label3d(B.root, label if label != "" else "EXIT ⬇", pos + Vector3(0, 2.6, -0.1), PI, Color(0.3, 1.8, 0.4))
			var lt = OmniLight3D.new(); lt.light_color = Color(0.3, 1, 0.4); lt.light_energy = 1.5; lt.omni_range = 6.0; lt.position = pos + Vector3(0, 2.4, 0); B.root.add_child(lt)
		"door", "steel", "boiler", "elevator", "hatch", "arch":
			var c = {"door": Color(0.45, 0.32, 0.2), "steel": Color(0.86, 0.86, 0.82), "boiler": Color(0.5, 0.12, 0.1), "elevator": Color(0.6, 0.62, 0.65), "hatch": Color(0.3, 0.28, 0.25), "arch": Color(0.9, 0.9, 0.85)}[kind]
			var m = Kit.flat(c, 0.35 if kind == "elevator" else 0.6, 0.85 if kind in ["steel", "elevator"] else 0.0)
			var d = Vector3(sin(yaw), 0, cos(yaw))
			B.box(m, pos + Vector3(0, 1.1, 0) - d * 0.05, Vector3(1.2, 2.2, 0.08).rotated(Vector3.UP, 0) if abs(d.z) > 0.5 else Vector3(0.08, 2.2, 1.2), false)
			if kind == "elevator": B.box(Kit.flat(Color(0.05, 0.05, 0.05)), pos + Vector3(0, 1.1, 0), Vector3(0.02, 2.2, 0.02), false)
			label3d(B.root, label, pos + Vector3(0, 2.5, 0) + d * 0.1, yaw, Color(1.8, 0.4, 0.3) if kind == "boiler" else Color(0.3, 1.8, 0.4))
			var lt = OmniLight3D.new(); lt.light_color = Color(0.4, 1, 0.5) if kind != "boiler" else Color(1, 0.4, 0.2); lt.light_energy = 1.2; lt.omni_range = 5.0; lt.position = pos + Vector3(0, 2.3, 0) + d * 0.6; B.root.add_child(lt)
		"waves":
			var a = AudioStreamPlayer3D.new(); a.stream = ctx.br.g.au._stream("wind", true); a.unit_size = 4.0; a.max_distance = 60.0; a.volume_db = 6.0; a.pitch_scale = 0.5; a.autoplay = true; a.position = pos + Vector3(0, 1, 0); B.root.add_child(a)
			var m = Kit.pbr("Concrete046", Color(0.3, 0.3, 0.3), 0.5)
			for i in 5: B.box(m, pos + Vector3(0, -0.15 - i * 0.3, i * 0.45), Vector3(2.0, 0.3, 0.45), false)
		"vortex":
			var mi = MeshInstance3D.new(); var tm = TorusMesh.new(); tm.inner_radius = 1.4; tm.outer_radius = 1.8; mi.mesh = tm; mi.material_override = Kit.flat(Color(0.6, 0.9, 1.0), 0.2, 0.0, 4.0); mi.position = pos; mi.rotation.x = PI / 2; B.root.add_child(mi)
			label3d(B.root, label, pos + Vector3(0, 2.6, 0), yaw, Color(0.6, 1.6, 1.8)); r = 2.2
		"sign":
			label3d(B.root, label, pos + Vector3(0, 2.4, 0), yaw, Color(1.6, 1.6, 1.4), 72, 0.012)
			B.cyl(Kit.flat(Color(0.3, 0.3, 0.3), 0.5, 0.6), pos, pos + Vector3(0, 2.2, 0), 0.05)
			r = 2.5
	ctx.exits.append([pos, target, r, label])

static func ceiling_lights(B, ctx, S: float, step: float, h: float, col: Color, energy: float, skip_fn = null) -> void:
	var pm = panel_mat(col)
	var n = int(S / step)
	for a in n:
		for b in n:
			var x = (a + 0.5) * step; var z = (b + 0.5) * step
			if skip_fn != null and skip_fn.call(x, z): continue
			B.quad(pm, Vector3(x - 0.6, h - 0.01, z - 0.3), Vector3(x + 0.6, h - 0.01, z - 0.3), Vector3(x + 0.6, h - 0.01, z + 0.3), Vector3(x - 0.6, h - 0.01, z + 0.3))
			if (a + b) % 2 == 0: ctx.lights.append([Vector3(x, h - 0.4, z), col, energy])

static func maze_walls(B, ctx, S: float, cs: float, h: float, m: Material, p: float, door_p: float, salt: int, keep_open = 1) -> void:
	var k: Vector2i = ctx.k; var cells = int(S / cs)
	for a in cells:
		for b in cells:
			var i = k.x * cells + a; var j = k.y * cells + b
			if abs(i) <= keep_open and abs(j) <= keep_open: continue
			var x0 = a * cs; var z0 = b * cs
			if hf(i, j, salt) < p:
				B.wall(m, Vector3(x0, 0, z0), Vector3(x0 + cs, 0, z0), h, 0.18, [cs * 0.5, 1.0, 2.15] if hf(i, j, salt + 1) < door_p else null)
			if hf(i, j, salt + 2) < p:
				B.wall(m, Vector3(x0, 0, z0), Vector3(x0, 0, z0 + cs), h, 0.18, [cs * 0.5, 1.0, 2.15] if hf(i, j, salt + 3) < door_p else null)

static func floor_ceil(B, S: float, h: float, fm: Material, cm: Material, ceil = true) -> void:
	B.quad(fm, Vector3(0, 0, S), Vector3(S, 0, S), Vector3(S, 0, 0), Vector3(0, 0, 0), [Vector2(0, S), Vector2(S, S), Vector2(S, 0), Vector2(0, 0)])
	B.col(Vector3(S * 0.5, -0.5, S * 0.5), Vector3(S, 1, S))
	if ceil: B.quad(cm, Vector3(0, h, 0), Vector3(S, h, 0), Vector3(S, h, S), Vector3(0, h, S)); B.col(Vector3(S * 0.5, h + 0.5, S * 0.5), Vector3(S, 1, S))

static func items(ctx, S: float, chance: float, y = 0.02) -> void:
	if ctx.rng.randf() < chance: ctx.items.append([Vector3(ctx.rng.randf_range(2, S - 2), y, ctx.rng.randf_range(2, S - 2)), "almond"])

# ------------------------------------------------------------------ configs
static func config(n: int) -> Dictionary:
	match n:
		0: return {"name": "The Lobby", "tip": "Find a flickering wall and walk through it.", "chunk": 32.0, "amb": "hum", "amb_db": -6.0, "amb_col": Color(0.85, 0.8, 0.55), "amb_e": 0.32, "fog_col": Color(0.55, 0.5, 0.3), "fog": 0.018, "flicker": 0.2, "entities": ["shadow"], "ent_delay": 70.0, "spawn": Vector3(2, 0.2, 2), "sanity_drain": 0.25}
		1: return {"name": "Habitable Zone", "tip": "Find the stairwell down. Stay in the light during blackouts.", "chunk": 48.0, "amb": "hum", "amb_db": -12.0, "amb_pitch": 0.8, "amb2": "wind", "amb2_db": -24.0, "amb_col": Color(0.6, 0.62, 0.65), "amb_e": 0.22, "fog_col": Color(0.35, 0.36, 0.38), "fog": 0.028, "vfog": 0.01, "flicker": 0.3, "blackouts": true, "entities": ["smiler"], "ent_delay": 45.0, "light_range": 16.0, "spawn": Vector3(6, 0.2, 6)}
		2: return {"name": "Pipe Dreams", "tip": "Hot, narrow maintenance tunnels. Find a white steel door.", "chunk": 40.0, "amb": "hum", "amb_pitch": 0.55, "amb_db": -8.0, "amb_col": Color(0.6, 0.4, 0.25), "amb_e": 0.24, "fog_col": Color(0.25, 0.16, 0.1), "fog": 0.035, "flicker": 0.25, "entities": ["hound"], "ent_delay": 50.0, "sanity_drain": 0.5, "spawn": Vector3(2.5, 0.2, 2.5)}
		3: return {"name": "Electrical Station", "tip": "Machines, wires and hostile entities. Find the elevator.", "chunk": 40.0, "amb": "hum", "amb_pitch": 1.4, "amb_db": -9.0, "amb2": "static", "amb2_db": -28.0, "amb_col": Color(0.55, 0.5, 0.45), "amb_e": 0.22, "fog_col": Color(0.2, 0.18, 0.15), "fog": 0.03, "flicker": 0.4, "entities": ["hound", "faceling"], "max_ent": 2, "ent_delay": 35.0, "spawn": Vector3(2, 0.2, 2)}
		4: return {"name": "Abandoned Office", "tip": "Safe. Water coolers have almond water. Take the stairs.", "chunk": 36.0, "amb": "hum", "amb_db": -14.0, "amb_col": Color(0.75, 0.78, 0.8), "amb_e": 0.3, "fog_col": Color(0.4, 0.42, 0.45), "fog": 0.015, "flicker": 0.05, "entities": [], "sanity_drain": 0.05, "spawn": Vector3(4.5, 0.2, 4.5)}
		5: return {"name": "Terror Hotel", "tip": "Jazz through the walls. Find the Boiler Room.", "chunk": 40.0, "amb": "radio_lofi", "amb_db": -20.0, "amb_pitch": 0.82, "amb2": "hum", "amb2_db": -26.0, "amb_col": Color(0.8, 0.55, 0.4), "amb_e": 0.16, "fog_col": Color(0.25, 0.12, 0.08), "fog": 0.02, "flicker": 0.06, "entities": ["skinstealer"], "ent_delay": 60.0, "spawn": Vector3(1.5, 0.2, 1.5), "title_col": Color(1, 0.75, 0.4), "sat": 1.05}
		6: return {"name": "Lights Out", "tip": "Total darkness. Your flashlight won't work. Listen for waves.", "chunk": 32.0, "amb": "wind", "amb_db": -60.0, "amb_col": Color(0.4, 0.4, 0.45), "amb_e": 0.012, "fog_col": Color(0, 0, 0), "fog": 0.08, "no_flashlight": true, "entities": ["mimic"], "ent_delay": 15.0, "spawn": Vector3(1.5, 0.2, 1.5), "sanity_drain": 0.6, "ssr": false}
		7: return {"name": "Thalassophobia", "tip": "An endless ocean. Underwater cave → Level 8. Swim 150 m west → Level 9. SPACE swim up, CTRL dive.", "chunk": 48.0, "radius": 2, "amb": "wind", "amb_db": -14.0, "amb_pitch": 0.6, "amb_col": Color(0.4, 0.55, 0.6), "amb_e": 0.35, "fog_col": Color(0.3, 0.38, 0.42), "fog": 0.01, "water_y": -10.0, "kill_y": 260.0, "entities": ["thing"], "ent_delay": 30.0, "spawn": Vector3(4, 0.2, 4), "sky_top": Color(0.32, 0.36, 0.4), "sky_hor": Color(0.5, 0.55, 0.58), "dir_light": [Color(0.8, 0.85, 0.9), 0.6], "bg": Color(0.05, 0.08, 0.1)}
		8: return {"name": "Cave System", "tip": "Flashlights are weak here. Follow the 9th Road markers.", "chunk": 36.0, "amb": "wind", "amb_db": -16.0, "amb_pitch": 0.4, "amb2": "ticks", "amb2_db": -24.0, "amb_col": Color(0.5, 0.35, 0.35), "amb_e": 0.14, "fog_col": Color(0.05, 0.03, 0.03), "fog": 0.04, "flash_e": 1.2, "entities": ["spider"], "max_ent": 2, "ent_delay": 30.0, "spawn": Vector3(3, 0.2, 3), "light_range": 6.0}
		9: return {"name": "The Suburbs", "tip": "Endless suburbs at midnight. Don't trust the fog. Find the walkway to the fields.", "chunk": 48.0, "amb": "wind", "amb_db": -14.0, "amb_col": Color(0.35, 0.4, 0.55), "amb_e": 0.22, "fog_col": Color(0.12, 0.14, 0.18), "fog": 0.03, "vfog": 0.015, "flicker": 0.35, "entities": ["mangled"], "ent_delay": 50.0, "spawn": Vector3(4, 0.2, 4), "sky_top": Color(0.01, 0.015, 0.03), "sky_hor": Color(0.06, 0.07, 0.1), "rain": false, "light_range": 18.0}
		10: return {"name": "Field of Wheat", "tip": "Endless wheat under a leaden sky. Follow the road toward Level 11.", "chunk": 64.0, "radius": 2, "amb": "wind", "amb_db": -8.0, "amb_col": Color(0.65, 0.65, 0.68), "amb_e": 0.45, "fog_col": Color(0.6, 0.62, 0.65), "fog": 0.012, "entities": [], "spawn": Vector3(6, 0.2, 32), "sky_top": Color(0.45, 0.47, 0.5), "sky_hor": Color(0.68, 0.69, 0.7), "dir_light": [Color(0.85, 0.85, 0.85), 0.55], "rain": true, "sanity_drain": 0.08, "sat": 0.85}
	return config(0)

static func build(n: int, root: Node3D, ctx: Dictionary) -> void:
	var B = Kit.Builder.new(root)
	match n:
		0: _l0(B, ctx)
		1: _l1(B, ctx)
		2: _l2(B, ctx)
		3: _l3(B, ctx)
		4: _l4(B, ctx)
		5: _l5(B, ctx)
		6: _l6(B, ctx)
		7: _l7(B, ctx)
		8: _l8(B, ctx)
		9: _l9(B, ctx)
		10: _l10(B, ctx)
	B.commit()

# ------------------------------------------------------------------ Level 0: The Lobby
static var _l0w: ShaderMaterial
static func _l0_wall() -> ShaderMaterial:
	if _l0w: return _l0w
	_l0w = ShaderMaterial.new(); _l0w.shader = load("res://shaders/br_wallpaper.gdshader")
	_l0w.set_shader_parameter("noise_tex", Kit.noise_tex)
	if ResourceLoader.exists("res://tex/pbr/Wallpaper001A/normal.jpg"): _l0w.set_shader_parameter("paper_nrm", load("res://tex/pbr/Wallpaper001A/normal.jpg"))
	return _l0w
static func _l0(B, ctx) -> void:
	var S = 32.0; var h = 2.9; var k: Vector2i = ctx.k
	var wall = _l0_wall()
	var carpet = Kit.pbr("Carpet012", Color(0.92, 0.78, 0.48), 0.7, 1.0, true, {"normal": 1.4})
	var ceil = Kit.pbr("OfficeCeiling001", Color(0.95, 0.92, 0.78), 0.42)
	floor_ceil(B, S, h, carpet, ceil)
	var zone = abs(hash(Vector3i(k.x, k.y, 99))) % 12
	if max(abs(k.x), abs(k.y)) <= 0: zone = 0
	if zone <= 6: maze_walls(B, ctx, S, 4.0, h, wall, 0.3, 0.22, 11)
	elif zone <= 8:
		for a in 8:
			for b in 8: B.box(wall, Vector3(a * 4 + 2, h * 0.5, b * 4 + 2), Vector3(0.7, h, 0.7))
	elif zone == 9:
		for a in 4:
			for b in 4:
				var x0 = a * 8.0; var z0 = b * 8.0
				B.wall(wall, Vector3(x0, 0, z0), Vector3(x0 + 8, 0, z0), h, 0.25, [4.0, 3.0, 2.5])
				B.wall(wall, Vector3(x0, 0, z0), Vector3(x0, 0, z0 + 8), h, 0.25, [4.0, 3.0, 2.5])
	elif zone == 10:
		maze_walls(B, ctx, S, 4.0, h, wall, 0.35, 0.3, 12)
	else:
		for a in 6:
			var px = ctx.rng.randf_range(4, S - 4); var pz = ctx.rng.randf_range(4, S - 4)
			B.box(Kit.flat(Color(0, 0, 0)), Vector3(px, -0.49, pz), Vector3(2, 0.02, 2), false)
		maze_walls(B, ctx, S, 4.0, h, wall, 0.25, 0.2, 13)
	if zone != 10: ceiling_lights(B, ctx, S, 4.0, h, Color(1, 0.96, 0.82), 1.3)
	if zone == 0 and ctx.rng.randf() < 0.5:
		for i in 2: B.prop("mounted_fluorescent_lights", Vector3(ctx.rng.randf_range(2, 30), h - 0.05, ctx.rng.randf_range(2, 30)), 0.0, 1.0)
	if ctx.rng.randf() < 0.12: B.prop("WetFloorSign_01", Vector3(ctx.rng.randf_range(3, 29), 0, ctx.rng.randf_range(3, 29)), ctx.rng.randf() * TAU)
	items(ctx, S, 0.22)
	if exit_chunk(ctx, 5): add_exit(B, ctx, B.root.position + Vector3(16, 0, 16.1), 1, "", "glitch", 0.0)

# ------------------------------------------------------------------ Level 1: Habitable Zone
static func _l1(B, ctx) -> void:
	var S = 48.0; var h = 7.0; var k: Vector2i = ctx.k
	var fl = Kit.pbr("Concrete049", Color(0.75, 0.75, 0.76), 0.25, 0.8)
	var cm = Kit.pbr("Concrete046", Color(0.5, 0.5, 0.52), 0.3)
	var pil = Kit.pbr("Concrete034", Color(0.78, 0.78, 0.78), 0.4)
	var pipe = Kit.pbr("Rust009", Color(0.8, 0.75, 0.7), 1.0, 1.0, true, {"metal": 0.6})
	floor_ceil(B, S, h, fl, cm)
	for a in 4:
		for b in 4:
			B.box(pil, Vector3(a * 12 + 6, h * 0.5, b * 12 + 6), Vector3(1.6, h, 1.6))
	for a in 4:
		var z = a * 12.0 + 3.0
		B.cyl(pipe, Vector3(0, h - 0.6, z), Vector3(S, h - 0.6, z), 0.22)
		B.cyl(pipe, Vector3(0, h - 1.1, z + 0.6), Vector3(S, h - 1.1, z + 0.6), 0.12)
	var cells = 4
	for a in cells:
		for b in cells:
			var i = k.x * cells + a; var j = k.y * cells + b
			if abs(i) <= 1 and abs(j) <= 1: continue
			if hf(i, j, 21) < 0.16: B.wall(pil, Vector3(a * 12, 0, b * 12), Vector3(a * 12 + 12, 0, b * 12), h, 0.5, [6.0, 3.0, 4.0])
			if hf(i, j, 22) < 0.16: B.wall(pil, Vector3(a * 12, 0, b * 12), Vector3(a * 12, 0, b * 12 + 12), h, 0.5, [6.0, 3.0, 4.0])
	for a in 4:
		for b in 4:
			var x = a * 12.0 + 6.0; var z = b * 12.0 + 1.0
			B.quad(panel_mat(Color(0.9, 0.95, 1.0), 2.6), Vector3(x - 1.2, h - 1.6, z - 0.2), Vector3(x + 1.2, h - 1.6, z - 0.2), Vector3(x + 1.2, h - 1.6, z + 0.2), Vector3(x - 1.2, h - 1.6, z + 0.2))
			B.cyl(Kit.flat(Color(0.2, 0.2, 0.2), 0.5, 0.6), Vector3(x, h - 1.55, z), Vector3(x, h, z), 0.015, 4)
			if (a + b) % 2 == 0: ctx.lights.append([Vector3(x, h - 1.9, z), Color(0.92, 0.96, 1.0), 2.4])
	var wm = Kit.water(Color(0.05, 0.06, 0.06), Color(0.4, 0.42, 0.42), 0.0, 2.0)
	for i in ctx.rng.randi_range(1, 4):
		var c = Vector3(ctx.rng.randf_range(4, 44), 0.015, ctx.rng.randf_range(4, 44)); var r = ctx.rng.randf_range(1.2, 3.5)
		B.quad(wm, c + Vector3(-r, 0, r), c + Vector3(r, 0, r), c + Vector3(r, 0, -r * 0.7), c + Vector3(-r * 0.8, 0, -r))
	for i in ctx.rng.randi_range(2, 6):
		var c = Vector3(ctx.rng.randf_range(3, 45), 0, ctx.rng.randf_range(3, 45)); var yaw = ctx.rng.randf() * TAU
		var kind = ["wooden_crate_01", "wooden_military_crate", "Barrel_01", "cardboard_box_01", "steel_frame_shelves_01", "metal_jerrycan"][ctx.rng.randi() % 6]
		B.prop(kind, c, yaw, 1.0, Vector3(1.0, 1.0, 1.0) if kind != "metal_jerrycan" else Vector3.ZERO)
		if ctx.rng.randf() < 0.35: ctx.items.append([c + Vector3(0.8, 0.0, 0.3), "almond"])
	if exit_chunk(ctx, 5): add_exit(B, ctx, B.root.position + Vector3(18, 0, 18), 2, "STAIRS ⬇", "stairs")

# ------------------------------------------------------------------ Level 2: Pipe Dreams
static func _l2(B, ctx) -> void:
	var S = 40.0; var h = 2.7; var cs = 5.0
	var wall = Kit.pbr("Bricks113A", Color(0.55, 0.45, 0.4), 0.6)
	var fl = Kit.pbr("Concrete046", Color(0.42, 0.38, 0.34), 0.4)
	var ceil = Kit.pbr("Concrete034", Color(0.35, 0.33, 0.3), 0.4)
	var pipe = Kit.pbr("Rust009", Color(0.75, 0.6, 0.5), 1.0, 1.0, true, {"metal": 0.7})
	var pipe2 = Kit.pbr("Metal064", Color(0.6, 0.6, 0.6), 1.0, 0.8, true, {"metal": 0.9})
	floor_ceil(B, S, h, fl, ceil)
	maze_walls(B, ctx, S, cs, h, wall, 0.55, 0.0, 31)
	var k: Vector2i = ctx.k; var cells = 8
	for a in cells:
		for b in cells:
			var i = k.x * cells + a; var j = k.y * cells + b
			var x0 = a * cs; var z0 = b * cs
			if hf(i, j, 31) < 0.55:
				for yy in [2.1, 2.38]: B.cyl(pipe if yy < 2.2 else pipe2, Vector3(x0, yy, z0 + 0.28), Vector3(x0 + cs, yy, z0 + 0.28), 0.07 if yy > 2.2 else 0.11, 8)
			if hf(i, j, 33) < 0.55:
				B.cyl(pipe, Vector3(x0 + 0.28, 2.2, z0), Vector3(x0 + 0.28, 2.2, z0 + cs), 0.1, 8)
	for a in 4:
		for b in 4:
			if ctx.rng.randf() < 0.45:
				var p = Vector3(a * 10 + 2.5, h - 0.05, b * 10 + 2.5)
				B.box(panel_mat(Color(1.0, 0.62, 0.3), 3.0), p, Vector3(0.9, 0.06, 0.18), false)
				ctx.lights.append([p - Vector3(0, 0.3, 0), Color(1.0, 0.6, 0.3), 1.6])
	for i in ctx.rng.randi_range(0, 3):
		B.prop(["Barrel_01", "propane_tank", "old_military_compressor", "metal_tool_chest"][ctx.rng.randi() % 4], Vector3(ctx.rng.randi_range(0, 7) * 5 + 2.5, 0, ctx.rng.randi_range(0, 7) * 5 + 2.5), ctx.rng.randf() * TAU, 0.9, Vector3(0.9, 1, 0.9))
	items(ctx, S, 0.18)
	if exit_chunk(ctx, 5): add_exit(B, ctx, B.root.position + Vector3(20, 0, 20.12), 3, "▶ LEVEL 3", "steel", 0.0)

# ------------------------------------------------------------------ Level 3: Electrical Station
static func _l3(B, ctx) -> void:
	var S = 40.0; var h = 3.2
	var wall = Kit.pbr("Bricks105", Color(0.7, 0.62, 0.55), 0.55)
	var fl = Kit.pbr("Concrete034", Color(0.55, 0.53, 0.5), 0.35)
	var ceil = Kit.pbr("Concrete046", Color(0.3, 0.3, 0.3), 0.35)
	var cable = Kit.flat(Color(0.03, 0.03, 0.03), 0.6)
	floor_ceil(B, S, h, fl, ceil)
	var k: Vector2i = ctx.k
	var big_room = abs(hash(Vector3i(k.x, k.y, 3))) % 4 == 0
	if not big_room: maze_walls(B, ctx, S, 4.0, h, wall, 0.42, 0.2, 41)
	else:
		for a in 5: B.box(wall, Vector3(a * 8 + 4, h * 0.5, 20), Vector3(0.9, h, 0.9))
	for i in 6:
		var y = ctx.rng.randf_range(2.6, 3.1); var z = ctx.rng.randf_range(0, S)
		B.cyl(cable, Vector3(0, y, z), Vector3(S, y + ctx.rng.randf_range(-0.2, 0.2), z + ctx.rng.randf_range(-3, 3)), 0.03, 5)
	for i in ctx.rng.randi_range(2, 5):
		var cx = ctx.rng.randi_range(0, 9) * 4.0 + 0.15; var cz = ctx.rng.randf_range(1, S - 1)
		B.prop(["power_box_01", "utility_box_01", "utility_box_02", "modular_electric_cables"][ctx.rng.randi() % 4], Vector3(cx, 1.0, cz), PI / 2, 1.0)
	for a in 5:
		for b in 5:
			if ctx.rng.randf() < 0.5:
				var p = Vector3(a * 8 + 4, h - 0.05, b * 8 + 4)
				B.box(panel_mat(Color(0.95, 0.97, 1.0), 2.2), p, Vector3(1.2, 0.05, 0.2), false)
				ctx.lights.append([p - Vector3(0, 0.3, 0), Color(0.9, 0.95, 1.0), 1.2])
	items(ctx, S, 0.25)
	if exit_chunk(ctx, 5): add_exit(B, ctx, B.root.position + Vector3(20, 0, 20.1), 4, "ELEVATOR ▲", "elevator", 0.0)

# ------------------------------------------------------------------ Level 4: Abandoned Office
static func _l4(B, ctx) -> void:
	var S = 36.0; var h = 2.8
	var wall = Kit.pbr("PaintedPlaster017", Color(0.85, 0.86, 0.85), 0.5)
	var fl = Kit.pbr("Carpet016", Color(0.55, 0.6, 0.68), 0.6)
	var ceil = Kit.pbr("OfficeCeiling003", Color(0.92, 0.92, 0.92), 0.42)
	var black = Kit.flat(Color(0.0, 0.0, 0.0), 0.05)
	floor_ceil(B, S, h, fl, ceil)
	# 4 offices per chunk (9x9 with a corridor cross)
	for a in 2:
		for b in 2:
			var x0 = a * 18.0 + 1.0; var z0 = b * 18.0 + 1.0; var w = 15.0
			B.wall(wall, Vector3(x0, 0, z0), Vector3(x0 + w, 0, z0), h, 0.15, [w * 0.5, 1.0, 2.1])
			B.wall(wall, Vector3(x0, 0, z0 + w), Vector3(x0 + w, 0, z0 + w), h, 0.15)
			B.wall(wall, Vector3(x0, 0, z0), Vector3(x0, 0, z0 + w), h, 0.15, [w * 0.3, 1.0, 2.1])
			B.wall(wall, Vector3(x0 + w, 0, z0), Vector3(x0 + w, 0, z0 + w), h, 0.15)
			for wi in 3: B.box(black, Vector3(x0 + 3 + wi * 4.5, 1.6, z0 + w - 0.09), Vector3(2.2, 1.3, 0.02), false)
			for d in ctx.rng.randi_range(2, 4):
				var p = Vector3(x0 + 2.5 + (d % 2) * 7.0, 0, z0 + 3 + int(d / 2) * 6.0)
				B.prop("metal_office_desk", p, PI, 1.0, Vector3(1.6, 0.8, 0.8)); B.prop("plastic_monobloc_chair_01", p + Vector3(0, 0, -0.9), 0.0, 1.0)
				if ctx.rng.randf() < 0.4: B.prop("classic_laptop", p + Vector3(0, 0.76, 0), PI, 1.0)
			B.prop("drawer_cabinet", Vector3(x0 + w - 0.6, 0, z0 + 1.0), -PI / 2, 1.0, Vector3(0.6, 1.3, 0.6))
			if ctx.rng.randf() < 0.7: B.prop("potted_plant_01", Vector3(x0 + 0.7, 0, z0 + w - 0.7), 0.0, 1.0)
			if ctx.rng.randf() < 0.6: B.prop("wall_clock", Vector3(x0 + w * 0.5, 2.1, z0 + 0.1), 0.0, 1.0)
			# water cooler w/ almond water
			if ctx.rng.randf() < 0.55:
				var cpos = Vector3(x0 + 1.0, 0, z0 + 1.2)
				B.box(Kit.flat(Color(0.9, 0.9, 0.9), 0.4), cpos + Vector3(0, 0.5, 0), Vector3(0.4, 1.0, 0.4))
				var bm = Kit.flat(Color(0.7, 0.85, 1.0, 1.0), 0.05); B.cyl(bm, cpos + Vector3(0, 1.0, 0), cpos + Vector3(0, 1.45, 0), 0.15, 12)
				ctx.items.append([cpos + Vector3(0.5, 0, 0.3), "almond"])
	ceiling_lights(B, ctx, S, 4.5, h, Color(0.95, 0.97, 1.0), 1.2)
	if exit_chunk(ctx, 4): add_exit(B, ctx, B.root.position + Vector3(17, 0, 17.5), 5, "STAIRS ⬇ LEVEL 5", "stairs")

# ------------------------------------------------------------------ Level 5: Terror Hotel
static func _l5(B, ctx) -> void:
	var S = 40.0; var h = 3.4; var k: Vector2i = ctx.k
	var paper = Kit.pbr("Wallpaper002A", Color(0.85, 0.22, 0.18), 0.6)
	var wood = Kit.pbr("Wood097", Color(0.55, 0.3, 0.18), 0.6, 0.7)
	var carpet = Kit.pbr("Fabric026", Color(0.7, 0.12, 0.1), 0.5)
	var ceil = Kit.pbr("Plaster001", Color(0.95, 0.88, 0.75), 0.5)
	var gold = Kit.flat(Color(0.85, 0.65, 0.25), 0.3, 0.9)
	floor_ceil(B, S, h, carpet, ceil)
	var beverly = abs(hash(Vector3i(k.x, k.y, 5))) % 5 == 0 and max(abs(k.x), abs(k.y)) >= 1
	if beverly:
		for s in [0.0, S]:
			B.wall(paper, Vector3(0, 0, s), Vector3(S, 0, s), h + 3.0, 0.3, [S * 0.5, 3.0, 2.6])
		B.prop("Chandelier_02", Vector3(S * 0.5, h - 0.2, S * 0.5), 0.0, 1.6)
		ctx.lights.append([Vector3(S * 0.5, h - 1.2, S * 0.5), Color(1, 0.78, 0.5), 3.0])
		for i in 8:
			var a = TAU * i / 8.0; var p = Vector3(S * 0.5 + sin(a) * 9.0, 0, S * 0.5 + cos(a) * 9.0)
			B.prop(["ArmChair_01", "Sofa_01", "WoodenTable_01", "GothicCabinet_01"][i % 4], p, a + PI, 1.0, Vector3(1, 1, 1))
		B.prop("vintage_grandfather_clock_01", Vector3(2, 0, S * 0.5), PI / 2, 1.0)
		if exit_chunk(ctx, 2, 1): add_exit(B, ctx, B.root.position + Vector3(S * 0.5, 0, 1.0), 6, "BOILER ROOM", "boiler", 0.0)
		return
	# corridors every 10 m with rooms between
	for a in 4:
		var z = a * 10.0
		for side in [-1.5, 1.5]:
			B.wall(paper, Vector3(0, 0, z + 5 + side), Vector3(S, 0, z + 5 + side), h, 0.2, [ctx.rng.randf_range(4, 36), 1.0, 2.2])
			B.box(wood, Vector3(S * 0.5, 0.55, z + 5 + side - sign(side) * 0.11), Vector3(S, 1.1, 0.03), false)
		for d in 4:
			var x = d * 10.0 + 5.0
			for side in [-1.5, 1.5]:
				var dp = Vector3(x, 1.1, z + 5 + side - sign(side) * 0.12)
				B.box(wood, dp, Vector3(1.0, 2.2, 0.05), false)
				label3d(B.root, str(100 + abs(k.x * 37 + k.y * 11 + a * 4 + d) % 900), dp + Vector3(0, 1.35, -sign(side) * 0.03), 0.0 if side < 0 else PI, Color(0.95, 0.8, 0.4), 40, 0.006)
			var sp = Vector3(x + 2.5, 2.0, z + 5 - 1.35)
			B.box(gold, sp, Vector3(0.12, 0.25, 0.08), false); ctx.lights.append([sp + Vector3(0, 0, 0.4), Color(1, 0.72, 0.42), 1.1])
		if ctx.rng.randf() < 0.5: B.prop("fancy_picture_frame_01", Vector3(ctx.rng.randf_range(3, 37), 1.7, z + 5 + 1.38), PI, 1.2)
	if ctx.rng.randf() < 0.4: B.prop("brass_candleholders", Vector3(ctx.rng.randf_range(3, 37), 0, 5), 0.0, 1.0)
	items(ctx, S, 0.2)
	if exit_chunk(ctx, 6): add_exit(B, ctx, B.root.position + Vector3(20, 0, 15 - 1.38), 6, "BOILER ROOM", "boiler", PI)

# ------------------------------------------------------------------ Level 6: Lights Out
static func _l6(B, ctx) -> void:
	var S = 32.0; var h = 2.6
	var wall = Kit.pbr("Concrete034", Color(0.25, 0.25, 0.27), 0.5)
	var fl = Kit.pbr("Concrete046", Color(0.2, 0.2, 0.2), 0.5)
	floor_ceil(B, S, h, fl, wall)
	maze_walls(B, ctx, S, 2.67, h, wall, 0.5, 0.0, 61)
	if exit_chunk(ctx, 4): add_exit(B, ctx, B.root.position + Vector3(16, 0, 16), 7, "", "waves")

# ------------------------------------------------------------------ Level 7: Thalassophobia
static func _l7(B, ctx) -> void:
	var S = 48.0; var k: Vector2i = ctx.k; var wy = -10.0
	var wm = Kit.water(Color(0.0, 0.05, 0.08), Color(0.08, 0.25, 0.3), 0.35, 30.0)
	B.quad(wm, Vector3(0, wy, S), Vector3(S, wy, S), Vector3(S, wy, 0), Vector3(0, wy, 0))
	var floor_y = wy - 120.0 - hf(k.x, k.y, 71) * 60.0
	var rock = Kit.pbr("Rock064", Color(0.25, 0.27, 0.28), 0.06)
	B.box(rock, Vector3(S * 0.5, floor_y, S * 0.5), Vector3(S, 2, S))
	for i in ctx.rng.randi_range(1, 3):
		var p = Vector3(ctx.rng.randf_range(4, 44), floor_y, ctx.rng.randf_range(4, 44)); var hh = ctx.rng.randf_range(10, 40)
		B.box(rock, p + Vector3(0, hh * 0.5, 0), Vector3(ctx.rng.randf_range(6, 14), hh, ctx.rng.randf_range(6, 14)))
	if k == Vector2i(0, 0):
		# the entrance room, hanging above the sea
		var carpet = Kit.pbr("Carpet012", Color(0.6, 0.5, 0.35), 0.7); var wall = Kit.pbr("Wallpaper001A", Color(0.8, 0.75, 0.55), 0.7)
		B.box(carpet, Vector3(4, -0.1, 4), Vector3(8, 0.2, 8))
		for s in [[Vector3(0, 0, 0), Vector3(8, 0, 0)], [Vector3(0, 0, 8), Vector3(8, 0, 8)], [Vector3(0, 0, 0), Vector3(0, 0, 8)]]: B.wall(wall, s[0], s[1], 3.0, 0.2)
		B.wall(wall, Vector3(8, 0, 0), Vector3(8, 0, 8), 3.0, 0.2, [4.0, 1.2, 2.2])
		B.box(carpet, Vector3(4, 3.1, 4), Vector3(8, 0.2, 8))
		B.prop("wooden_bookshelf_worn", Vector3(0.5, 0, 4), PI / 2, 1.0, Vector3(0.5, 2, 1.5)); B.prop("CoffeeTable_01", Vector3(4, 0, 4), 0.0, 1.0); B.prop("WoodenChair_01", Vector3(5.2, 0, 4.5), -1.0, 1.0)
		B.quad(Kit.water(Color(0.1, 0.09, 0.06), Color(0.5, 0.45, 0.35), 0.0, 1.0), Vector3(1.5, 0.02, 6.5), Vector3(4.5, 0.02, 6.5), Vector3(4.5, 0.02, 4.8), Vector3(1.5, 0.02, 4.8))
		B.box(panel_mat(Color(1, 0.96, 0.85), 2.5), Vector3(4, 2.98, 4), Vector3(1.2, 0.04, 0.3), false)
		ctx.lights.append([Vector3(4, 2.5, 4), Color(1, 0.95, 0.85), 1.6])
		var rope = Kit.flat(Color(0.5, 0.4, 0.25), 0.9)
		B.cyl(rope, Vector3(8.6, 0, 4), Vector3(8.6, wy, 4), 0.03, 5)
		for y in range(0, int(-wy), 1): B.box(rope, Vector3(8.6, -y - 0.5, 4), Vector3(0.05, 0.05, 0.5), true)
	if exit_chunk(ctx, 5, 1) and k.x > -3:
		var p = Vector3(S * 0.5, wy - 40.0, S * 0.5)
		B.box(rock, p + Vector3(0, 10, 0), Vector3(16, 60, 16), true, 63 - 1)
		var glow = Kit.flat(Color(0.2, 0.8, 1.0), 0.3, 0.0, 3.0)
		B.box(glow, p + Vector3(0, -2, 8.2), Vector3(4, 4, 0.1), false)
		add_exit(B, ctx, B.root.position + p + Vector3(0, -2, 9.0), 8, "", "vortex")
	if k.x == -4:
		add_exit(B, ctx, B.root.position + Vector3(S * 0.5, wy + 0.5, S * 0.5), 9, "LEVEL 9 →", "vortex")

# ------------------------------------------------------------------ Level 8: Cave System
static func _l8(B, ctx) -> void:
	var S = 36.0; var h = 4.5; var k: Vector2i = ctx.k
	var rock = Kit.pbr("Rock058", Color(0.42, 0.37, 0.33), 0.15)
	var ground = Kit.pbr("Ground068", Color(0.4, 0.35, 0.3), 0.2)
	floor_ceil(B, S, h, ground, rock)
	var cells = 6; var cs = 6.0
	for a in cells:
		for b in cells:
			var i = k.x * cells + a; var j = k.y * cells + b
			if abs(i) <= 1 and abs(j) <= 1: continue
			for dir in 2:
				if hf(i, j, 81 + dir) < 0.48:
					var a0 = Vector3(a * cs, 0, b * cs); var a1 = a0 + (Vector3(cs, 0, 0) if dir == 0 else Vector3(0, 0, cs))
					var steps = 3
					for s in steps:
						var c = a0.lerp(a1, (s + 0.5) / steps)
						var sz = Vector3(cs / steps + 0.8, h + 0.5, 1.4 + hf(i * 3 + s, j, 85) * 1.6)
						if dir == 1: sz = Vector3(sz.z, sz.y, sz.x)
						B.box(rock, c + Vector3(hf(i, j * 5 + s, 86) - 0.5, h * 0.5, hf(i * 5 + s, j, 87) - 0.5), sz)
	for i in ctx.rng.randi_range(3, 8):
		var p = Vector3(ctx.rng.randf_range(1, S - 1), 0.02, ctx.rng.randf_range(1, S - 1))
		B.box(Kit.flat(Color(0.55, 0.04, 0.04), 0.9, 0.0, 0.6), p, Vector3(ctx.rng.randf_range(0.5, 1.5), 0.05, ctx.rng.randf_range(0.5, 1.5)), false)
	for i in ctx.rng.randi_range(0, 4):
		var p = Vector3(ctx.rng.randf_range(2, S - 2), 0, ctx.rng.randf_range(2, S - 2)); var hh = ctx.rng.randf_range(0.4, 1.4)
		B.cyl(Kit.flat(Color(0.8, 0.85, 0.75), 0.7), p, p + Vector3(0, hh, 0), 0.06, 6)
		B.box(Kit.flat(Color(0.2, 0.9, 1.0), 0.5, 0.0, 3.0), p + Vector3(0, hh, 0), Vector3(0.5, 0.12, 0.5), false)
		ctx.lights.append([p + Vector3(0, hh + 0.3, 0), Color(0.3, 0.9, 1.0), 0.8])
	if ctx.rng.randf() < 0.5: B.prop(["rock_face_01", "boulder_01", "root_cluster_01", "rock_moss_set_01"][ctx.rng.randi() % 4], Vector3(ctx.rng.randf_range(3, 33), 0, ctx.rng.randf_range(3, 33)), ctx.rng.randf() * TAU, ctx.rng.randf_range(0.8, 1.6))
	items(ctx, S, 0.15)
	if exit_chunk(ctx, 4): add_exit(B, ctx, B.root.position + Vector3(18, 0, 18), 9, "9TH ROAD → LEVEL 9", "sign")

# ------------------------------------------------------------------ Level 9: The Suburbs
static func _l9(B, ctx) -> void:
	var S = 48.0; var k: Vector2i = ctx.k
	var asph = Kit.pbr("Asphalt031", Color(0.55, 0.55, 0.58), 0.12, 0.6, true, {"clearcoat": 0.6})
	var walk = Kit.pbr("PavingStones138", Color(0.6, 0.6, 0.6), 0.4)
	var grass = Kit.pbr("Grass004", Color(0.35, 0.4, 0.3), 0.2)
	var roof = Kit.pbr("RoofingTiles013A", Color(0.45, 0.4, 0.38), 0.4)
	B.quad(grass, Vector3(0, 0, S), Vector3(S, 0, S), Vector3(S, 0, 0), Vector3(0, 0, 0)); B.col(Vector3(S * 0.5, -0.5, S * 0.5), Vector3(S, 1, S))
	B.box(asph, Vector3(S * 0.5, 0.01, 4), Vector3(S, 0.02, 8), false); B.box(asph, Vector3(4, 0.01, S * 0.5), Vector3(8, 0.02, S), false)
	B.box(walk, Vector3(S * 0.5, 0.08, 9), Vector3(S, 0.16, 2), true); B.box(walk, Vector3(9, 0.08, S * 0.5), Vector3(2, 0.16, S), true)
	var wm = Kit.water(Color(0.02, 0.02, 0.03), Color(0.15, 0.15, 0.18), 0.0, 1.0)
	for i in ctx.rng.randi_range(1, 3):
		var c = Vector3(ctx.rng.randf_range(2, 46), 0.025, ctx.rng.randf_range(1, 7)); var r = ctx.rng.randf_range(0.6, 1.8)
		B.quad(wm, c + Vector3(-r, 0, r * 0.6), c + Vector3(r, 0, r * 0.6), c + Vector3(r, 0, -r * 0.6), c + Vector3(-r, 0, -r * 0.6))
	var tints = [Color(0.85, 0.82, 0.75), Color(0.6, 0.68, 0.72), Color(0.82, 0.75, 0.6), Color(0.55, 0.58, 0.5)]
	for hi in 2:
		for hj in 2:
			var c = Vector3(16 + hi * 18, 0, 16 + hj * 18)
			if hf(k.x * 2 + hi, k.y * 2 + hj, 91) < 0.15: continue
			var w = 9.0 + hf(k.x, hi, 92) * 3; var d = 8.0 + hf(k.y, hj, 93) * 3; var hh = 3.0 if hf(hi, hj + k.x, 94) < 0.5 else 5.8
			var wall = Kit.pbr("Plaster001", tints[abs(hash(Vector3i(k.x, k.y, hi * 2 + hj))) % 4], 0.5)
			B.box(wall, c + Vector3(0, hh * 0.5, 0), Vector3(w, hh, d))
			var ridge = hh + 2.4
			B.quad(roof, c + Vector3(-w * 0.5 - 0.5, hh, -d * 0.5 - 0.5), c + Vector3(w * 0.5 + 0.5, hh, -d * 0.5 - 0.5), c + Vector3(w * 0.5 + 0.5, ridge, 0), c + Vector3(-w * 0.5 - 0.5, ridge, 0))
			B.quad(roof, c + Vector3(w * 0.5 + 0.5, hh, d * 0.5 + 0.5), c + Vector3(-w * 0.5 - 0.5, hh, d * 0.5 + 0.5), c + Vector3(-w * 0.5 - 0.5, ridge, 0), c + Vector3(w * 0.5 + 0.5, ridge, 0))
			for wx in [-w * 0.3, w * 0.3]: B.box(Kit.flat(Color(0.02, 0.02, 0.03), 0.1), c + Vector3(wx, 1.6, -d * 0.5 - 0.02), Vector3(1.2, 1.1, 0.02), false)
			B.box(Kit.pbr("Wood097", Color(0.4, 0.3, 0.2), 1.0), c + Vector3(0, 1.05, -d * 0.5 - 0.03), Vector3(1.0, 2.1, 0.05), false)
	B.prop("street_lamp_01", Vector3(9.5, 0, 9.5), PI * 0.75, 1.0, Vector3(0.3, 4, 0.3))
	if hf(k.x, k.y, 95) < 0.4: ctx.lights.append([Vector3(8.5, 5.0, 8.5), Color(1, 0.75, 0.45), 3.0])
	for i in ctx.rng.randi_range(1, 3): B.prop("dead_tree_trunk", Vector3(ctx.rng.randf_range(12, 46), 0, ctx.rng.randf_range(11, 13)), ctx.rng.randf() * TAU, ctx.rng.randf_range(0.6, 1.0))
	if ctx.rng.randf() < 0.4: B.prop(["metal_trash_can", "trashbag", "fire_hydrant"][ctx.rng.randi() % 3], Vector3(ctx.rng.randf_range(12, 44), 0.16, 9.6), 0.0, 1.0)
	items(ctx, S, 0.12)
	if exit_chunk(ctx, 5):
		B.box(walk, Vector3(30, 0.06, 30), Vector3(2, 0.12, 30), false)
		add_exit(B, ctx, B.root.position + Vector3(30, 0, 44), 10, "TO THE FIELDS →", "sign", PI)

# ------------------------------------------------------------------ Level 10: Field of Wheat
static func _l10(B, ctx) -> void:
	var S = 64.0; var k: Vector2i = ctx.k
	var dirt = Kit.pbr("Ground037", Color(0.6, 0.55, 0.45), 0.15)
	B.quad(dirt, Vector3(0, 0, S), Vector3(S, 0, S), Vector3(S, 0, 0), Vector3(0, 0, 0)); B.col(Vector3(S * 0.5, -0.5, S * 0.5), Vector3(S, 1, S))
	var road = k.y == 0
	var lake = not road and abs(hash(Vector3i(k.x, k.y, 10))) % 9 == 0
	if lake:
		B.quad(Kit.water(Color(0.05, 0.08, 0.07), Color(0.3, 0.35, 0.32), 0.05, 6.0), Vector3(8, 0.05, 56), Vector3(56, 0.05, 56), Vector3(56, 0.05, 8), Vector3(8, 0.05, 8))
	# wheat multimesh
	var mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _wheat_mesh(); var n = 0; var xf = []
	for i in 2600:
		var p = Vector3(ctx.rng.randf_range(0, S), 0, ctx.rng.randf_range(0, S))
		if road and abs(p.z - 32.0) < 4.0: continue
		if lake and p.x > 6 and p.x < 58 and p.z > 6 and p.z < 58: continue
		if p.x < 1.5 or p.z < 1.5: continue
		var s = ctx.rng.randf_range(0.8, 1.25)
		xf.append(Transform3D(Basis(Vector3.UP, ctx.rng.randf() * TAU).scaled(Vector3(s, s * ctx.rng.randf_range(0.9, 1.2), s)), p))
	mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var mi = MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; B.root.add_child(mi)
	# tree line along the chunk's west edge
	for i in 6: B.prop("shrub_01", Vector3(0.5, 0, i * 10.0 + 5.0), ctx.rng.randf() * TAU, ctx.rng.randf_range(1.5, 2.5))
	if road:
		B.box(Kit.pbr("Ground068", Color(0.55, 0.5, 0.42), 0.2), Vector3(S * 0.5, 0.01, 32), Vector3(S, 0.02, 6), false)
		for tz in [30.6, 33.4]: B.box(Kit.flat(Color(0.28, 0.24, 0.2), 0.95), Vector3(S * 0.5, 0.025, tz), Vector3(S, 0.01, 0.4), false)
	if not road and abs(hash(Vector3i(k.x, k.y, 11))) % 6 == 0:
		var c = Vector3(32, 0, 32); var red = Kit.pbr("Wood097", Color(0.6, 0.15, 0.1), 0.6)
		B.box(red, c + Vector3(0, 3, 0), Vector3(10, 6, 14))
		var roof = Kit.pbr("CorrugatedSteel007A", Color(0.45, 0.45, 0.45), 0.4, 1.0, true, {"metal": 0.6})
		B.quad(roof, c + Vector3(-5.6, 6, -7.5), c + Vector3(0, 9, -7.5), c + Vector3(0, 9, 7.5), c + Vector3(-5.6, 6, 7.5))
		B.quad(roof, c + Vector3(0, 9, -7.5), c + Vector3(5.6, 6, -7.5), c + Vector3(5.6, 6, 7.5), c + Vector3(0, 9, 7.5))
		B.prop("wooden_barrels_01", c + Vector3(6.5, 0, 3), 0.0, 1.0)
	items(ctx, S, 0.08)
	if road and k.x >= 3 and abs(hash(Vector3i(k.x, 0, 12))) % 3 == 0: add_exit(B, ctx, B.root.position + Vector3(32, 0, 28.5), 11, "LEVEL 11 →", "sign", 0.0)

static func _wheat_mesh() -> Mesh:
	if Kit._mats.has("wheat_mesh"): return Kit._mats.wheat_mesh
	var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in 3:
		var a = PI * c / 3.0; var d = Vector3(cos(a), 0, sin(a)) * 0.35
		var P = [-d, d, d + Vector3(0, 1.15, 0), -d + Vector3(0, 1.15, 0)]; var U = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k in [0, 1, 2, 0, 2, 3]: st.set_normal(Vector3(0, 1, 0).lerp(Vector3(-d.z, 0, d.x).normalized(), 0.3).normalized()); st.set_uv(U[k]); st.add_vertex(P[k])
	var m = ShaderMaterial.new(); m.shader = Shader.new()
	m.shader.code = """shader_type spatial; render_mode cull_disabled;
void vertex(){ vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float w = sin(TIME * 1.4 + wp.x * 0.25 + wp.z * 0.18) * 0.12 + sin(TIME * 3.1 + wp.x) * 0.03; VERTEX.x += w * (1.0 - UV.y); VERTEX.z += w * 0.5 * (1.0 - UV.y); }
float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898,78.233)))*43758.5453); }
void fragment(){ float col = floor(UV.x * 14.0); float stalk = abs(fract(UV.x * 14.0) - 0.5); float top = 1.0 - UV.y; float hh = 0.55 + h(vec2(col, 1.0)) * 0.45;
 float ear = step(hh - 0.22, top) * step(top, hh) * step(stalk, 0.32); float st2 = step(top, hh) * step(stalk, 0.08); if (ear + st2 < 0.5) discard;
 vec3 c = mix(vec3(0.62, 0.52, 0.28), vec3(0.85, 0.72, 0.4), ear) * (0.7 + 0.3 * top); ALBEDO = c; ROUGHNESS = 0.85; BACKLIGHT = vec3(0.4, 0.35, 0.2); }"""
	var mesh = st.commit(); mesh.surface_set_material(0, m); Kit._mats.wheat_mesh = mesh; return mesh
