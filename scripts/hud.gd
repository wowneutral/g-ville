extends CanvasLayer
## HUD (minimap, stars, money, speedo, subtitles, feed), menus, big map.

var g
var W
var root: Control
var map_img: Image
var map_tex: Texture2D
var MAP_X0 = -920.0
var MAP_Z0 = -800.0
const MAP_S = 2.0   # meters per pixel
var mini: Control
var bigmap: Control
var lbl_money: Label
var lbl_stars: Label
var lbl_info: Label
var lbl_speed: Label
var lbl_road: Label
var speed_box: Control
var help_box: PanelContainer
var help_lbl: RichTextLabel
var help_t = 0.0
var obj_lbl: RichTextLabel
var sub_lbl: RichTextLabel
var sub_t = 0.0
var center_box: VBoxContainer
var center_big: Label
var center_small: Label
var center_t = 0.0
var radio_lbl: Label
var radio_t = 0.0
var prompt_lbl: RichTextLabel
var timer_lbl: Label
var feed_box: VBoxContainer
var flash_rect: ColorRect
var tint_rect: ColorRect
var switch_box: Control
var title: Control
var pause_menu: Control
var settings: Control
var missions_panel: Control
var credits_panel: Control
var money_shown = 0.0
var font_bold: SystemFont
var _bars: Control
var cross: Control
var lbl_wpn: Label
var minimal = false

func setup(game) -> void:
	g = game; W = game.W; layer = 5
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root)
	font_bold = SystemFont.new(); font_bold.font_names = PackedStringArray(["Helvetica Neue", "Arial Black", "Arial", "Liberation Sans", "DejaVu Sans"]); font_bold.font_weight = 800
	var th = Theme.new(); th.default_font = font_bold; th.default_font_size = 18; root.theme = th
	_build_map_image()
	tint_rect = _rect(Color(0.4, 0.4, 0.4, 0.0)); tint_rect.material = _desat_mat()
	flash_rect = _rect(Color(1, 0, 0, 0))
	# minimap + bars
	mini = Control.new(); mini.position = Vector2(28, 0); mini.size = Vector2(300, 190); mini.anchor_top = 1; mini.anchor_bottom = 1; mini.offset_top = -232; mini.offset_bottom = -42
	mini.draw.connect(_draw_mini); mini.clip_contents = true; root.add_child(mini)
	_bars = Control.new(); _bars.anchor_top = 1; _bars.anchor_bottom = 1; _bars.offset_top = -38; _bars.offset_bottom = -26; _bars.position.x = 28; _bars.size = Vector2(300, 12); _bars.draw.connect(_draw_bars); root.add_child(_bars)
	# top right
	var tr = VBoxContainer.new(); tr.anchor_left = 1; tr.anchor_right = 1; tr.offset_left = -420; tr.offset_right = -30; tr.offset_top = 24; tr.alignment = BoxContainer.ALIGNMENT_BEGIN; root.add_child(tr)
	lbl_money = _label("$0", 40, Color(0.45, 0.85, 0.42)); lbl_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; tr.add_child(lbl_money)
	lbl_stars = _label("", 34, Color(1, 1, 1)); lbl_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; tr.add_child(lbl_stars)
	lbl_info = _label("", 16, Color(1, 1, 1, 0.85)); lbl_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; tr.add_child(lbl_info)
	lbl_wpn = _label("", 20, Color(1, 1, 1, 0.9)); lbl_wpn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; tr.add_child(lbl_wpn)
	cross = Control.new(); cross.set_anchors_preset(Control.PRESET_FULL_RECT); cross.mouse_filter = Control.MOUSE_FILTER_IGNORE; cross.draw.connect(_draw_cross); root.add_child(cross)
	# speedo
	speed_box = VBoxContainer.new(); speed_box.anchor_left = 1; speed_box.anchor_right = 1; speed_box.anchor_top = 1; speed_box.anchor_bottom = 1
	speed_box.offset_left = -360; speed_box.offset_right = -34; speed_box.offset_top = -120; speed_box.offset_bottom = -28; root.add_child(speed_box); speed_box.visible = false
	lbl_speed = _label("0", 64, Color(1, 1, 1)); lbl_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; speed_box.add_child(lbl_speed)
	lbl_road = _label("", 17, Color(1, 1, 1, 0.85)); lbl_road.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; speed_box.add_child(lbl_road)
	# help (top-left)
	help_box = PanelContainer.new(); help_box.position = Vector2(28, 24); help_box.custom_minimum_size = Vector2(440, 0); help_box.add_theme_stylebox_override("panel", _panel(Color(0, 0, 0, 0.72), 6)); root.add_child(help_box); help_box.visible = false
	help_lbl = _rich(17); help_lbl.custom_minimum_size = Vector2(420, 0); help_box.add_child(help_lbl)
	# objective + subtitles (bottom center)
	var bc = VBoxContainer.new(); bc.anchor_left = 0.5; bc.anchor_right = 0.5; bc.anchor_top = 1; bc.anchor_bottom = 1; bc.offset_left = -520; bc.offset_right = 520; bc.offset_top = -150; bc.offset_bottom = -30; bc.alignment = BoxContainer.ALIGNMENT_END; bc.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(bc)
	sub_lbl = _rich(24, true); bc.add_child(sub_lbl)
	obj_lbl = _rich(21, true); bc.add_child(obj_lbl)
	# prompt
	prompt_lbl = _rich(20, true); prompt_lbl.anchor_left = 0.5; prompt_lbl.anchor_right = 0.5; prompt_lbl.anchor_top = 0.62; prompt_lbl.offset_left = -300; prompt_lbl.offset_right = 300; root.add_child(prompt_lbl)
	# center text
	center_box = VBoxContainer.new(); center_box.anchor_left = 0; center_box.anchor_right = 1; center_box.anchor_top = 0.36; center_box.anchor_bottom = 0.36; center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(center_box)
	center_big = _label("", 92, Color(1, 0.8, 0.25)); center_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; center_box.add_child(center_big)
	center_small = _label("", 24, Color(1, 1, 1)); center_small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; center_small.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; center_box.add_child(center_small)
	center_box.modulate.a = 0.0
	# radio + timer (top center)
	radio_lbl = _label("", 30, Color(1, 1, 1)); radio_lbl.anchor_left = 0.5; radio_lbl.anchor_right = 0.5; radio_lbl.offset_left = -400; radio_lbl.offset_right = 400; radio_lbl.offset_top = 30; radio_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(radio_lbl); radio_lbl.modulate.a = 0.0
	timer_lbl = _label("", 40, Color(1, 1, 1)); timer_lbl.anchor_left = 0.5; timer_lbl.anchor_right = 0.5; timer_lbl.offset_left = -200; timer_lbl.offset_right = 200; timer_lbl.offset_top = 90; timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(timer_lbl); timer_lbl.visible = false
	# feed (right)
	feed_box = VBoxContainer.new(); feed_box.anchor_left = 1; feed_box.anchor_right = 1; feed_box.offset_left = -400; feed_box.offset_right = -30; feed_box.offset_top = 190; feed_box.add_theme_constant_override("separation", 8); root.add_child(feed_box)
	# switch faces
	switch_box = HBoxContainer.new(); switch_box.anchor_left = 0.5; switch_box.anchor_right = 0.5; switch_box.anchor_top = 0.5; switch_box.offset_left = -170; switch_box.offset_top = -80; switch_box.add_theme_constant_override("separation", 40); root.add_child(switch_box); switch_box.visible = false
	for f in ["f_g_stare", "f_l_2"]:
		var tr2 = TextureRect.new(); tr2.texture = load("res://assets/%s.png" % f); tr2.custom_minimum_size = Vector2(150, 150); tr2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; switch_box.add_child(tr2)
	_build_bigmap(); _build_title(); _build_pause(); _build_settings(); _build_missions(); _build_credits()

