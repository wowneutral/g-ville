extends RefCounted
## Backrooms Levels 11-30 (lore: backrooms-wiki.wikidot.com/level-N)

const Kit = preload("res://scripts/br/kit.gd")
const LA = preload("res://scripts/br/levels_a.gd")

static func hf(i: int, j: int, s: int) -> float: return LA.hf(i, j, s)

static func config(n: int) -> Dictionary:
	var night_sky = {"sky_top": Color(0.01, 0.012, 0.03), "sky_hor": Color(0.05, 0.06, 0.1)}
	var c = {}
	match n:
		11: c = {"name": "The City That Never Sleeps", "tip": "An empty metropolis and the unofficial hub. Follow the arrow signs.", "chunk": 64.0, "amb": "city", "amb_db": -10.0, "amb_col": Color(0.45, 0.5, 0.7), "amb_e": 0.45, "fog_col": Color(0.12, 0.14, 0.22), "fog": 0.006, "entities": [], "spawn": Vector3(6, 0.2, 6), "light_range": 20.0}
		12: c = {"name": "Matrix", "tip": "It censors itself. Cameras show only static. Find the door.", "chunk": 16.0, "radius": 1, "bounds": Rect2i(0, 0, 1, 1), "amb": "static", "amb_db": -22.0, "amb_col": Color(1, 1, 1), "amb_e": 1.4, "fog": 0.0, "censor": true, "entities": [], "spawn": Vector3(4, 0.2, 8), "exposure": 1.3}
		13: c = {"name": "The Boiling Frogs", "tip": "Endless apartments, 290 floors. Find a working elevator.", "chunk": 36.0, "amb": "hum", "amb_db": -18.0, "amb_col": Color(0.75, 0.7, 0.6), "amb_e": 0.25, "fog_col": Color(0.3, 0.28, 0.22), "fog": 0.025, "flicker": 0.15, "entities": ["faceling"], "ent_delay": 60.0, "spawn": Vector3(2, 0.2, 18)}
		14: c = {"name": "Paradise", "tip": "You'll be happy here. Everyone is. (Don't stay. Find the cave.)", "chunk": 48.0, "amb": "wind", "amb_db": -12.0, "amb2": "laugh", "amb2_db": -36.0, "amb2_pitch": 0.5, "amb_col": Color(0.6, 0.35, 0.6), "amb_e": 0.25, "fog_col": Color(0.2, 0.08, 0.15), "fog": 0.02, "sanity_drain": 1.6, "entities": [], "spawn": Vector3(6, 0.2, 6), "sat": 1.3}
		15: c = {"name": "Futuristic Halls", "tip": "Machines hum behind reinforced glass. Find the sealed exit.", "chunk": 40.0, "amb": "hum", "amb_pitch": 0.45, "amb_db": -8.0, "amb_col": Color(0.6, 0.75, 0.85), "amb_e": 0.25, "fog_col": Color(0.1, 0.14, 0.18), "fog": 0.02, "entities": ["faceling"], "ent_delay": 70.0, "spawn": Vector3(2, 0.2, 2)}
		16: c = {"name": "Altered Topography", "tip": "Rainforest at dawn. Low gravity — jump!", "chunk": 56.0, "amb": "wind", "amb_db": -12.0, "amb_col": Color(0.65, 0.6, 0.5), "amb_e": 0.4, "fog_col": Color(0.55, 0.5, 0.42), "fog": 0.018, "gravity": 0.38, "entities": [], "spawn": Vector3(6, 0.2, 6), "dir_light": [Color(1, 0.8, 0.6), 0.9]}
		17: c = {"name": "The Carrier", "tip": "217 identical ship passages. Find the bulkhead marked EXIT.", "chunk": 40.0, "amb": "hum", "amb_pitch": 0.35, "amb_db": -6.0, "amb_col": Color(0.6, 0.6, 0.6), "amb_e": 0.15, "fog_col": Color(0.15, 0.15, 0.15), "fog": 0.025, "flicker": 0.1, "entities": ["shadow"], "ent_delay": 60.0, "spawn": Vector3(2, 0.2, 20)}
		18: c = {"name": "Memories", "tip": "It looks like your old daycare. The voices remember you.", "chunk": 32.0, "amb": "radio_lofi", "amb_db": -26.0, "amb_pitch": 0.7, "amb2": "laugh", "amb2_db": -34.0, "amb2_pitch": 1.4, "amb_col": Color(1, 0.85, 0.75), "amb_e": 0.45, "fog_col": Color(0.6, 0.5, 0.45), "fog": 0.015, "entities": [], "spawn": Vector3(4, 0.2, 4), "sat": 1.2}
		19: c = {"name": "Attic Floorboards", "tip": "Creaky attic. Warm orange light leaks through the boards. Find the hatch.", "chunk": 32.0, "amb": "wind", "amb_db": -20.0, "amb_pitch": 0.7, "amb_col": Color(0.6, 0.45, 0.3), "amb_e": 0.2, "fog_col": Color(0.15, 0.1, 0.06), "fog": 0.04, "entities": ["spider"], "ent_delay": 50.0, "spawn": Vector3(4, 0.2, 4)}
		20: c = {"name": "Fun Zone", "tip": "An activity palace. You might see snow. You might hear breathing.", "chunk": 40.0, "amb": "wind", "amb_db": -14.0, "amb2": "radio_phonk", "amb2_db": -34.0, "amb2_pitch": 0.6, "amb_col": Color(0.85, 0.8, 0.7), "amb_e": 0.3, "fog_col": Color(0.5, 0.45, 0.4), "fog": 0.02, "entities": ["shadow"], "ent_delay": 50.0, "spawn": Vector3(4, 0.2, 4)}
		21: c = {"name": "Numbered Doors", "tip": "Four 26-mile hallways. Every door goes somewhere random.", "chunk": 32.0, "amb": "hum", "amb_db": -16.0, "amb_col": Color(0.85, 0.82, 0.75), "amb_e": 0.3, "fog_col": Color(0.4, 0.38, 0.33), "fog": 0.02, "entities": [], "spawn": Vector3(16, 0.2, 16)}
		22: c = {"name": "Ruins Left Behind", "tip": "A multi-story car park, once a micronation. Find the ramp out.", "chunk": 48.0, "amb": "wind", "amb_db": -16.0, "amb_col": Color(0.55, 0.55, 0.55), "amb_e": 0.2, "fog_col": Color(0.25, 0.25, 0.25), "fog": 0.02, "flicker": 0.2, "entities": ["hound"], "ent_delay": 70.0, "spawn": Vector3(6, 0.2, 6), "light_range": 14.0}
		23: c = {"name": "The Petrified Garden", "tip": "A planet made of stone trees. Follow the tunnels.", "chunk": 48.0, "amb": "wind", "amb_db": -12.0, "amb_pitch": 0.5, "amb_col": Color(0.55, 0.55, 0.5), "amb_e": 0.32, "fog_col": Color(0.3, 0.3, 0.28), "fog": 0.018, "entities": ["hound"], "ent_delay": 60.0, "spawn": Vector3(6, 0.2, 6), "dir_light": [Color(0.8, 0.8, 0.75), 0.9]}
		24: c = {"name": "The Moon", "tip": "A plastic 1:1 Moon. Low gravity. Earth hangs in the black sky.", "chunk": 64.0, "amb": "wind", "amb_db": -40.0, "amb_col": Color(0.5, 0.5, 0.55), "amb_e": 0.55, "fog": 0.0, "fog_col": Color(0, 0, 0), "gravity": 0.17, "entities": [], "spawn": Vector3(6, 0.2, 6), "dir_light": [Color(1, 1, 0.97), 3.5], "sky_top": Color(0, 0, 0), "sky_hor": Color(0, 0, 0), "bg": Color(0, 0, 0)}
		25: c = {"name": "The Quarter Hub", "tip": "Echoey maroon arcades. Insert a quarter… or find the back halls.", "chunk": 40.0, "amb": "radio_wave", "amb_db": -28.0, "amb_pitch": 0.75, "amb_col": Color(0.6, 0.35, 0.4), "amb_e": 0.32, "fog_col": Color(0.15, 0.06, 0.08), "fog": 0.02, "entities": ["shadow"], "ent_delay": 70.0, "spawn": Vector3(4, 0.2, 4)}
		26: c = {"name": "The SS Fun =)", "tip": "A cruise ship that noclips through reality. Watch for green fog.", "chunk": 48.0, "amb": "wind", "amb_db": -8.0, "amb_col": Color(0.55, 0.7, 0.6), "amb_e": 0.3, "fog_col": Color(0.3, 0.6, 0.35), "fog": 0.01, "vfog": 0.006, "water_y": -6.0, "entities": [], "spawn": Vector3(4, 0.2, 24), "dir_light": [Color(0.8, 1, 0.85), 0.6], "sky_top": Color(0.2, 0.35, 0.25), "sky_hor": Color(0.4, 0.6, 0.45)}
		27: c = {"name": "The Bunker Springs", "tip": "A warm, safe hot spring. The water heals you.", "chunk": 24.0, "radius": 1, "bounds": Rect2i(0, 0, 1, 1), "amb": "wind", "amb_db": -20.0, "amb_pitch": 1.5, "amb_col": Color(0.85, 0.75, 0.65), "amb_e": 0.3, "fog_col": Color(0.7, 0.68, 0.65), "fog": 0.04, "vfog": 0.03, "water_y": 0.4, "entities": [], "spawn": Vector3(4, 0.2, 4), "sanity_drain": -2.0}
		28: c = {"name": "Final Virtue", "tip": "Entities disintegrate here. A sanctuary that lost its leader.", "chunk": 48.0, "amb": "wind", "amb_db": -18.0, "amb_col": Color(0.7, 0.65, 0.55), "amb_e": 0.35, "fog_col": Color(0.55, 0.5, 0.42), "fog": 0.015, "entities": [], "spawn": Vector3(6, 0.2, 6), "dir_light": [Color(1, 0.9, 0.75), 1.0], "sky_top": Color(0.35, 0.4, 0.5), "sky_hor": Color(0.75, 0.65, 0.5), "sanity_drain": -0.5}
		29: c = {"name": "Hyperian", "tip": "An island nation. Almond Water flows in its rivers. Climb to the summit gate.", "chunk": 64.0, "amb": "wind", "amb_db": -10.0, "amb_col": Color(0.6, 0.65, 0.7), "amb_e": 0.4, "fog_col": Color(0.6, 0.68, 0.75), "fog": 0.003, "water_y": -0.5, "entities": [], "spawn": Vector3(90, 10, 20), "dir_light": [Color(1, 0.95, 0.85), 1.3], "sky_top": Color(0.25, 0.45, 0.75), "sky_hor": Color(0.7, 0.8, 0.9), "sun": true}
		30: c = {"name": "Shifted Beyond Reality", "tip": "Islands in an endless daytime sky. The way OUT is here somewhere.", "chunk": 64.0, "amb": "wind", "amb_db": -12.0, "amb_col": Color(0.7, 0.75, 0.85), "amb_e": 0.45, "fog_col": Color(0.65, 0.75, 0.9), "fog": 0.0025, "kill_y": 120.0, "gravity": 0.7, "entities": ["lurker"], "ent_delay": 25.0, "max_ent": 3, "spawn": Vector3(32, 1, 32), "dir_light": [Color(1, 0.97, 0.9), 1.4], "sky_top": Color(0.3, 0.55, 0.9), "sky_hor": Color(0.75, 0.85, 0.95), "sun": true}
	if n in [11, 14]: for k in night_sky: c[k] = night_sky[k]
	return c

