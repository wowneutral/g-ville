extends CanvasLayer
## Admin / test panel. F1 (or `) toggles it anywhere: teleport, spawn cars, god mode, time, Backrooms levels, Pizzaplex nights.

var g
var root: PanelContainer
var tabs: TabContainer
var status: Label
var open = false
var fly = false
var fly_speed = 30.0
var super_car = false

const PLACES = [
	["Spawn / Tower", "tower"], ["UF campus", "uf"], ["Midtown", "midtown"], ["Glenn's house", "glennHome"],
	["Gator Wings", "wings"], ["Police station", "police"], ["Hospital", "hospital"], ["Hideout", "hideout"],
	["Marston Library", "marston"], ["Reitz Union", "reitz"], ["Lake Alice", "lakeAlice"], ["Paynes Swamp", "swamp"],
	["Depot Park", "depot"], ["Bo Diddley Plaza", "plaza"], ["Hippodrome", "hippo"], ["Duck Pond", "duck"],
	["Oaks Mall / Pizzaplex door", "mall"], ["Butler Plaza", "butler"], ["Archer Rd", "archer"], ["Overlook", "overlook"],
]
const CARS = ["sports", "sedan", "hatch", "suv", "pickup", "police", "taxi", "bus", "armored"]
const ENTS = ["shadow", "smiler", "hound", "faceling", "skinstealer", "mangled", "spider", "thing", "lurker", "mimic"]

func setup(game) -> void:
	g = game
	layer = 50; process_mode = Node.PROCESS_MODE_ALWAYS
	root = PanelContainer.new(); root.visible = false
	var sb = StyleBoxFlat.new(); sb.bg_color = Color(0.05, 0.06, 0.09, 0.94); sb.set_corner_radius_all(12); sb.set_content_margin_all(14)
	sb.border_color = Color(1, 0.8, 0.25, 0.8); sb.set_border_width_all(2)
	root.add_theme_stylebox_override("panel", sb)
	root.anchor_left = 0.5; root.anchor_right = 0.5; root.anchor_top = 0.5; root.anchor_bottom = 0.5
	root.offset_left = -430; root.offset_right = 430; root.offset_top = -300; root.offset_bottom = 300
	add_child(root)
	var v = VBoxContainer.new(); root.add_child(v)
	var hdr = Label.new(); hdr.text = "ADMIN PANEL   (F1 to close)"; hdr.add_theme_font_size_override("font_size", 24); hdr.add_theme_color_override("font_color", Color(1, 0.82, 0.25)); v.add_child(hdr)
	status = Label.new(); status.add_theme_font_size_override("font_size", 14); status.add_theme_color_override("font_color", Color(0.7, 0.9, 1)); v.add_child(status)
	tabs = TabContainer.new(); tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(tabs)

	# --- teleport
	var tp = _grid("Teleport", 4)
	for pl in PLACES: _btn(tp, pl[0], _tp_spot.bind(pl[1]))
	_btn(tp, "→ Map waypoint", _tp_waypoint)
	_btn(tp, "→ 100 m forward", _tp_forward)
	# --- player
	var pg = _grid("Player", 3)
	_btn(pg, "God mode: toggle", func(): g.god = not g.god; _msg("God mode " + ("ON" if g.god else "OFF")))
	_btn(pg, "Infinite ammo: toggle", func(): g.inf_ammo = not g.inf_ammo; _msg("Infinite ammo " + ("ON" if g.inf_ammo else "OFF")))
	_btn(pg, "Fly / noclip: toggle", _toggle_fly)
	_btn(pg, "Heal + armor", func(): g.P.hp = 100.0; g.P.armor = 100.0; _msg("Healed"))
	_btn(pg, "+$10,000", func(): g.add_money(10000))
	_btn(pg, "Max ammo", func(): g.P.ammo.pistol = 999; g.P.ammo.rifle = 999; _msg("999 ammo"))
	_btn(pg, "Equip pistol", func(): g.P.ammo.pistol = max(g.P.ammo.pistol, 90); g.equip("pistol"))
	_btn(pg, "Equip rifle", func(): g.P.ammo.rifle = max(g.P.ammo.rifle, 120); g.equip("rifle"))
	_btn(pg, "Switch Glenn/Laith", func(): close(); g.switch_char())
	for n in 6: _btn(pg, "Wanted %d★" % n, func(): g.set_wanted(n, "acted up" if n > 0 else ""))
	_btn(pg, "Slow-mo toggle", func(): Engine.time_scale = 1.0 if Engine.time_scale < 0.9 else 0.3)
	_btn(pg, "Fly speed x2", func(): fly_speed = 120.0 if fly_speed < 100.0 else 30.0; _msg("Fly speed %d" % fly_speed))
	# --- vehicles
	var vg = _grid("Vehicles", 3)
	for c in CARS: _btn(vg, "Spawn " + c, _spawn_car.bind(c))
	_btn(vg, "Fix my car", func(): if g.P.car: g.P.car.hp = 100.0; g.P.car.wrecked = false; _msg("Car fixed"))
	_btn(vg, "Super car: toggle", _toggle_super)
	_btn(vg, "Flip car upright", _flip)
	_btn(vg, "Delete nearby cars", _clear_cars)
	_btn(vg, "Traffic on/off", func(): g.ai.frozen = not g.ai.frozen; _msg("Traffic " + ("frozen" if g.ai.frozen else "on")))
	# --- world
	var wg = _grid("World", 4)
	for h in [[6.5, "Sunrise"], [9.0, "Morning"], [13.0, "Noon"], [17.5, "Golden hour"], [19.2, "Sunset"], [22.0, "Night"], [2.0, "3 AM"]]:
		_btn(wg, h[1], _set_hour.bind(h[0]))
	for q in 4: _btn(wg, "Graphics: " + ["LOW", "MEDIUM", "HIGH", "ULTRA"][q], _quality.bind(q))
	_btn(wg, "FPS counter", func(): g.hud.toggle_fps())
	_btn(wg, "Explosion here", func(): g.explode(g.ppos() + Vector3(-sin(g.cam_yaw), 0, -cos(g.cam_yaw)) * 12.0))
	_btn(wg, "Reset save progress", func(): g.save.done = []; g.write_save(); _msg("Missions reset"))
	# --- backrooms
	var bg = _grid("Backrooms", 8)
	for n in 31: _btn(bg, "Lvl %d" % n, _br_level.bind(n))
	for e in ENTS: _btn(bg, e, _br_ent.bind(e))
	_btn(bg, "Kill entities", _br_kill)
	_btn(bg, "Leave", func(): if g.br.active: g.br.leave())
	# --- pizzaplex
	var zg = _grid("Pizzaplex", 3)
	_btn(zg, "Enter (menu)", _pz_enter.bind(0))
	for n in range(1, 5): _btn(zg, "Night %d" % n, _pz_enter.bind(n))
	_btn(zg, "Night 5 · BOSS", _pz_enter.bind(5))
	_btn(zg, "Leave Pizzaplex", func(): if g.pz.mode != "": g.pz.leave(); close())