# ---------------------------------------------------------------- helpers
func _label(t: String, size: int, col: Color) -> Label:
	var l = Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9)); l.add_theme_constant_override("outline_size", max(4, size / 6))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5)); l.add_theme_constant_override("shadow_offset_y", 2); l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _rich(size: int, center = false) -> RichTextLabel:
	var r = RichTextLabel.new(); r.bbcode_enabled = true; r.fit_content = true; r.scroll_active = false; r.add_theme_font_size_override("normal_font_size", size); r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95)); r.add_theme_constant_override("outline_size", max(4, size / 5)); r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if center: r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return r

func _rect(c: Color) -> ColorRect:
	var r = ColorRect.new(); r.color = c; r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(r); return r

func _panel(c: Color, r: int) -> StyleBoxFlat:
	var s = StyleBoxFlat.new(); s.bg_color = c; s.corner_radius_top_left = r; s.corner_radius_top_right = r; s.corner_radius_bottom_left = r; s.corner_radius_bottom_right = r
	s.content_margin_left = 16; s.content_margin_right = 16; s.content_margin_top = 12; s.content_margin_bottom = 12; return s

func _desat_mat() -> ShaderMaterial:
	var m = ShaderMaterial.new(); m.shader = Shader.new()
	m.shader.code = "shader_type canvas_item; uniform sampler2D s : hint_screen_texture, filter_linear; void fragment(){ vec3 c = texture(s, SCREEN_UV).rgb; float l = dot(c, vec3(0.3,0.59,0.11)); COLOR = vec4(mix(c, vec3(l) * vec3(1.05,0.95,0.9), COLOR.a) * (1.0 - COLOR.a * 0.25), 1.0); }"
	return m

func fmt(t: String) -> String: return t.replace("<b>", "[b]").replace("</b>", "[/b]").replace("[F]", "[color=#ffd23f]F[/color]").replace("[Q]", "[color=#ffd23f]Q[/color]").replace("[E]", "[color=#ffd23f]E[/color]")

# ---------------------------------------------------------------- API used by game
func help(t: String, dur = 4.0) -> void: help_lbl.text = fmt(t); help_box.visible = true; help_t = dur
func objective(t: String) -> void: obj_lbl.text = "[color=#ffd84a]" + fmt(t) + "[/color]" if t != "" else ""
func say(who: String, t: String) -> void:
	var col = "#7cff6b" if who == "Glenn" else ("#ff6a7a" if who == "Laith" else "#9fd0ff")
	sub_lbl.text = "[color=%s]%s:[/color] %s" % [col, who, t]; sub_t = 2.2 + t.length() * 0.045
	g.au.voice(t)