static func build(n: int, root: Node3D, ctx: Dictionary) -> void:
	var B = Kit.Builder.new(root)
	match n:
		11: _l11(B, ctx)
		12: _l12(B, ctx)
		13: _l13(B, ctx)
		14: _l14(B, ctx)
		15: _l15(B, ctx)
		16: _l16(B, ctx)
		17: _l17(B, ctx)
		18: _l18(B, ctx)
		19: _l19(B, ctx)
		20: _l20(B, ctx)
		21: _l21(B, ctx)
		22: _l22(B, ctx)
		23: _l23(B, ctx)
		24: _l24(B, ctx)
		25: _l25(B, ctx)
		26: _l26(B, ctx)
		27: _l27(B, ctx)
		28: _l28(B, ctx)
		29: _l29(B, ctx)
		30: _l30(B, ctx)
	B.commit()

static func _ground(B, S: float, m: Material) -> void:
	B.quad(m, Vector3(0, 0, S), Vector3(S, 0, S), Vector3(S, 0, 0), Vector3(0, 0, 0), [Vector2(0, S), Vector2(S, S), Vector2(S, 0), Vector2(0, 0)])
	B.col(Vector3(S * 0.5, -0.5, S * 0.5), Vector3(S, 1, S))

# 11 — empty metropolis at night
static func _l11(B, ctx) -> void:
	var S = 64.0; var k: Vector2i = ctx.k
	var asph = Kit.pbr("Asphalt031", Color(0.45, 0.45, 0.48), 0.12, 0.6, true, {"clearcoat": 0.5}); var walk = Kit.pbr("PavingStones138", Color(0.55, 0.55, 0.55), 0.4)
	_ground(B, S, asph)
	var canal = abs(hash(Vector3i(k.x, 0, 111))) % 5 == 0
	B.box(walk, Vector3(S * 0.5, 0.08, 14), Vector3(S - 24, 0.16, 4), true); B.box(walk, Vector3(S * 0.5, 0.08, S - 2), Vector3(S - 24, 0.16, 4), true)
	var fm = load("res://shaders/facade.gdshader")
	for bi in 2:
		for bj in 2:
			if canal and bj == 1: continue
			var c = Vector3(22 + bi * 22, 0, 26 + bj * 20); var w = 16.0 + hf(k.x * 2 + bi, k.y, 112) * 4; var d = 14.0; var hh = 20.0 + hf(k.x, k.y * 2 + bj, 113) * 60.0
			var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var col = Color(0.4 + hf(bi, bj, k.x) * 0.4, 0.42, 0.45, 0.2 if hh > 50 else 0.6)
			_facade_box(st, c, w, d, hh, col, hf(k.x, k.y, bi + bj * 3))
			st.generate_tangents(); var mi = MeshInstance3D.new(); mi.mesh = st.commit()
			var mat = ShaderMaterial.new(); mat.shader = fm
			mat.set_shader_parameter("brick_albedo", load("res://tex/brick_albedo.jpg")); mat.set_shader_parameter("brick_normal", load("res://tex/brick_normal.jpg")); mat.set_shader_parameter("noise_tex", Kit.noise_tex)
			mi.material_override = mat; B.root.add_child(mi); B.col(c + Vector3(0, hh * 0.5, 0), Vector3(w, hh, d))
	if canal:
		B.box(Kit.pbr("Concrete034", Color(0.5, 0.5, 0.5), 0.3), Vector3(S * 0.5, -1.5, 52), Vector3(S, 0.2, 14), false)
		B.quad(Kit.water(Color(0.01, 0.03, 0.05), Color(0.1, 0.15, 0.2), 0.08, 8.0), Vector3(0, -0.6, 59), Vector3(S, -0.6, 59), Vector3(S, -0.6, 45), Vector3(0, -0.6, 45))
		B.box(walk, Vector3(32, 0.2, 52), Vector3(5, 0.4, 14), true)
	for x in [12.0, 52.0]:
		B.prop("street_lamp_01", Vector3(x, 0.16, 12.5), PI, 1.0); ctx.lights.append([Vector3(x, 5.5, 11.5), Color(1, 0.8, 0.55), 3.5])
	if LA.exit_chunk(ctx, 5): LA.add_exit(B, ctx, B.root.position + Vector3(32, 0, 8), 12, "→ LEVEL 12", "sign")