func _grid(title: String, cols: int) -> GridContainer:
	var sc = ScrollContainer.new(); sc.name = title; tabs.add_child(sc)
	var gr = GridContainer.new(); gr.columns = cols; gr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gr.add_theme_constant_override("h_separation", 8); gr.add_theme_constant_override("v_separation", 8)
	sc.add_child(gr); return gr

func _btn(parent: Control, text: String, cb: Callable) -> void:
	var b = Button.new(); b.text = text; b.custom_minimum_size = Vector2(0, 38); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 15); b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb); parent.add_child(b)

func _msg(t: String) -> void:
	status.text = t
	g.hud.help(t, 2.0)

func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and (ev.physical_keycode == KEY_F1 or ev.physical_keycode == KEY_QUOTELEFT):
		if g.mode == "title": return
		if open: close()
		else: show_panel()
		get_viewport().set_input_as_handled()
	elif open and ev is InputEventKey and ev.pressed and ev.physical_keycode == KEY_ESCAPE:
		close(); get_viewport().set_input_as_handled()

func show_panel() -> void:
	open = true; root.visible = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	status.text = "pos %s · %s" % [str(g.ppos().round()), "Backrooms lvl %d" % g.br.level if g.br.active else ("Pizzaplex" if g.pz.mode != "" else "Gainesville")]

func close() -> void:
	open = false; root.visible = false
	if g.mode in ["play", "fnag"] and not g.hud.menu_open(): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ------------------------------------------------------------------ actions
func _leave_dims() -> void:
	if g.br.active: g.br.leave()
	if g.pz.mode != "": g.pz.leave()

func _ground(x: float, z: float) -> float:
	var q = PhysicsRayQueryParameters3D.create(Vector3(x, 400, z), Vector3(x, -60, z)); q.collision_mask = 1
	if g.body: q.exclude = [g.body.get_rid()] + ([g.P.car.get_rid()] if g.P.car else [])
	var hit = g.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else 0.0

func teleport(p: Vector3) -> void:
	_leave_dims()
	# land on a road next to the spot so you don't end up inside a building
	var ne = g.W.nearest_edge(p, true)
	if not ne.is_empty() and Vector2(p.x, p.z).distance_to(Vector2(g.W.node_pos(int(g.W.edges[ne.e].a)).x, g.W.node_pos(int(g.W.edges[ne.e].a)).z)) < 2000:
		var e = g.W.edges[ne.e]; var A = g.W.node_pos(int(e.a)); var d = g.W.edge_dir(e)
		p = A + d * ne.t
	p.y = _ground(p.x, p.z) + 0.6
	if g.P.car:
		var c = g.P.car
		c.global_position = p + Vector3(0, 0.4, 0); c.linear_velocity = Vector3.ZERO; c.angular_velocity = Vector3.ZERO
		c.reset_physics_interpolation()
	else:
		g.body.global_position = p; g.body.velocity = Vector3.ZERO; g.body.reset_physics_interpolation()
	g.cam.global_position = p + Vector3(0, 3, 6)
	g.ai.populate(true)
	_msg("Teleported → %s" % str(p.round()))