func prompt(t: String) -> void: prompt_lbl.text = fmt(t)
func center(big: String, small: String, col: Color, dur: float, dramatic = false) -> void:
	center_big.text = big; center_big.add_theme_color_override("font_color", col); center_small.text = small; center_t = dur
	center_box.modulate.a = 1.0
	if dramatic: tint_rect.color.a = 0.85
func show_speed(on: bool) -> void: speed_box.visible = on
func set_speed(mph: float, road: String) -> void: lbl_speed.text = "%d" % int(mph); lbl_road.text = "MPH   " + road
func show_radio(name: String, dj: String) -> void: radio_lbl.text = name + ("\n" + dj if dj != "" else ""); radio_t = 3.0
func timer(on: bool) -> void: timer_lbl.visible = on
func set_timer(t: float, warn: bool) -> void: timer_lbl.text = "%d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]; timer_lbl.add_theme_color_override("font_color", Color(1, 0.3, 0.3) if warn else Color(1, 1, 1))
func flash(c: Color, a: float) -> void: flash_rect.color = Color(c.r, c.g, c.b, a)
func money_pop(n: int) -> void:
	if n != 0: feed_note(("+$%d" % n) if n > 0 else ("-$%d" % -n), Color(0.45, 0.9, 0.4) if n > 0 else Color(1, 0.4, 0.4))
func show_switch(on: bool, to: String) -> void:
	switch_box.visible = on
	if on:
		switch_box.get_child(0).modulate = Color(1, 1, 1) if to == "glenn" else Color(0.5, 0.5, 0.5, 0.7)
		switch_box.get_child(1).modulate = Color(1, 1, 1) if to == "laith" else Color(0.5, 0.5, 0.5, 0.7)

func feed(text: String, user: String) -> void:
	var p = PanelContainer.new(); p.add_theme_stylebox_override("panel", _panel(Color(0.04, 0.04, 0.06, 0.82), 10))
	var h = HBoxContainer.new(); h.add_theme_constant_override("separation", 10); p.add_child(h)
	var v = VBoxContainer.new(); h.add_child(v)
	var u = _label("@" + user + "  ·  Glenngram", 13, Color(0.75, 0.55, 1.0)); v.add_child(u)
	var t = _label(text, 16, Color(1, 1, 1)); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size = Vector2(330, 0); v.add_child(t)
	feed_box.add_child(p); feed_box.move_child(p, 0)
	while feed_box.get_child_count() > 3: feed_box.get_child(feed_box.get_child_count() - 1).queue_free(); feed_box.remove_child(feed_box.get_child(feed_box.get_child_count() - 1))
	var tw = create_tween(); tw.tween_interval(6.0); tw.tween_property(p, "modulate:a", 0.0, 0.8); tw.tween_callback(p.queue_free)

func feed_note(text: String, col: Color) -> void:
	var l = _label(text, 26, col); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.anchor_left = 1; l.anchor_right = 1; l.offset_left = -400; l.offset_right = -30; l.offset_top = 150; root.add_child(l)
	var tw = create_tween(); tw.tween_property(l, "offset_top", 120.0, 1.6); tw.parallel().tween_property(l, "modulate:a", 0.0, 1.6); tw.tween_callback(l.queue_free)

# ---------------------------------------------------------------- tick
var stunt_lbl: Label
var stunt_t = 0.0
func stunt(text: String, col: Color) -> void:
	if stunt_lbl == null:
		stunt_lbl = Label.new(); stunt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stunt_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); stunt_lbl.position = Vector2(-400, -210); stunt_lbl.size = Vector2(800, 80)
		stunt_lbl.add_theme_font_size_override("font_size", 40); stunt_lbl.add_theme_constant_override("outline_size", 10); stunt_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		add_child(stunt_lbl)
	stunt_lbl.text = text; stunt_lbl.add_theme_color_override("font_color", col); stunt_t = 2.2; stunt_lbl.modulate.a = 1.0; stunt_lbl.scale = Vector2.ONE * 1.25; stunt_lbl.pivot_offset = Vector2(400, 40)

var fps_lbl: Label
var _fps_t = 0.0
func toggle_fps() -> void:
	if fps_lbl == null:
		fps_lbl = Label.new(); fps_lbl.position = Vector2(12, 8); fps_lbl.add_theme_font_size_override("font_size", 16)
		fps_lbl.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6)); fps_lbl.add_theme_constant_override("outline_size", 4); fps_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		add_child(fps_lbl); fps_lbl.visible = false
	fps_lbl.visible = not fps_lbl.visible