static func _facade_box(st: SurfaceTool, c: Vector3, w: float, d: float, h: float, col: Color, seed: float) -> void:
	var x0 = c.x - w * 0.5; var x1 = c.x + w * 0.5; var z0 = c.z - d * 0.5; var z1 = c.z + d * 0.5
	var faces = [[Vector3(x0, 0, z1), Vector3(x1, 0, z1), w, Vector3(0, 0, 1)], [Vector3(x1, 0, z0), Vector3(x0, 0, z0), w, Vector3(0, 0, -1)], [Vector3(x1, 0, z1), Vector3(x1, 0, z0), d, Vector3(1, 0, 0)], [Vector3(x0, 0, z0), Vector3(x0, 0, z1), d, Vector3(-1, 0, 0)]]
	for f in faces:
		var a = f[0]; var b = f[1]; var L = f[2]
		var P = [a, b, b + Vector3(0, h, 0), a + Vector3(0, h, 0)]; var U = [Vector2(0, 0), Vector2(L, 0), Vector2(L, h), Vector2(0, h)]
		for k in [0, 2, 1, 0, 3, 2]: st.set_color(col); st.set_uv(U[k]); st.set_uv2(Vector2(seed, h)); st.set_normal(f[3]); st.add_vertex(P[k])

# 12 — Matrix: one bright white room
static func _l12(B, ctx) -> void:
	var white = Kit.flat(Color(0.95, 0.95, 0.95), 0.6)
	LA.floor_ceil(B, 16.0, 3.0, white, white)
	for s in [[Vector3(0, 0, 0), Vector3(16, 0, 0)], [Vector3(0, 0, 16), Vector3(16, 0, 16)], [Vector3(0, 0, 0), Vector3(0, 0, 16)], [Vector3(16, 0, 0), Vector3(16, 0, 16)]]: B.wall(white, s[0], s[1], 3.0, 0.2)
	B.box(Kit.flat(Color(0.8, 0.8, 0.8), 0.5), Vector3(8, 0.75, 8), Vector3(1.6, 0.05, 0.9)); B.box(Kit.flat(Color(0.8, 0.8, 0.8)), Vector3(8, 0.37, 8), Vector3(0.1, 0.74, 0.1), false)
	B.box(Kit.flat(Color(0.85, 0.85, 0.85)), Vector3(8, 0.45, 9.0), Vector3(0.45, 0.05, 0.45))
	LA.ceiling_lights(B, ctx, 16.0, 4.0, 3.0, Color(1, 1, 1), 1.6)
	LA.add_exit(B, ctx, B.root.position + Vector3(15.85, 0, 8), 13, "DOOR", "door", -PI / 2)

# 13 — endless apartment halls
static func _l13(B, ctx) -> void:
	var S = 36.0; var h = 2.7; var k: Vector2i = ctx.k
	var wall = Kit.pbr("PaintedPlaster017", Color(0.85, 0.78, 0.65), 0.5); var fl = Kit.pbr("WoodFloor051", Color(0.65, 0.55, 0.45), 0.5); var ceil = Kit.pbr("Plaster001", Color(0.9, 0.88, 0.82), 0.5)
	LA.floor_ceil(B, S, h, fl, ceil)
	for z in [16.0, 20.0]: B.wall(wall, Vector3(0, 0, z), Vector3(S, 0, z), h, 0.2)
	for x in [16.0, 20.0]:
		B.wall(wall, Vector3(x, 0, 0), Vector3(x, 0, 16), h, 0.2); B.wall(wall, Vector3(x, 0, 20), Vector3(x, 0, S), h, 0.2)
	var door = Kit.pbr("Wood097", Color(0.5, 0.35, 0.22), 1.0)
	for i in 4:
		for side in [15.88, 20.12]:
			var x = 2.0 + i * 4.0 + (18.0 if i >= 2 else 0.0)
			B.box(door, Vector3(x, 1.05, side), Vector3(0.9, 2.1, 0.04), false)
			LA.label3d(B.root, str(abs(k.x * 13 + k.y * 7 + i * 2 + (1 if side > 18 else 0)) % 290 + 1), Vector3(x, 2.25, side + (0.03 if side > 18 else -0.03)), 0.0 if side > 18 else PI, Color(0.9, 0.8, 0.5), 32, 0.006)
	LA.ceiling_lights(B, ctx, S, 4.0, h, Color(1, 0.92, 0.75), 1.0, func(x, z): return not ((z > 16 and z < 20) or (x > 16 and x < 20)))
	LA.items(ctx, S, 0.15, 0.02)
	if LA.exit_chunk(ctx, 5): LA.add_exit(B, ctx, B.root.position + Vector3(18, 0, 15.88), 14, "ELEVATOR ▲", "elevator", PI)