func _tp_spot(name: String) -> void:
	if name == "mall": _leave_dims(); teleport(g.pz.entrance); return
	teleport(g.spot(name))

func _tp_waypoint() -> void:
	if g.waypoint == null: _msg("Set a waypoint on the map (M) first"); return
	teleport(g.waypoint if g.waypoint is Vector3 else Vector3(g.waypoint.x, 0, g.waypoint.y))

func _tp_forward() -> void:
	teleport(g.ppos() + Vector3(-sin(g.cam_yaw), 0, -cos(g.cam_yaw)) * 100.0)

func _spawn_car(tp: String) -> void:
	if g.br.active or g.pz.mode != "": _msg("No cars in other dimensions"); return
	var fwd = Vector3(-sin(g.cam_yaw), 0, -cos(g.cam_yaw))
	var p = g.ppos() + fwd * 7.0; p.y = _ground(p.x, p.z) + 0.5
	var c = g.spawn_car(tp, p, atan2(fwd.x, fwd.z) + PI)
	if c: c.driver = null; c.npc = false; c.ai = null
	_msg("Spawned %s — walk up and press F" % tp)

func _toggle_super() -> void:
	super_car = not super_car
	_msg("Super car " + ("ON (x2.5 power, any car you drive)" if super_car else "OFF"))

func _flip() -> void:
	var c = g.P.car if g.P.car else g.nearest_car(10.0)
	if c == null: _msg("No car nearby"); return
	var y = c.heading()
	c.global_transform = Transform3D(Basis(Vector3.UP, y + PI), c.global_position + Vector3(0, 1.2, 0))
	c.linear_velocity = Vector3.ZERO; c.angular_velocity = Vector3.ZERO; c.reset_physics_interpolation()

func _clear_cars() -> void:
	for c in g.cars.duplicate():
		if c != g.P.car and c.global_position.distance_to(g.ppos()) < 80.0: g.remove_car(c)

func _set_hour(h: float) -> void:
	g.E.sky.current_time = h; _msg("Time → %02d:%02d" % [int(h), int(fmod(h, 1.0) * 60)])

func _quality(q: int) -> void:
	g.E.apply_quality(q); g.save.quality = q; g.write_save(); _msg("Graphics → " + ["LOW", "MEDIUM", "HIGH", "ULTRA"][q])

func _toggle_fly() -> void:
	if g.P.car: _msg("Get out of the car to fly"); return
	fly = not fly
	g.body.collision_mask = 0 if fly else 1
	_msg("Fly " + ("ON — WASD + Space up / Ctrl down, Shift fast" if fly else "OFF"))

func _br_level(n: int) -> void:
	close()
	if g.pz.mode != "": g.pz.leave()
	if g.P.car: g.toggle_car()
	if not g.br.active: g.br.enter(g.body.global_position, n)
	else: g.br.load_level(n)

func _br_ent(tp: String) -> void:
	if not g.br.active: _msg("Enter a Backrooms level first"); return
	var e = g.br.ENT.spawn(tp, g.br, g.body.global_position, g.br.cfg)
	if e:
		var fwd = Vector3(-sin(g.cam_yaw), 0, -cos(g.cam_yaw))
		e.node.global_position = g.body.global_position + fwd * 9.0
		g.br.entities.append(e); _msg("Spawned " + tp + " in front of you")
	else: _msg(tp + " can't spawn here")

func _br_kill() -> void:
	for e in g.br.entities: if is_instance_valid(e.node): e.node.queue_free()
	g.br.entities.clear(); _msg("Entities cleared")

func _pz_enter(n: int) -> void:
	close()
	if g.br.active: g.br.leave()
	if g.P.car: g.toggle_car()
	if g.pz.mode == "": g.pz.enter()
	if n > 0: g.pz._start_night(n)

# ------------------------------------------------------------------ per-frame cheats
func _physics_process(dt: float) -> void:
	if g == null or g.mode == "title": return
	if g.inf_ammo: g.P.ammo.pistol = max(g.P.ammo.pistol, 90); g.P.ammo.rifle = max(g.P.ammo.rifle, 120)
	if g.god: g.P.hp = 100.0
	if super_car and g.P.car and g.P.car.throttle > 0.0:
		var c = g.P.car
		c.apply_central_force(-c.global_transform.basis.z * c.mass * 9.0 * c.throttle)
	if fly and not g.P.car and g.mode == "play" and not open:
		var f = Vector3(-sin(g.cam_yaw) * cos(g.cam_pitch), -sin(g.cam_pitch), -cos(g.cam_yaw) * cos(g.cam_pitch))
		var r = Vector3(cos(g.cam_yaw), 0, -sin(g.cam_yaw))
		var d = f * Input.get_axis("back", "fwd") + r * Input.get_axis("left", "right")
		if Input.is_action_pressed("jump"): d.y += 1.0
		if Input.is_key_pressed(KEY_CTRL): d.y -= 1.0
		var sp = fly_speed * (3.0 if Input.is_action_pressed("sprint") else 1.0)
		g.body.global_position += d * sp * dt; g.body.velocity = Vector3.ZERO