func tick(dt: float) -> void:
	hit_t = max(0.0, hit_t - dt)
	if stunt_lbl and stunt_t > 0.0:
		stunt_t -= dt; stunt_lbl.modulate.a = clampf(stunt_t / 0.5, 0.0, 1.0); stunt_lbl.scale = stunt_lbl.scale.lerp(Vector2.ONE, dt * 10.0)
	if fps_lbl and fps_lbl.visible:
		_fps_t -= dt
		if _fps_t <= 0.0:
			_fps_t = 0.4
			var q = ["LOW", "MEDIUM", "HIGH", "ULTRA"][clampi(g.E.quality, 0, 3)]
			fps_lbl.text = "%d FPS · %s · %d%% res" % [Engine.get_frames_per_second(), q, int(get_viewport().scaling_3d_scale * 100.0)]
	var playing: bool = g.mode in ["play", "dead", "switch"]
	var inside = (g.br and g.br.active) or (g.pz and g.pz.mode != "")
	var in_br = g.br and g.br.active
	for n in [_bars, lbl_money, lbl_stars, lbl_info, lbl_wpn, cross]: n.visible = playing and not (in_br and n != _bars)
	feed_box.visible = not minimal; help_box.visible = help_box.visible and not minimal; prompt_lbl.visible = not minimal or in_br
	mini.visible = playing and not inside
	# big centre titles / subtitles / help fade in every mode (Pizzaplex & Backrooms too)
	center_t -= dt
	center_box.modulate.a = clampf(center_t * 2.0, 0.0, 1.0)
	if center_t <= 0.0 and g.mode != "dead": tint_rect.color.a = max(0.0, tint_rect.color.a - dt)
	help_t -= dt
	if help_t <= 0.0: help_box.visible = false
	sub_t -= dt
	if sub_t <= 0.0: sub_lbl.text = ""
	flash_rect.color.a = max(0.0, flash_rect.color.a - dt * 1.5)
	if not playing: return
	radio_t -= dt; radio_lbl.modulate.a = clampf(radio_t * 2.0, 0.0, 1.0)
	if g.mode == "dead": tint_rect.color.a = 0.85
	money_shown = lerpf(money_shown, g.P.money, clampf(dt * 6.0, 0.0, 1.0))
	if abs(money_shown - g.P.money) < 1.0: money_shown = g.P.money
	lbl_money.text = "$" + _commas(int(round(money_shown)))
	var s = ""
	var blink = g.wanted > 0 and not g.seen and fmod(g.gt, 0.8) < 0.4
	for i in 5: s += "★" if i < g.wanted else "☆"
	lbl_stars.text = s if g.wanted > 0 or true else ""
	lbl_stars.add_theme_color_override("font_color", Color(1, 1, 1, 0.45 if blink else 1.0) if g.wanted > 0 else Color(1, 1, 1, 0.25))
	var h: float = g.E.hour(); var hh = int(h); var mm = int((h - hh) * 60.0)
	lbl_info.text = "%s   %d:%02d %s   %s" % [g.P.who.to_upper(), (hh + 11) % 12 + 1, mm, "AM" if hh < 12 else "PM", W.district_at(g.ppos())]
	mini.queue_redraw(); _bars.queue_redraw(); cross.queue_redraw()
	var w = g.P.weapon
	lbl_wpn.text = ("FISTS" if w == "fists" else "%s  %d" % [w.to_upper(), g.P.ammo[w]]) + "   [1/2/3 · wheel]" if g.P.car == null else ""
	if bigmap.visible: bigmap.queue_redraw()

func _commas(n: int) -> String:
	var s = str(n); var out = ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0: out += ","
		out += s[i]
	return out

# ---------------------------------------------------------------- map image
func _build_map_image() -> void:
	if W.OSM and ResourceLoader.exists("res://assets/map.png"):
		MAP_X0 = W.BX0; MAP_Z0 = W.BZ0
		map_tex = load("res://assets/map.png")
		return
	var N = 880
	map_img = Image.create(N, N, false, Image.FORMAT_RGBA8)
	map_img.fill(Color(0.17, 0.21, 0.16))
	for d in W.D.dist:
		var col = Color(0.17, 0.21, 0.16)
		match d.kind:
			"campus": col = Color(0.19, 0.23, 0.17)
			"downtown": col = Color(0.2, 0.2, 0.22)
			"midtown": col = Color(0.19, 0.2, 0.2)
			"retail": col = Color(0.2, 0.2, 0.19)
			"prairie": col = Color(0.2, 0.24, 0.14)
		var a = _to_px(Vector2(float(d.x0), float(d.z0))); var b = _to_px(Vector2(float(d.x1), float(d.z1)))
		map_img.fill_rect(Rect2i(a, b - a), col)
	for w in W.waters:
		var cx = float(w.x); var cz = float(w.z); var rx = float(w.rx); var rz = float(w.rz)
		var a = _to_px(Vector2(cx - rx, cz - rz)); var b = _to_px(Vector2(cx + rx, cz + rz))
		for y in range(a.y, b.y):
			for x in range(a.x, b.x):
				var wx = MAP_X0 + x * MAP_S; var wz = MAP_Z0 + y * MAP_S
				if pow((wx - cx) / rx, 2) + pow((wz - cz) / rz, 2) < 1.0 and x >= 0 and y >= 0 and x < N and y < N: map_img.set_pixel(x, y, Color(0.22, 0.38, 0.55))
	for b in W.D.bld + W.D.houses:
		var a = _to_px(Vector2(float(b[0]) - float(b[2]) * 0.5, float(b[1]) - float(b[3]) * 0.5)); var c = _to_px(Vector2(float(b[0]) + float(b[2]) * 0.5, float(b[1]) + float(b[3]) * 0.5))
		map_img.fill_rect(Rect2i(a, (c - a).max(Vector2i(1, 1))), Color(0.3, 0.31, 0.33))
	for e in W.edges:
		var A: Vector3 = W.node_pos(int(e.a)); var B: Vector3 = W.node_pos(int(e.b)); var L = A.distance_to(B)
		var hw = int(max(1.0, float(e.w) / MAP_S * 0.5))
		var col = Color(0.82, 0.82, 0.8) if W.roads[int(e.road)].kind != "hwy" else Color(0.95, 0.75, 0.35)
		var k = 0.0
		while k < L:
			var p = A.lerp(B, k / L); var px = _to_px(Vector2(p.x, p.z))
			map_img.fill_rect(Rect2i(px - Vector2i(hw, hw), Vector2i(hw * 2 + 1, hw * 2 + 1)), col)
			k += 1.5
	map_tex = ImageTexture.create_from_image(map_img)