# 14 — Paradise: night forest, crimson grass, waterfalls
static func _l14(B, ctx) -> void:
	var S = 48.0; var k: Vector2i = ctx.k
	var grass = Kit.pbr("Grass004", Color(0.85, 0.15, 0.2), 0.2)
	_ground(B, S, grass)
	var trunk = Kit.pbr("Wood097", Color(0.3, 0.22, 0.25), 0.5)
	var leaf = Kit.flat(Color(0.15, 0.25, 0.5), 0.8, 0.0, 0.3); leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in ctx.rng.randi_range(5, 9):
		var p = Vector3(ctx.rng.randf_range(3, 45), 0, ctx.rng.randf_range(3, 45)); var hh = ctx.rng.randf_range(8, 16)
		B.cyl(trunk, p, p + Vector3(ctx.rng.randf_range(-1, 1), hh, ctx.rng.randf_range(-1, 1)), 0.35, 8, true)
		for j in 4: B.blob(leaf, p + Vector3(ctx.rng.randf_range(-2.5, 2.5), hh + ctx.rng.randf_range(-1.5, 1.0), ctx.rng.randf_range(-2.5, 2.5)), Vector3(2.6, 1.6, 2.6) * ctx.rng.randf_range(0.7, 1.2))
	if abs(hash(Vector3i(k.x, k.y, 141))) % 4 == 0:
		var rock = Kit.pbr("Rock064", Color(0.35, 0.3, 0.38), 0.1)
		B.box(rock, Vector3(24, 8, 40), Vector3(20, 16, 6))
		var fall = Kit.water(Color(0.6, 0.7, 0.9), Color(0.8, 0.9, 1.0), 0.0, 1.0)
		B.quad(fall, Vector3(20, 0, 36.9), Vector3(28, 0, 36.9), Vector3(28, 16, 36.9), Vector3(20, 16, 36.9))
		B.quad(Kit.water(Color(0.05, 0.08, 0.2), Color(0.3, 0.4, 0.7), 0.1, 5.0), Vector3(14, 0.05, 36), Vector3(34, 0.05, 36), Vector3(34, 0.05, 26), Vector3(14, 0.05, 26))
	for i in 12:
		var p = Vector3(ctx.rng.randf_range(0, S), ctx.rng.randf_range(0.5, 3.0), ctx.rng.randf_range(0, S))
		B.box(Kit.flat(Color(1, 0.9, 0.5), 0.5, 0.0, 6.0), p, Vector3(0.05, 0.05, 0.05), false)
	ctx.lights.append([Vector3(24, 6, 24), Color(0.6, 0.4, 0.9), 1.2])
	if LA.exit_chunk(ctx, 5): LA.add_exit(B, ctx, B.root.position + Vector3(24, 0, 24), 15, "CAVE →", "vortex")

# 15 — Futuristic halls
static func _l15(B, ctx) -> void:
	var S = 40.0; var h = 3.4
	var panel = Kit.pbr("Tiles141", Color(0.92, 0.95, 0.98), 0.4, 0.3, true, {"metal": 0.2}); var fl = Kit.pbr("Metal064", Color(0.55, 0.58, 0.62), 0.5, 0.5, true, {"metal": 0.7})
	LA.floor_ceil(B, S, h, fl, panel)
	LA.maze_walls(B, ctx, S, 5.0, h, panel, 0.35, 0.2, 151)
	var strip = Kit.flat(Color(0.2, 0.85, 1.0), 0.3, 0.0, 4.0)
	for z in [0.15, 39.85]: B.box(strip, Vector3(20, 0.05, z), Vector3(40, 0.04, 0.04), false)
	var k: Vector2i = ctx.k
	if abs(hash(Vector3i(k.x, k.y, 152))) % 3 == 0:
		var glass = Kit.flat(Color(0.5, 0.7, 0.8), 0.02, 0.4); B.box(glass, Vector3(20, 1.7, 30), Vector3(10, 2.6, 0.05), false)
		for i in 3:
			var p = Vector3(16 + i * 4, 1.0, 34); B.box(Kit.flat(Color(0.3, 0.32, 0.35), 0.3, 0.8), p, Vector3(2, 2, 2))
			B.box(Kit.flat(Color(1, 0.3, 0.2), 0.3, 0.0, 5.0), p + Vector3(0, 1.1, 1.01), Vector3(0.2, 0.2, 0.02), false)
	LA.ceiling_lights(B, ctx, S, 5.0, h, Color(0.85, 0.95, 1.0), 1.2, func(x, z): return hf(int(x) + k.x * 40, int(z) + k.y * 40, 153) < 0.35)
	LA.items(ctx, S, 0.15)
	if LA.exit_chunk(ctx, 5): LA.add_exit(B, ctx, B.root.position + Vector3(20, 0, 20.1), 16, "SEALED DOOR", "steel")

# 16 — rainforest, low gravity
static func _l16(B, ctx) -> void:
	var S = 56.0
	_ground(B, S, Kit.pbr("Ground037", Color(0.45, 0.55, 0.35), 0.15))
	var trunk = Kit.pbr("Wood097", Color(0.45, 0.38, 0.28), 0.4); var leaf = Kit.flat(Color(0.18, 0.4, 0.15), 0.85); leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in ctx.rng.randi_range(6, 11):
		var p = Vector3(ctx.rng.randf_range(3, 53), 0, ctx.rng.randf_range(3, 53)); var hh = ctx.rng.randf_range(14, 30)
		B.cyl(trunk, p, p + Vector3(0, hh, 0), ctx.rng.randf_range(0.5, 1.2), 10, true)
		for j in 5: B.blob(leaf, p + Vector3(ctx.rng.randf_range(-3.5, 3.5), hh + ctx.rng.randf_range(-1.5, 1.5), ctx.rng.randf_range(-3.5, 3.5)), Vector3(3.6, 2.2, 3.6) * ctx.rng.randf_range(0.7, 1.2))
		for j in 2: B.prop("shrub_01", p + Vector3(ctx.rng.randf_range(-3, 3), 0, ctx.rng.randf_range(-3, 3)), ctx.rng.randf() * TAU, ctx.rng.randf_range(1.5, 3.0))
	for i in ctx.rng.randi_range(2, 5):
		var p = Vector3(ctx.rng.randf_range(4, 52), ctx.rng.randf_range(3, 10), ctx.rng.randf_range(4, 52)); B.box(Kit.pbr("Rock058", Color(0.5, 0.55, 0.45), 0.2), p, Vector3(4, 1.0, 4))
	if LA.exit_chunk(ctx, 5): LA.add_exit(B, ctx, B.root.position + Vector3(28, 0, 28), 17, "LEVEL KEY →", "vortex")