func _to_px(p: Vector2) -> Vector2i: return Vector2i(int((p.x - MAP_X0) / MAP_S), int((p.y - MAP_Z0) / MAP_S))
func to_map(p: Vector3) -> Vector2: return Vector2((p.x - MAP_X0) / MAP_S, (p.z - MAP_Z0) / MAP_S)

func _blips() -> Array:
	var L = []
	for m in g.mis.markers:
		if m.kind == "job": L.append([m.p, m.m.col, m.m.label]); continue
		L.append([m.p, Color(1, 0.8, 0.2) if m.kind == "mission" else Color(0.75, 0.45, 1.0), "G" if m.kind == "mission" and m.m.who == "glenn" else ("L" if m.kind == "mission" else "R")])
	if g.pz: L.append([g.pz.entrance, Color(1, 0.3, 0.9), "P"])
	var gt_ = g.mis.gps_target()
	if gt_ != null: L.append([gt_, Color(1, 0.85, 0.2), "•"])
	if g.waypoint != null: L.append([g.waypoint, Color(0.95, 0.4, 0.95), "▼"])
	for c in g.ai.cops: L.append([c.global_position, Color(1, 0.2, 0.2) if fmod(g.gt, 0.5) < 0.25 else Color(0.3, 0.5, 1.0), "■"])
	var other = "laith" if g.P.who == "glenn" else "glenn"
	var op: Vector3 = g.CH[other].car.global_position if g.CH[other].car else g.CH[other].pos
	L.append([op, Color(1, 0.4, 0.45) if other == "laith" else Color(0.5, 1, 0.45), other.substr(0, 1).to_upper()])
	for k in g.pickups:
		if k.kind == "tag" and k.p.distance_to(g.ppos()) < 160.0: L.append([k.p, Color(0.85, 0.3, 1.0), "✦"])
	return L

func _draw_mini() -> void:
	var sz = mini.size; var c = sz * 0.5 + Vector2(0, 30)
	mini.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.08, 0.1, 0.08, 0.9))
	var pp: Vector3 = g.ppos(); var pm = to_map(pp)
	var rot = -g.cam_yaw + PI if true else 0.0
	var zoom = 1.35 if g.P.car == null else lerpf(1.1, 0.65, clampf(abs(g.P.car.speed) / 45.0, 0.0, 1.0))
	mini.draw_set_transform(c, 0.0, Vector2.ONE)
	var xf = Transform2D(rot, Vector2(zoom, zoom), 0.0, c) * Transform2D(0.0, -pm)
	mini.draw_set_transform_matrix(xf)
	mini.draw_texture(map_tex, Vector2.ZERO)
	if g.wanted > 0:
		mini.draw_circle(to_map(g.last_seen), g.search_radius() / MAP_S, Color(1, 0.15, 0.15, 0.18) if not g.seen else Color(0.3, 0.4, 1.0, 0.0))
	if g.gps_path.size() > 1:
		var pts = PackedVector2Array()
		for p in g.gps_path: pts.append(to_map(p))
		mini.draw_polyline(pts, Color(1, 0.82, 0.2, 0.95), 5.0 / zoom, true)
	mini.draw_set_transform_matrix(Transform2D())
	for b in _blips():
		var mp: Vector2 = xf * to_map(b[0])
		mp = mp.clamp(Vector2(10, 10), sz - Vector2(10, 10))
		mini.draw_circle(mp, 9, Color(0, 0, 0, 0.6)); mini.draw_circle(mp, 7, b[1])
		mini.draw_string(font_bold, mp + Vector2(-4, 5), b[2], HORIZONTAL_ALIGNMENT_CENTER, -1, 11, Color(0, 0, 0))
	# player arrow
	var a = -(g.P.car.heading() if g.P.car else g.P.h.yaw) + rot + PI
	var dirv = Vector2(sin(a), -cos(a)) * -1.0
	var tri = PackedVector2Array([c + dirv.rotated(0) * 11, c + dirv.rotated(2.5) * 8, c + dirv.rotated(-2.5) * 8])
	mini.draw_colored_polygon(tri, Color(1, 1, 1)); mini.draw_polyline(tri + PackedVector2Array([tri[0]]), Color(0, 0, 0), 1.5)
	mini.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 0.8), false, 3.0)

var hit_t = 0.0
var hit_kill = false
func hitmark(kill: bool) -> void: hit_t = 0.25; hit_kill = kill

func _draw_cross() -> void:
	var c = cross.size * 0.5
	if hit_t > 0.0:
		var col = Color(1, 0.25, 0.2, hit_t * 4.0) if hit_kill else Color(1, 1, 1, hit_t * 4.0)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: cross.draw_line(c + d * 7.0, c + d * 15.0, col, 3.0)
	if g.P.car != null or g.P.weapon == "fists": return
	if g.aiming:
		var gap = 6.0 + g.P.h.recoil * 8.0 + g.foot_speed * 1.5
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			cross.draw_line(c + d * gap, c + d * (gap + 9.0), Color(0, 0, 0, 0.7), 4.0); cross.draw_line(c + d * gap, c + d * (gap + 9.0), Color(1, 1, 1, 0.95), 2.0)
	cross.draw_circle(c, 2.5, Color(1, 1, 1, 0.9))

func _draw_bars() -> void:
	var w = _bars.size.x; var gap = 6.0; var hw = (w - gap * 2) * 0.5; var sw = (w - gap * 2) * 0.25
	_bars.draw_rect(Rect2(0, 0, w, 10), Color(0, 0, 0, 0.6))
	_bars.draw_rect(Rect2(0, 0, hw * clampf(g.P.hp / 100.0, 0, 1), 10), Color(0.35, 0.75, 0.3) if g.P.hp > 25 else Color(0.85, 0.2, 0.2))
	_bars.draw_rect(Rect2(hw + gap, 0, sw * clampf(g.P.armor / 100.0, 0, 1), 10), Color(0.3, 0.55, 0.95))
	_bars.draw_rect(Rect2(hw + sw + gap * 2, 0, sw * clampf(g.P.meter[g.P.who] / 100.0, 0, 1), 10), Color(1, 0.8, 0.2) if g.P.meter[g.P.who] >= 35 else Color(0.6, 0.5, 0.2))

# ---------------------------------------------------------------- big map
func _build_bigmap() -> void:
	bigmap = Control.new(); bigmap.set_anchors_preset(Control.PRESET_FULL_RECT); bigmap.visible = false; root.add_child(bigmap)
	bigmap.draw.connect(_draw_big); bigmap.gui_input.connect(_big_input); bigmap.mouse_filter = Control.MOUSE_FILTER_STOP

func _big_rect() -> Rect2:
	var s: Vector2 = bigmap.size; var asp = float(map_tex.get_width()) / float(map_tex.get_height())
	var sz = Vector2(s.y * 0.9 * asp, s.y * 0.9)
	if sz.x > s.x * 0.95: sz = Vector2(s.x * 0.95, s.x * 0.95 / asp)
	return Rect2((s - sz) * 0.5, sz)

func _draw_big() -> void:
	bigmap.draw_rect(Rect2(Vector2.ZERO, bigmap.size), Color(0, 0, 0, 0.85))
	var r = _big_rect(); var k = r.size.x / map_tex.get_width()
	bigmap.draw_texture_rect(map_tex, r, false)
	for d in W.D.dist:
		var p = r.position + to_map(Vector3((float(d.x0) + float(d.x1)) * 0.5, 0, (float(d.z0) + float(d.z1)) * 0.5)) * k
		bigmap.draw_string(font_bold, p - Vector2(80, 0), d.n, HORIZONTAL_ALIGNMENT_CENTER, 160, 15, Color(1, 1, 1, 0.55))
	if g.gps_path.size() > 1:
		var pts = PackedVector2Array()
		for p in g.gps_path: pts.append(r.position + to_map(p) * k)
		bigmap.draw_polyline(pts, Color(1, 0.82, 0.2), 3.0, true)
	for b in _blips():
		var mp: Vector2 = r.position + to_map(b[0]) * k
		bigmap.draw_circle(mp, 10, Color(0, 0, 0, 0.6)); bigmap.draw_circle(mp, 8, b[1])
		bigmap.draw_string(font_bold, mp + Vector2(-5, 5), b[2], HORIZONTAL_ALIGNMENT_CENTER, -1, 12, Color(0, 0, 0))
	var pp = r.position + to_map(g.ppos()) * k
	bigmap.draw_circle(pp, 9, Color(1, 1, 1)); bigmap.draw_circle(pp, 5, Color(0.1, 0.1, 0.1))
	bigmap.draw_string(font_bold, Vector2(r.position.x, r.position.y - 12), "GAINESVILLE, FL   ·   click to set a waypoint   ·   M to close   ·   Map data © OpenStreetMap contributors (ODbL)", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1))

func _big_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			var r = _big_rect(); var k = r.size.x / map_tex.get_width()
			var m: Vector2 = (ev.position - r.position) / k
			g.waypoint = Vector3(MAP_X0 + m.x * MAP_S, 0, MAP_Z0 + m.y * MAP_S); g.gps_t = 0.0
		elif ev.button_index == MOUSE_BUTTON_RIGHT: g.waypoint = null; g.gps_t = 0.0

func toggle_map() -> void:
	bigmap.visible = not bigmap.visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if bigmap.visible else Input.MOUSE_MODE_CAPTURED
	get_tree().paused = false