# 17 — The Carrier: ship passages
static func _l17(B, ctx) -> void:
	var S = 40.0; var h = 2.5
	var steel = Kit.pbr("Metal064", Color(0.55, 0.57, 0.55), 0.6, 0.7, true, {"metal": 0.6}); var deck = Kit.pbr("CorrugatedSteel007A", Color(0.4, 0.42, 0.4), 0.5, 0.8, true, {"metal": 0.5})
	LA.floor_ceil(B, S, h, deck, steel)
	for side in [18.5, 21.5]: B.wall(steel, Vector3(0, 0, side), Vector3(S, 0, side), h, 0.2, [10.0, 1.0, 2.0])
	B.wall(steel, Vector3(0, 0, 18.5), Vector3(0, 0, 21.5), h, 0.3, [1.5, 1.1, 1.9]); B.wall(steel, Vector3(20, 0, 18.5), Vector3(20, 0, 21.5), h, 0.3, [1.5, 1.1, 1.9])
	for x in range(0, 40, 4): B.cyl(Kit.pbr("Rust009", Color(0.6, 0.6, 0.55), 1.0, 1.0, true, {"metal": 0.6}), Vector3(x, 2.3, 18.75), Vector3(x + 4, 2.3, 18.75), 0.08, 6)
	for x in [5.0, 15.0, 25.0, 35.0]: B.box(LA.panel_mat(Color(1, 0.35, 0.25), 2.0), Vector3(x, h - 0.05, 20), Vector3(0.4, 0.05, 0.2), false); ctx.lights.append([Vector3(x, h - 0.3, 20), Color(1, 0.4, 0.3), 1.2])
	if LA.exit_chunk(ctx, 4, 1): LA.add_exit(B, ctx, B.root.position + Vector3(10, 0, 21.4), 18, "EXIT", "steel", PI)

# 18 — Memories: daycare
static func _l18(B, ctx) -> void:
	var S = 32.0; var h = 3.0
	var cols = [Color(1, 0.75, 0.75), Color(0.75, 0.85, 1), Color(0.8, 1, 0.8), Color(1, 0.95, 0.7)]
	var wall = Kit.pbr("Plaster001", cols[abs(hash(ctx.k)) % 4], 0.5); var fl = Kit.pbr("Tiles141", Color(0.9, 0.85, 0.7), 0.5)
	LA.floor_ceil(B, S, h, fl, Kit.pbr("Plaster001", Color(1, 1, 0.95), 0.5))
	LA.maze_walls(B, ctx, S, 8.0, h, wall, 0.4, 0.6, 181, 0)
	for i in ctx.rng.randi_range(6, 14):
		var p = Vector3(ctx.rng.randf_range(1, 31), 0.15, ctx.rng.randf_range(1, 31)); var c = [Color(1, 0.2, 0.2), Color(0.2, 0.4, 1), Color(1, 0.85, 0.1), Color(0.2, 0.8, 0.3)][ctx.rng.randi() % 4]
		B.box(Kit.flat(c, 0.6), p, Vector3(0.3, 0.3, 0.3), true)
	for i in 3:
		var p = Vector3(ctx.rng.randf_range(4, 28), 0, ctx.rng.randf_range(4, 28)); B.box(Kit.flat(Color(0.95, 0.6, 0.3), 0.6), p + Vector3(0, 0.45, 0), Vector3(1.4, 0.05, 0.8)); B.box(Kit.flat(Color(0.3, 0.6, 1.0)), p + Vector3(0, 0.25, 0.7), Vector3(0.35, 0.3, 0.35))
	LA.label3d(B.root, ["MOMMY", "♥ HOME ♥", "my dog", "ME"][abs(hash(ctx.k)) % 4], Vector3(ctx.rng.randf_range(4, 28), 1.6, 0.12), 0.0, cols[ctx.rng.randi() % 4], 64, 0.01)
	LA.ceiling_lights(B, ctx, S, 4.0, h, Color(1, 0.92, 0.8), 1.2)
	if LA.exit_chunk(ctx, 4): LA.add_exit(B, ctx, B.root.position + Vector3(16, 0, 16), 19, "NAP ROOM", "door")

# 19 — Attic floorboards
static func _l19(B, ctx) -> void:
	var S = 32.0
	var wood = Kit.pbr("WoodFloor051", Color(0.5, 0.38, 0.28), 0.5); var beams = Kit.pbr("Wood097", Color(0.4, 0.3, 0.22), 0.6)
	_ground(B, S, wood)
	for x in range(0, 32, 4):
		B.quad(beams, Vector3(x, 0.5, 0), Vector3(x + 4, 0.5, 0), Vector3(x + 4, 3.5, 16), Vector3(x, 3.5, 16))
		B.quad(beams, Vector3(x + 4, 0.5, 32), Vector3(x, 0.5, 32), Vector3(x, 3.5, 16), Vector3(x + 4, 3.5, 16))
		B.cyl(beams, Vector3(x, 0, 16), Vector3(x, 3.5, 16), 0.1, 6, true)
	var glow = Kit.flat(Color(1, 0.55, 0.15), 0.6, 0.0, 3.0)
	for i in ctx.rng.randi_range(4, 9):
		var p = Vector3(ctx.rng.randf_range(2, 30), 0.005, ctx.rng.randf_range(6, 26)); B.box(glow, p, Vector3(ctx.rng.randf_range(0.6, 1.8), 0.01, 0.03), false)
		if i < 3: ctx.lights.append([p + Vector3(0, 0.3, 0), Color(1, 0.55, 0.2), 0.7])
	for i in ctx.rng.randi_range(2, 6): B.prop(["cardboard_box_01", "wooden_crate_01", "vintage_suitcase" if false else "Barrel_01"][ctx.rng.randi() % 3], Vector3(ctx.rng.randf_range(2, 30), 0, ctx.rng.randf_range(6, 26)), ctx.rng.randf() * TAU, 0.9, Vector3(0.8, 0.8, 0.8))
	var web = Kit.flat(Color(0.85, 0.85, 0.85, 0.3), 1.0); web.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 4:
		var x = ctx.rng.randi_range(0, 7) * 4.0; B.quad(web, Vector3(x, 2.5, 10), Vector3(x + 4, 2.5, 10), Vector3(x + 4, 3.0, 12), Vector3(x, 3.0, 12))
	LA.items(ctx, S, 0.15)
	if LA.exit_chunk(ctx, 4): LA.add_exit(B, ctx, B.root.position + Vector3(16, 0, 16), 20, "HATCH", "hatch")

# 20 — Fun Zone
static func _l20(B, ctx) -> void:
	var S = 40.0; var h = 5.0
	var fl = Kit.pbr("Carpet016", Color(0.4, 0.3, 0.7), 0.5); var wall = Kit.pbr("Plaster001", Color(0.95, 0.9, 0.8), 0.4)
	LA.floor_ceil(B, S, h, fl, wall)
	LA.maze_walls(B, ctx, S, 10.0, h, wall, 0.3, 0.7, 201, 0)
	var cols = [Color(1, 0.3, 0.3), Color(0.2, 0.7, 1), Color(1, 0.85, 0.2), Color(0.3, 0.9, 0.4)]
	for i in ctx.rng.randi_range(3, 7):
		var p = Vector3(ctx.rng.randf_range(3, 37), 0, ctx.rng.randf_range(3, 37))
		B.cyl(Kit.flat(cols[i % 4], 0.4), p, p + Vector3(0, 2.5, 0), 0.12, 8, true); B.box(Kit.flat(cols[(i + 1) % 4], 0.4), p + Vector3(0, 2.6, 0), Vector3(2.5, 0.2, 2.5))
		B.quad(Kit.flat(cols[(i + 2) % 4], 0.3), p + Vector3(1.2, 2.5, -0.6), p + Vector3(1.2, 2.5, 0.6), p + Vector3(4, 0.02, 0.6), p + Vector3(4, 0.02, -0.6))
	var gel = Kit.flat(Color(1, 0.5, 0.05, 0.8), 0.1, 0.0, 1.2); gel.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 3: B.box(gel, Vector3(ctx.rng.randf_range(2, 38), 0.02, ctx.rng.randf_range(2, 38)), Vector3(ctx.rng.randf_range(0.4, 1.2), 0.03, ctx.rng.randf_range(0.4, 1.2)), false)
	LA.ceiling_lights(B, ctx, S, 5.0, h, Color(1, 0.97, 0.9), 1.4)
	if LA.exit_chunk(ctx, 5): LA.add_exit(B, ctx, B.root.position + Vector3(20, 0, 20), 21, "THE ELECTRIC →", "arch")