func _input(ev: InputEvent) -> void:
	if bigmap.visible and ev.is_action_pressed("map"): toggle_map(); get_viewport().set_input_as_handled()
	elif missions_panel.visible and (ev.is_action_pressed("missions") or ev.is_action_pressed("pause")): toggle_missions(); get_viewport().set_input_as_handled()
	elif pause_menu.visible and ev.is_action_pressed("pause") and not settings.visible: pause(false); get_viewport().set_input_as_handled()
	elif credits_panel.visible and ev is InputEventKey and ev.pressed: credits_panel.visible = false

func menu_open() -> bool: return bigmap.visible or pause_menu.visible or missions_panel.visible or settings.visible or title.visible

# ---------------------------------------------------------------- menus
func _button(text: String, cb: Callable, size = 30) -> Button:
	var b = Button.new(); b.text = text; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.flat = true; b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", size); b.add_theme_color_override("font_color", Color(1, 1, 1, 0.82)); b.add_theme_color_override("font_hover_color", Color(1, 0.82, 0.25)); b.add_theme_color_override("font_focus_color", Color(1, 0.82, 0.25))
	b.pressed.connect(cb); return b

func _build_title() -> void:
	title = Control.new(); title.set_anchors_preset(Control.PRESET_FULL_RECT); root.add_child(title)
	var grad = TextureRect.new(); var gt = GradientTexture2D.new(); var gr = Gradient.new(); gr.set_color(0, Color(0, 0, 0, 0.85)); gr.set_color(1, Color(0, 0, 0, 0.0)); gt.gradient = gr; gt.fill_to = Vector2(0.7, 0)
	grad.texture = gt; grad.set_anchors_preset(Control.PRESET_FULL_RECT); grad.mouse_filter = Control.MOUSE_FILTER_IGNORE; title.add_child(grad)
	var v = VBoxContainer.new(); v.position = Vector2(90, 120); v.add_theme_constant_override("separation", 6); title.add_child(v)
	var logo = _label("G-VILLE", 150, Color(1, 0.55, 0.15)); logo.add_theme_constant_override("outline_size", 18); v.add_child(logo)
	v.add_child(_label("GLENN  &  LAITH   ·   GAINESVILLE, FLORIDA", 24, Color(1, 1, 1, 0.9)))
	var sp = Control.new(); sp.custom_minimum_size = Vector2(0, 50); v.add_child(sp)
	var story = _button("STORY MODE", func(): _start(false), 34); v.add_child(story)
	v.add_child(_button("FREE ROAM", func(): _start(true), 34))
	v.add_child(_button("SETTINGS", func(): settings.visible = true, 34))
	v.add_child(_button("QUIT", func(): get_tree().quit(), 34))
	var tip = _label("WASD drive/walk · Mouse look · F enter/exit · SPACE handbrake · Q switch · E special · M map · R radio · V first-person · F3 FPS · F1 admin panel", 16, Color(1, 1, 1, 0.6)); v.add_child(sp.duplicate()); v.add_child(tip)
	story.call_deferred("grab_focus")

func _start(free: bool) -> void:
	g.start_game(free)

func show_title(on: bool) -> void:
	title.visible = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED

func _build_pause() -> void:
	pause_menu = Control.new(); pause_menu.set_anchors_preset(Control.PRESET_FULL_RECT); pause_menu.visible = false; pause_menu.process_mode = Node.PROCESS_MODE_ALWAYS; root.add_child(pause_menu)
	var bg = ColorRect.new(); bg.color = Color(0, 0, 0, 0.6); bg.set_anchors_preset(Control.PRESET_FULL_RECT); pause_menu.add_child(bg)
	var v = VBoxContainer.new(); v.position = Vector2(90, 160); pause_menu.add_child(v)
	v.add_child(_label("PAUSED", 72, Color(1, 0.82, 0.25)))
	v.add_child(_button("RESUME", func(): pause(false)))
	v.add_child(_button("MAP", func(): pause(false); toggle_map()))
	v.add_child(_button("MISSIONS", func(): pause(false); toggle_missions()))
	v.add_child(_button("SETTINGS", func(): settings.visible = true))
	v.add_child(_button("QUIT GAME", func(): g.write_save(); get_tree().quit()))

func pause(on: bool) -> void:
	pause_menu.visible = on; get_tree().paused = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	if on: pause_menu.get_child(1).get_child(1).grab_focus()

func _build_settings() -> void:
	settings = PanelContainer.new(); settings.process_mode = Node.PROCESS_MODE_ALWAYS; settings.visible = false
	settings.anchor_left = 0.5; settings.anchor_right = 0.5; settings.anchor_top = 0.5; settings.anchor_bottom = 0.5; settings.offset_left = -300; settings.offset_right = 300; settings.offset_top = -260; settings.offset_bottom = 260
	settings.add_theme_stylebox_override("panel", _panel(Color(0.05, 0.05, 0.07, 0.95), 12)); root.add_child(settings)
	var v = VBoxContainer.new(); v.add_theme_constant_override("separation", 12); settings.add_child(v)
	v.add_child(_label("SETTINGS", 40, Color(1, 0.82, 0.25)))
	_slider(v, "Mouse sensitivity", 0.3, 2.5, float(g.save.sens), func(x): g.save.sens = x; g.sens = 0.0024 * x)
	_slider(v, "Volume", 0.0, 1.0, float(g.save.vol), func(x): g.save.vol = x; g.au.vol_master = x; g.au.apply_volume())
	_slider(v, "Radio volume", 0.0, 1.0, float(g.save.music), func(x): g.save.music = x; g.au.vol_music = x; g.au.apply_volume())
	var q = OptionButton.new(); q.add_item("Graphics: LOW (school laptops)"); q.add_item("Graphics: MEDIUM (MacBooks)"); q.add_item("Graphics: HIGH (gaming PC)"); q.add_item("Graphics: ULTRA (RTX-class GPU)"); q.select(int(g.save.quality))
	q.item_selected.connect(func(i): g.save.quality = i; g.E.apply_quality(i)); q.add_theme_font_size_override("font_size", 20); v.add_child(q)
	var inv = CheckBox.new(); inv.text = "Invert mouse Y"; inv.button_pressed = bool(g.save.invert); inv.toggled.connect(func(b): g.save.invert = b; g.invert = b); v.add_child(inv)
	var fs = CheckBox.new(); fs.text = "Fullscreen"; fs.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs.toggled.connect(func(b): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if b else DisplayServer.WINDOW_MODE_WINDOWED)); v.add_child(fs)
	v.add_child(_button("BACK", func(): settings.visible = false; g.write_save(), 26))

func _slider(v: VBoxContainer, name: String, a: float, b: float, val: float, cb: Callable) -> void:
	v.add_child(_label(name, 18, Color(1, 1, 1, 0.85)))
	var s = HSlider.new(); s.min_value = a; s.max_value = b; s.step = 0.01; s.value = val; s.custom_minimum_size = Vector2(500, 24); s.value_changed.connect(cb); v.add_child(s)

func _build_missions() -> void:
	missions_panel = PanelContainer.new(); missions_panel.visible = false; missions_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	missions_panel.anchor_left = 0.5; missions_panel.anchor_right = 0.5; missions_panel.anchor_top = 0.5; missions_panel.anchor_bottom = 0.5; missions_panel.offset_left = -360; missions_panel.offset_right = 360; missions_panel.offset_top = -300; missions_panel.offset_bottom = 300
	missions_panel.add_theme_stylebox_override("panel", _panel(Color(0.05, 0.05, 0.07, 0.95), 12)); root.add_child(missions_panel)

func toggle_missions() -> void:
	missions_panel.visible = not missions_panel.visible
	for c in missions_panel.get_children(): c.queue_free()
	if missions_panel.visible:
		var v = VBoxContainer.new(); v.add_theme_constant_override("separation", 10); missions_panel.add_child(v)
		v.add_child(_label("STORY", 38, Color(1, 0.82, 0.25)))
		for m in g.mis.MISSIONS:
			var done: bool = g.save.done.has(m.id); var nxt: bool = g.mis.next_mission() == m
			var l = _label(("✔  " if done else ("▶  " if nxt else "    ")) + m.name + "   (" + m.who.capitalize() + ")", 22, Color(0.5, 1, 0.5) if done else (Color(1, 1, 1) if nxt else Color(1, 1, 1, 0.4))); v.add_child(l)
			if nxt:
				var d = _label(m.desc, 16, Color(1, 1, 1, 0.75)); d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.custom_minimum_size = Vector2(640, 0); v.add_child(d)
		v.add_child(_label("STREET RACES", 28, Color(0.75, 0.45, 1.0)))
		for r in g.mis.RACES: v.add_child(_label(("✔  " if g.save.races.has(r.id) else "    ") + r.name + "   $" + str(int(r.pay)), 20, Color(1, 1, 1, 0.85)))
		v.add_child(_label("GRAFFITI TAGS  %d / 10" % g.save.tags.size(), 22, Color(0.85, 0.35, 1.0)))
		v.add_child(_label("J / Esc to close", 14, Color(1, 1, 1, 0.5)))
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _build_credits() -> void:
	credits_panel = PanelContainer.new(); credits_panel.visible = false; credits_panel.set_anchors_preset(Control.PRESET_FULL_RECT); credits_panel.add_theme_stylebox_override("panel", _panel(Color(0, 0, 0, 0.92), 0)); root.add_child(credits_panel)
	var v = VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; credits_panel.add_child(v)
	for line in [["G-VILLE", 96, Color(1, 0.55, 0.15)], ["starring GLENN and LAITH", 30, Color(1, 1, 1)], ["", 20, Color.WHITE], ["Made with Godot 4 · Sky3D by Tokisan Games · Ready Player Me & Mixamo characters", 18, Color(1, 1, 1, 0.7)], ["Ferrari 458 model by vicent091036 (CC-BY) · tree leaves by Ricardo Sanchez (CC-BY) · Godot demo textures (MIT)", 18, Color(1, 1, 1, 0.7)], ["", 20, Color.WHITE], ["Thanks for playing. Free roam continues — press any key.", 22, Color(1, 0.82, 0.25)]]:
		var l = _label(line[0], line[1], line[2]); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)

func credits() -> void:
	await get_tree().create_timer(4.5).timeout
	credits_panel.visible = true