# 21 — Numbered doors: four hallways, each door goes somewhere random
static func _l21(B, ctx) -> void:
	var S = 32.0; var h = 3.0; var k: Vector2i = ctx.k
	var wall = Kit.pbr("Wallpaper001A", Color(0.75, 0.8, 0.85), 0.7); var fl = Kit.pbr("WoodFloor051", Color(0.6, 0.5, 0.4), 0.5); var ceil = Kit.pbr("OfficeCeiling001", Color(0.9, 0.9, 0.9), 0.42)
	var along_x = k.y == 0; var along_z = k.x == 0
	if not (along_x or along_z): return
	LA.floor_ceil(B, S, h, fl, ceil)
	if k == Vector2i(0, 0):
		B.box(Kit.pbr("Wood097", Color(0.45, 0.3, 0.2), 1.0), Vector3(16, 0.4, 16), Vector3(2.0, 0.8, 1.0)); B.box(Kit.flat(Color(0.3, 0.2, 0.15)), Vector3(16, 0.25, 17.2), Vector3(0.5, 0.5, 0.5))
	if along_x and k != Vector2i(0, 0):
		for z in [14.0, 18.0]: B.wall(wall, Vector3(0, 0, z), Vector3(S, 0, z), h, 0.2)
	if along_z and k != Vector2i(0, 0):
		for x in [14.0, 18.0]: B.wall(wall, Vector3(x, 0, 0), Vector3(x, 0, S), h, 0.2)
	if k != Vector2i(0, 0):
		for i in 4:
			var t2 = 4.0 + i * 8.0
			for side in [-1, 1]:
				var pos = Vector3(t2, 0, 16.0 + side * 1.88) if along_x else Vector3(16.0 + side * 1.88, 0, t2)
				var num = abs(k.x * 8 + k.y * 8 + i * 2 + (side + 1) / 2) + 1
				LA.add_exit(B, ctx, B.root.position + pos, -2, "Nº %d" % num, "door", (0.0 if side < 0 else PI) if along_x else (PI / 2 if side < 0 else -PI / 2))
	LA.ceiling_lights(B, ctx, S, 4.0, h, Color(1, 0.95, 0.85), 1.1, func(x, z): return not ((along_x and abs(z - 16) < 2) or (along_z and abs(x - 16) < 2)))

# 22 — car park ruins
static func _l22(B, ctx) -> void:
	var S = 48.0; var h = 3.2
	var conc = Kit.pbr("Concrete049", Color(0.62, 0.62, 0.62), 0.25); var ceil = Kit.pbr("Concrete046", Color(0.45, 0.45, 0.45), 0.3)
	LA.floor_ceil(B, S, h, conc, ceil)
	for a in 4:
		for b in 4: B.box(conc, Vector3(a * 12 + 6, h * 0.5, b * 12 + 6), Vector3(0.8, h, 0.8))
	var line = Kit.flat(Color(0.9, 0.85, 0.4), 0.6)
	for i in 16: B.box(line, Vector3(i * 3.0, 0.01, 4), Vector3(0.1, 0.01, 5), false)
	for i in ctx.rng.randi_range(2, 6):
		var p = Vector3(ctx.rng.randi_range(0, 15) * 3.0 + 1.5, 0, ctx.rng.randf_range(2, 7)); var c = [Color(0.5, 0.1, 0.1), Color(0.2, 0.25, 0.35), Color(0.6, 0.6, 0.6), Color(0.15, 0.15, 0.15)][ctx.rng.randi() % 4]
		B.box(Kit.flat(c, 0.35, 0.5), p + Vector3(0, 0.7, 0), Vector3(1.8, 0.9, 4.2)); B.box(Kit.flat(c.darkened(0.2), 0.35, 0.5), p + Vector3(0, 1.35, -0.2), Vector3(1.6, 0.6, 2.2), false)
		B.box(Kit.flat(Color(0.02, 0.02, 0.03), 0.05), p + Vector3(0, 1.35, -0.2), Vector3(1.62, 0.45, 2.0), false)
	for i in ctx.rng.randi_range(0, 3):
		var p = Vector3(ctx.rng.randf_range(3, 45), 0, ctx.rng.randf_range(14, 45)); B.box(Kit.flat(Color(0.7, 0.7, 0.72), 0.3, 0.9), p + Vector3(0, 0.6, 0), Vector3(0.6, 0.5, 0.9), false)
	for a in 4:
		for b in 4:
			if ctx.rng.randf() < 0.45: B.box(LA.panel_mat(Color(0.9, 1, 0.95), 2.4), Vector3(a * 12 + 6, h - 0.05, b * 12 + 1), Vector3(1.4, 0.05, 0.2), false); ctx.lights.append([Vector3(a * 12 + 6, h - 0.4, b * 12 + 1), Color(0.9, 1, 0.95), 1.8])
	LA.items(ctx, S, 0.2)
	if LA.exit_chunk(ctx, 5): LA.add_exit(B, ctx, B.root.position + Vector3(24, 0, 24), 23, "RAMP ↗ EXIT", "sign")

# 23 — Petrified garden
static func _l23(B, ctx) -> void:
	var S = 48.0
	var stone = Kit.pbr("Rock064", Color(0.55, 0.53, 0.5), 0.12)
	_ground(B, S, Kit.pbr("Rock058", Color(0.45, 0.43, 0.4), 0.15))
	for i in ctx.rng.randi_range(4, 8):
		var p = Vector3(ctx.rng.randf_range(3, 45), 0, ctx.rng.randf_range(3, 45)); var hh = ctx.rng.randf_range(20, 45); var r = ctx.rng.randf_range(1.5, 3.5)
		var top = p + Vector3(ctx.rng.randf_range(-8, 8), hh, ctx.rng.randf_range(-8, 8))
		B.cyl(stone, p, top, r, 10, true)
		for j in 3:
			var bp = p.lerp(top, ctx.rng.randf_range(0.3, 0.9)); B.cyl(stone, bp, bp + Vector3(ctx.rng.randf_range(-12, 12), ctx.rng.randf_range(-2, 8), ctx.rng.randf_range(-12, 12)), r * 0.4, 8, false)
	ctx.lights.append([Vector3(24, 10, 24), Color(0.9, 0.85, 0.7), 1.5])
	if LA.exit_chunk(ctx, 5): LA.add_exit(B, ctx, B.root.position + Vector3(24, 0, 24), 24, "TUNNEL →", "vortex")

# 24 — The Moon
static func _l24(B, ctx) -> void:
	var S = 64.0; var k: Vector2i = ctx.k
	var reg = Kit.pbr("Concrete046", Color(0.78, 0.78, 0.8), 0.06)
	_ground(B, S, reg)
	for i in ctx.rng.randi_range(1, 4):
		var c = Vector3(ctx.rng.randf_range(8, 56), 0, ctx.rng.randf_range(8, 56)); var r = ctx.rng.randf_range(3, 9)
		for a in 16:
			var an = TAU * a / 16.0; B.box(reg, c + Vector3(sin(an) * r, 0.3, cos(an) * r), Vector3(r * 0.45, 0.6, r * 0.45).rotated(Vector3.UP, an) if false else Vector3(r * 0.4, 0.6, r * 0.4))
	if k == Vector2i(0, 0):
		var earth = MeshInstance3D.new(); var sm = SphereMesh.new(); sm.radius = 60; sm.height = 120; earth.mesh = sm
		var em = StandardMaterial3D.new(); em.albedo_texture = load("res://tex/grass.webp"); em.albedo_color = Color(0.4, 0.6, 1.0); em.emission_enabled = true; em.emission = Color(0.15, 0.3, 0.6); em.emission_energy_multiplier = 1.0
		earth.material_override = em; earth.position = Vector3(200, 260, -600); B.root.add_child(earth)
		for i in 300:
			var st = MeshInstance3D.new(); var bm = BoxMesh.new(); bm.size = Vector3.ONE * 1.5; st.mesh = bm; st.material_override = Kit.flat(Color(1, 1, 1), 1.0, 0.0, 4.0)
			var d = Vector3(randf_range(-1, 1), randf_range(0.15, 1), randf_range(-1, 1)).normalized() * 900.0; st.position = d; B.root.add_child(st)
	if LA.exit_chunk(ctx, 4): LA.add_exit(B, ctx, B.root.position + Vector3(32, 0, 32), 25, "LUNAR HATCH", "hatch")

# 25 — Quarter hub arcades
static func _l25(B, ctx) -> void:
	var S = 40.0; var h = 6.0
	var wall = Kit.pbr("Plaster001", Color(0.45, 0.12, 0.15), 0.4); var fl = Kit.pbr("Carpet016", Color(0.3, 0.15, 0.2), 0.5)
	LA.floor_ceil(B, S, h, fl, wall)
	LA.maze_walls(B, ctx, S, 10.0, h, wall, 0.35, 0.8, 251, 0)
	for i in ctx.rng.randi_range(6, 12):
		var p = Vector3(ctx.rng.randi_range(1, 9) * 4.0, 0, ctx.rng.randf_range(2, 38)); var yaw = (ctx.rng.randi() % 4) * PI / 2
		B.box(Kit.flat(Color(0.06, 0.06, 0.08), 0.5), p + Vector3(0, 0.95, 0), Vector3(0.9, 1.9, 0.9))
		var sc = [Color(0.2, 1, 0.5), Color(1, 0.3, 0.8), Color(0.3, 0.7, 1), Color(1, 0.9, 0.2)][ctx.rng.randi() % 4]
		B.box(Kit.flat(sc, 0.3, 0.0, 3.0), p + Vector3(0, 1.35, 0.46), Vector3(0.6, 0.5, 0.02), false)
		if i < 3: ctx.lights.append([p + Vector3(0, 1.4, 1.0), sc, 0.8])
	LA.ceiling_lights(B, ctx, S, 10.0, h, Color(1, 0.85, 0.7), 1.2)
	LA.items(ctx, S, 0.25)
	if LA.exit_chunk(ctx, 5): LA.add_exit(B, ctx, B.root.position + Vector3(20, 0, 20), 26, "INSERT COIN → BOARD", "arch")

# 26 — SS Fun =)
static func _l26(B, ctx) -> void:
	var S = 48.0; var k: Vector2i = ctx.k
	B.quad(Kit.water(Color(0.02, 0.08, 0.05), Color(0.15, 0.35, 0.25), 0.4, 25.0), Vector3(0, -6, S), Vector3(S, -6, S), Vector3(S, -6, 0), Vector3(0, -6, 0))
	if k.y != 0: return
	var white = Kit.flat(Color(0.92, 0.92, 0.9), 0.4, 0.2); var deck = Kit.pbr("WoodFloor051", Color(0.7, 0.6, 0.45), 0.4)
	B.box(deck, Vector3(S * 0.5, -0.1, 24), Vector3(S, 0.2, 18)); B.box(white, Vector3(S * 0.5, -4, 24), Vector3(S, 7.6, 18.4), true, 63 - 16)
	for z in [15.2, 32.8]: B.box(white, Vector3(S * 0.5, 0.55, z), Vector3(S, 1.1, 0.08))
	B.box(white, Vector3(S * 0.5, 2.5, 24), Vector3(S * 0.6, 5, 8))
	for i in 6: B.box(Kit.flat(Color(0.02, 0.03, 0.05), 0.1), Vector3(6 + i * 7, 3.0, 19.95), Vector3(3, 1.2, 0.02), false)
	LA.label3d(B.root, "SS FUN =)", Vector3(S * 0.5, 4.2, 19.9), PI, Color(0.2, 0.9, 0.4), 128, 0.02)
	for i in 4: B.box(Kit.flat(Color(0.3, 0.5, 0.8), 0.5), Vector3(8 + i * 10, 0.35, 30), Vector3(0.7, 0.3, 1.8))
	ctx.lights.append([Vector3(24, 4, 24), Color(0.7, 1, 0.8), 2.0])
	if k.x >= 1 and LA.exit_chunk(ctx, 2, 1): LA.add_exit(B, ctx, B.root.position + Vector3(24, 0, 28.0), 27, "BELOW DECK", "hatch")

# 27 — Bunker springs (finite)
static func _l27(B, ctx) -> void:
	var S = 24.0; var conc = Kit.pbr("Concrete034", Color(0.6, 0.6, 0.58), 0.4)
	LA.floor_ceil(B, S, 4.0, Kit.pbr("Tiles141", Color(0.7, 0.75, 0.75), 0.5), conc)
	for s in [[Vector3(0, 0, 0), Vector3(S, 0, 0)], [Vector3(0, 0, S), Vector3(S, 0, S)], [Vector3(0, 0, 0), Vector3(0, 0, S)], [Vector3(S, 0, 0), Vector3(S, 0, S)]]: B.wall(conc, s[0], s[1], 4.0, 0.3)
	B.box(conc, Vector3(12, -0.6, 14), Vector3(10, 0.2, 8), false)
	B.quad(Kit.water(Color(0.15, 0.3, 0.3), Color(0.5, 0.7, 0.7), 0.05, 2.0), Vector3(7, 0.3, 18), Vector3(17, 0.3, 18), Vector3(17, 0.3, 10), Vector3(7, 0.3, 10))
	LA.ceiling_lights(B, ctx, S, 6.0, 4.0, Color(1, 0.9, 0.75), 1.3)
	LA.add_exit(B, ctx, B.root.position + Vector3(12, 0, 23.8), 28, "STEEL HATCH", "steel", PI)

# 28 — Final Virtue
static func _l28(B, ctx) -> void:
	var S = 48.0; var k: Vector2i = ctx.k
	_ground(B, S, Kit.pbr("PavingStones138", Color(0.65, 0.6, 0.55), 0.3))
	var stone = Kit.pbr("Bricks105", Color(0.75, 0.7, 0.6), 0.4)
	for bi in 2:
		var c = Vector3(14 + bi * 22, 0, 30); var hh = 6.0 + hf(k.x, bi, 281) * 6.0
		B.box(stone, c + Vector3(0, hh * 0.5, 0), Vector3(10, hh, 10))
		B.box(Kit.flat(Color(0.03, 0.03, 0.03)), c + Vector3(0, 1.1, -5.02), Vector3(1.4, 2.2, 0.02), false)
	if abs(hash(k)) % 3 == 0:
		B.cyl(Kit.flat(Color(0.3, 0.3, 0.3), 0.5, 0.6), Vector3(24, 0, 14), Vector3(24, 6, 14), 0.06)
		LA.label3d(B.root, ["FORTITUDE", "JUSTICE", "TEMPERANCE", "PRUDENCE"][abs(hash(k)) % 4], Vector3(24, 5, 14.1), 0.0, Color(0.95, 0.85, 0.5), 96, 0.012)
	if LA.exit_chunk(ctx, 5): LA.add_exit(B, ctx, B.root.position + Vector3(24, 0, 22), 29, "THE GATE", "arch")

# 29 — Hyperian: island + mountains + almond water rivers
static func _l29(B, ctx) -> void:
	var S = 64.0; var k: Vector2i = ctx.k
	var R = max(abs(k.x), abs(k.y))
	B.quad(Kit.water(Color(0.02, 0.1, 0.2), Color(0.1, 0.4, 0.5), 0.3, 20.0), Vector3(0, -0.5, S), Vector3(S, -0.5, S), Vector3(S, -0.5, 0), Vector3(0, -0.5, 0))
	if R > 2: return
	var g = Kit.pbr("Grass004", Color(0.55, 0.85, 0.35), 0.15); var rock = Kit.pbr("Rock064", Color(0.55, 0.55, 0.55), 0.06)
	var N = 16; var cs = S / N
	var hgt = func(x, z): return _h29(k, S, x, z)
	for i in N:
		for j in N:
			var a = Vector3(i * cs, hgt.call(i * cs, j * cs), j * cs); var b = Vector3((i + 1) * cs, hgt.call((i + 1) * cs, j * cs), j * cs)
			var c = Vector3((i + 1) * cs, hgt.call((i + 1) * cs, (j + 1) * cs), (j + 1) * cs); var d = Vector3(i * cs, hgt.call(i * cs, (j + 1) * cs), (j + 1) * cs)
			B.quad(rock if (a.y > 18.0) else g, d, c, b, a)
	var faces = PackedVector3Array()
	for i in N:
		for j in N:
			var a = Vector3(i * cs, hgt.call(i * cs, j * cs), j * cs); var b = Vector3((i + 1) * cs, hgt.call((i + 1) * cs, j * cs), j * cs)
			var c = Vector3((i + 1) * cs, hgt.call((i + 1) * cs, (j + 1) * cs), (j + 1) * cs); var d = Vector3(i * cs, hgt.call(i * cs, (j + 1) * cs), (j + 1) * cs)
			faces.append_array([a, b, c, a, c, d])
	var sh = ConcavePolygonShape3D.new(); sh.set_faces(faces); var cs2 = CollisionShape3D.new(); cs2.shape = sh; B.body.add_child(cs2)
	if k.x == 0:
		var river = Kit.water(Color(0.6, 0.55, 0.45), Color(0.9, 0.85, 0.7), 0.05, 2.0)
		for j in N:
			var z0 = j * cs; var z1 = z0 + cs
			B.quad(river, Vector3(28, hgt.call(30, z1) + 0.15, z1), Vector3(34, hgt.call(30, z1) + 0.15, z1), Vector3(34, hgt.call(30, z0) + 0.15, z0), Vector3(28, hgt.call(30, z0) + 0.15, z0))
		ctx.items.append([Vector3(26, hgt.call(26, 20) + 0.05, 20), "almond"])
	if k == Vector2i(0, 0): LA.add_exit(B, ctx, B.root.position + Vector3(4, hgt.call(4, 4), 4), 30, "SUMMIT GATE ↑", "vortex")

static func _h29(k: Vector2i, S: float, x: float, z: float) -> float:
	var wx = k.x * S + x; var wz = k.y * S + z; var d = Vector2(wx, wz).length()
	return max(-2.0, 30.0 * exp(-d * d / 9000.0) - 4.0 + sin(wx * 0.05) * cos(wz * 0.04) * 3.0)

# 30 — Sky islands; the way OUT
static func _l30(B, ctx) -> void:
	var S = 64.0; var k: Vector2i = ctx.k
	var island = k == Vector2i(0, 0) or abs(hash(Vector3i(k.x, k.y, 301))) % 3 == 0
	if not island: return
	var y = 0.0 if k == Vector2i(0, 0) else hf(k.x, k.y, 302) * 16.0 - 8.0
	var r = 18.0 + hf(k.x, k.y, 303) * 10.0
	var g = Kit.pbr("Grass004", Color(0.6, 0.9, 0.4), 0.15); var rock = Kit.pbr("Rock058", Color(0.5, 0.48, 0.45), 0.1)
	var c = Vector3(32, y, 32)
	B.box(g, c + Vector3(0, -0.5, 0), Vector3(r * 2, 1, r * 2))
	for i in 4: B.box(rock, c + Vector3(0, -2.5 - i * 2.5, 0), Vector3(r * 2 * (1.0 - i * 0.22), 2.5, r * 2 * (1.0 - i * 0.22)), false)
	for i in ctx.rng.randi_range(1, 4): B.prop("shrub_01", c + Vector3(ctx.rng.randf_range(-r + 2, r - 2), 0, ctx.rng.randf_range(-r + 2, r - 2)), ctx.rng.randf() * TAU, ctx.rng.randf_range(1, 2))
	# stepping stones toward neighbours
	for d in [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1)]:
		for s in 4: B.box(rock, c + d * (r + 4 + s * 6.0) + Vector3(0, -0.5 + s * 0.4, 0), Vector3(3, 0.8, 3))
	var far = max(abs(k.x), abs(k.y)) >= 2 and abs(hash(Vector3i(k.x, k.y, 304))) % 4 == 0
	if far: LA.add_exit(B, ctx, B.root.position + c + Vector3(0, 0, 0), -1, "EXIT → THE FRONTROOMS", "door")
