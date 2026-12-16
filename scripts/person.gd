extends Node3D
## Skinned, motion-captured people: Quaternius "Universal Base Characters" bodies + "Universal Animation Library" 1 & 2
## (all CC0). Clothing is painted per body region by shaders/person.gdshader. Same API as the old procedural human.gd,
## so the player, peds and cops all use this.

const HumanS = preload("res://scripts/human.gd")
static var _scene = {}
static var _mesh = {}
static var _lib1: AnimationLibrary
static var _lib2: AnimationLibrary
static var _mat: ShaderMaterial
static var _hair = {}
static var _hair_mat = {}

var kind = "npc"
var speed = 0.0
var yaw = 0.0
var down_t = 0.0
var aim = false
var aim_pitch = 0.0
var weapon = "fists"
var recoil = 0.0
var cop = false
var drink_t = 0.0
var punch_kind = 0
var bottle: Node3D
var face_mi: MeshInstance3D
var driving = false
var _hidden = false
var fall = 0.0
var _down_state = 0   # 0 up, 1 down, 2 getting up
var _getup_t = 0.0
var _flash = 0.0

var model: Node3D
var skel: Skeleton3D
var body_mi: MeshInstance3D
var tree: AnimationTree
var gun_pistol: Node3D
var gun_rifle: Node3D
var muzzle: Node3D
var hand_att: BoneAttachment3D
var _act_anim: AnimationNodeAnimation
var _up_anim: AnimationNodeAnimation
var _far = false

const OUTFIT = {
	"glenn": {"top": Color(0.13, 0.42, 0.22), "bottom": Color(0.16, 0.18, 0.24), "shoes": Color(0.92, 0.92, 0.9), "skin": Color(0.8, 0.62, 0.5), "hair": Color(0.035, 0.03, 0.025), "hair_style": "hair-simpleparted", "face": "f_g_stare", "sleeves": 1, "legs": 1, "pattern": 0},
	"laith": {"top": Color(0.05, 0.05, 0.06), "bottom": Color(0.12, 0.12, 0.14), "shoes": Color(0.75, 0.08, 0.1), "skin": Color(0.84, 0.62, 0.5), "hair": Color(0.06, 0.045, 0.035), "hair_style": "hair-buzzed", "face": "f_l_2", "sleeves": 1, "legs": 1, "pattern": 2},
	"cop": {"top": Color(0.09, 0.13, 0.25), "bottom": Color(0.08, 0.1, 0.17), "shoes": Color(0.03, 0.03, 0.03), "sleeves": 1, "legs": 1, "pattern": 3},
}
const SKINS = [Color(0.95, 0.8, 0.68), Color(0.87, 0.68, 0.53), Color(0.74, 0.53, 0.38), Color(0.55, 0.37, 0.25), Color(0.36, 0.24, 0.16), Color(0.92, 0.74, 0.6)]
const HAIRS = [Color(0.03, 0.025, 0.02), Color(0.16, 0.09, 0.05), Color(0.36, 0.22, 0.1), Color(0.72, 0.56, 0.32), Color(0.5, 0.48, 0.46), Color(0.1, 0.06, 0.04)]
const TOPS = [Color(0.88, 0.88, 0.86), Color(0.1, 0.1, 0.12), Color(0.62, 0.1, 0.1), Color(0.09, 0.22, 0.5), Color(0.95, 0.45, 0.1), Color(0.18, 0.42, 0.24), Color(0.55, 0.5, 0.42), Color(0.42, 0.18, 0.48), Color(0.9, 0.78, 0.28), Color(0.33, 0.58, 0.74), Color(0.95, 0.4, 0.55)]
const BOTTOMS = [Color(0.13, 0.19, 0.33), Color(0.08, 0.08, 0.09), Color(0.45, 0.4, 0.3), Color(0.3, 0.3, 0.32), Color(0.55, 0.5, 0.4), Color(0.1, 0.14, 0.24), Color(0.2, 0.28, 0.45)]
const UPPER = ["spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]

static func _load_libs() -> void:
	if _lib1: return
	_lib1 = load("res://assets/chars/ual1.glb").instantiate().find_child("AnimationPlayer", true, false).get_animation_library("")
	_lib2 = load("res://assets/chars/ual2.glb").instantiate().find_child("AnimationPlayer", true, false).get_animation_library("")
	var sh = load("res://shaders/person.gdshader")
	_mat = ShaderMaterial.new(); _mat.shader = sh
	_mat.set_shader_parameter("body_tex", load("res://assets/chars/T_Superhero_Male_Dark.png"))
	_mat.set_shader_parameter("body_nrm", load("res://assets/chars/T_Superhero_Male_Normal.png"))
	_mat.set_shader_parameter("body_rough", load("res://assets/chars/T_Superhero_Male_Roughness.png"))

static func _cls(bone: String) -> int:
	# 0 head/neck · 1 torso · 2 arm · 3 legs+pelvis · 4 hand
	if bone.begins_with("upperarm") or bone.begins_with("lowerarm"): return 2
	if bone.begins_with("hand") or bone.begins_with("index") or bone.begins_with("middle") or bone.begins_with("ring") or bone.begins_with("pinky") or bone.begins_with("thumb"): return 4
	if bone.begins_with("thigh") or bone.begins_with("calf") or bone.begins_with("foot") or bone.begins_with("ball") or bone == "pelvis": return 3
	if bone.begins_with("spine") or bone.begins_with("clavicle"): return 1
	return 0

static func _body_mesh(g: String, mi: MeshInstance3D, sk: Skeleton3D) -> Mesh:
	# bake a body-region id into COLOR.r from the dominant skin weight
	if _mesh.has(g): return _mesh[g]
	var src: Mesh = mi.mesh
	var arr = src.surface_get_arrays(0)
	var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]; var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var nb = bw.size() / vv.size()
	var sk_res: Skin = mi.skin
	var names = []
	for b in sk_res.get_bind_count():
		var nm = sk_res.get_bind_name(b)
		if nm == &"": nm = sk.get_bone_name(sk_res.get_bind_bone(b))
		names.append(String(nm))
	# continuous body coordinates from the bind pose (T-pose), so clothing edges are clean lines
	var R = func(n): return sk.get_bone_global_rest(sk.find_bone(n)).origin
	var sx = abs(R.call("upperarm_r").x); var wx = abs(R.call("hand_r").x)
	var py = R.call("pelvis").y; var ay = R.call("foot_l").y; var ny = R.call("neck_01").y
	var cols = PackedColorArray(); cols.resize(vv.size())
	var uv2 = PackedVector2Array(); uv2.resize(vv.size())
	var nz = R.call("neck_01").z
	for v in vv.size():
		uv2[v] = Vector2(vv[v].x, vv[v].z - nz)
		var best = 0; var bwv = -1.0
		for k in nb:
			if bw[v * nb + k] > bwv: bwv = bw[v * nb + k]; best = bi[v * nb + k]
		var c = _cls(names[best] if best < names.size() else "")
		var p = vv[v]
		var armp = (abs(p.x) - sx) / (wx - sx); var legp = (p.y - ay) / (py - ay); var torp = (p.y - py) / (ny - py)
		cols[v] = Color(clampf((armp + 0.5) / 2.5, 0, 1), clampf((legp + 0.5) / 2.5, 0, 1), clampf((torp + 0.5) / 2.5, 0, 1), c / 4.0)
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	for c in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]: arr[c] = null
	var am = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if nb == 8 else 0)
	_mesh[g] = am
	return am

func setup(o = {}) -> void:
	_load_libs()
	var out: Dictionary = {}
	var who = o.get("who", "")
	var robot = o.get("robot", "")
	if robot in ["glenn", "laith"]: who = robot
	if who != "": out = OUTFIT[who]; kind = who
	cop = o.get("cop", false)
	if cop: out = OUTFIT.cop; kind = "cop"
	var female = o.get("female", randf() < 0.45 and who == "" and not cop)
	var g = "Female" if female else "Male"
	if not _scene.has(g): _scene[g] = load("res://assets/chars/Superhero_%s_FullBody.gltf" % g)
	model = _scene[g].instantiate(); add_child(model)
	model.rotation.y = 0.0
	skel = model.find_child("Skeleton3D", true, false)
	for mi in skel.get_children():
		if not (mi is MeshInstance3D): continue
		if mi.name.begins_with("Super"):
			body_mi = mi; mi.mesh = _body_mesh(g, mi, skel); mi.material_override = _mat
		elif mi.name == "Eyes" or mi.name == "Eyebrows":
			if who != "": mi.visible = false
	var skin: Color = out.get("skin", SKINS[randi() % SKINS.size()])
	var top: Color = out.get("top", TOPS[randi() % TOPS.size()])
	var bottom: Color = out.get("bottom", BOTTOMS[randi() % BOTTOMS.size()])
	var shoes: Color = out.get("shoes", [Color(0.95, 0.95, 0.95), Color(0.08, 0.08, 0.08), Color(0.35, 0.22, 0.12), Color(0.85, 0.2, 0.15)][randi() % 4])
	var sleeves = out.get("sleeves", [1, 1, 2, 0 if female else 1][randi() % 4])
	var legs = out.get("legs", 0 if randf() < 0.22 else 1)
	var pattern = out.get("pattern", [0, 0, 0, 1, 2, 3][randi() % 6])
	body_mi.set_instance_shader_parameter("skin_col", skin)
	body_mi.set_instance_shader_parameter("top_col", top)
	body_mi.set_instance_shader_parameter("bottom_col", bottom)
	body_mi.set_instance_shader_parameter("shoe_col", shoes)
	body_mi.set_instance_shader_parameter("opts", Vector4(sleeves, legs, pattern, 0.0))
	body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# hair
	var hcol: Color = out.get("hair", HAIRS[randi() % HAIRS.size()])
	var styles = ["hair-long", "hair-buns", "hair-long"] if female else ["hair-simpleparted", "hair-buzzed", "hair-buzzed", "", "hair-simpleparted"]
	var hs: String = out.get("hair_style", styles[randi() % styles.size()])
	if cop: hs = "hair-buzzed"
	var hair_list = [hs] if hs != "" else []
	if out.get("beard", false) or (not female and who == "" and randf() < 0.25): hair_list.append("hair-beard")
	monster = o.get("monster", "")
	if monster != "":
		var mc = {"shadow": Color(0.012, 0.011, 0.013), "mangled": Color(0.2, 0.1, 0.09), "faceling": Color(0.93, 0.84, 0.78), "hound": Color(0.1, 0.085, 0.08)}.get(monster, skin)
		for k in ["skin_col", "top_col", "bottom_col", "shoe_col"]: body_mi.set_instance_shader_parameter(k, mc)
		body_mi.set_instance_shader_parameter("opts", Vector4(0, 0, 0, 0.8 if monster == "mangled" else 0.0))
		if monster == "shadow": model.scale = Vector3(0.82, 1.18, 0.82)   # too tall, too thin
		if monster == "faceling": model.scale = Vector3(0.95, 1.06, 0.95)
		hair_list = []
		for mi in skel.get_children():
			if mi is MeshInstance3D and (mi.name == "Eyebrows" or mi.name == "Eyes"):
				mi.visible = monster in ["shadow", "hound"] and mi.name == "Eyes"
				if mi.visible:
					var em = StandardMaterial3D.new(); em.albedo_color = Color(1, 1, 0.95); em.emission_enabled = true; em.emission = Color(1, 0.98, 0.9); em.emission_energy_multiplier = 7.0; em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mi.material_override = em
	for h in hair_list: _add_hair(h, hcol)
	for mi in skel.get_children():
		if mi is MeshInstance3D and mi.name == "Eyebrows" and mi.visible:
			var om = mi.mesh.surface_get_material(0)
			if om is BaseMaterial3D:
				var bm: BaseMaterial3D = om.duplicate(); bm.albedo_color = Color(hcol.r * 1.8 + 0.02, hcol.g * 1.8 + 0.02, hcol.b * 1.8 + 0.02); mi.material_override = bm
	if cop: _cop_cap()
	elif who == "" and o.get("monster", "") == "":
		# Gainesville is a college town: backpacks, caps
		var R = func(n): return skel.get_bone_global_rest(skel.find_bone(n))
		if randf() < 0.32:
			var bm = StandardMaterial3D.new(); bm.albedo_color = [Color(0.1, 0.12, 0.2), Color(0.12, 0.12, 0.12), Color(0.55, 0.12, 0.1), Color(0.15, 0.35, 0.2), Color(0.85, 0.45, 0.1), Color(0.1, 0.2, 0.55)][randi() % 6]; bm.roughness = 0.8
			var bp = MeshInstance3D.new(); var bx = BoxMesh.new(); bx.size = Vector3(0.3, 0.4, 0.16); bp.mesh = bx; bp.material_override = bm
			_attach("spine_03", bp, Transform3D(Basis(), R.call("spine_03").origin + Vector3(0, -0.05, -0.19)))
			for sx in [-1.0, 1.0]:
				var st = MeshInstance3D.new(); var sb = BoxMesh.new(); sb.size = Vector3(0.04, 0.34, 0.03); st.mesh = sb; st.material_override = bm
				_attach("spine_03", st, Transform3D(Basis(Vector3.RIGHT, 0.15), R.call("spine_03").origin + Vector3(sx * 0.1, 0.0, 0.11)))
		if not female and hs != "hair-long" and randf() < 0.16:
			var cm = StandardMaterial3D.new(); cm.albedo_color = [Color(0.95, 0.45, 0.1), Color(0.08, 0.2, 0.55), Color(0.1, 0.1, 0.1), Color(0.9, 0.9, 0.9)][randi() % 4]; cm.roughness = 0.8
			var hb = R.call("Head").origin
			var cap = MeshInstance3D.new(); var sm = SphereMesh.new(); sm.radius = 0.112; sm.height = 0.112; sm.is_hemisphere = true; cap.mesh = sm; cap.material_override = cm
			_head_attach(cap, Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, hb.y + 0.15, -0.005)))
			var brim = MeshInstance3D.new(); var bb = BoxMesh.new(); bb.size = Vector3(0.17, 0.012, 0.1); brim.mesh = bb; brim.material_override = cm
			_head_attach(brim, Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, hb.y + 0.145, 0.12)))
	# photo faces for the two leads
	if who != "": _photo_face(out.face, skin)
	_build_tree()
	_build_guns()
	_scl = o.get("scale", randf_range(0.95, 1.04) * (0.97 if female else 1.0)); scale = Vector3.ONE * _scl
	if robot != "": _robotize(o.get("boss", false))

var core_mat: StandardMaterial3D
var monster = ""
func _robotize(boss: bool) -> void:
	var glow = Color(1.0, 0.1, 0.55) if boss else Color(1.0, 0.55, 0.1)
	if face_mi:
		var fm: StandardMaterial3D = face_mi.material_override.duplicate(); fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fm.albedo_color = Color(0.95, 0.9, 0.9); face_mi.material_override = fm
	body_mi.set_instance_shader_parameter("robot", Vector4(1.0, glow.r, glow.g, glow.b))
	if boss:
		body_mi.set_instance_shader_parameter("top_col", Color(0.12, 0.12, 0.14)); body_mi.set_instance_shader_parameter("bottom_col", Color(0.08, 0.08, 0.1))
	for mi in skel.get_children():
		if mi is MeshInstance3D and mi != body_mi and mi != face_mi:
			var m = StandardMaterial3D.new(); m.albedo_color = Color(0.1, 0.1, 0.11); m.metallic = 0.9; m.roughness = 0.25; mi.material_override = m
	var chrome = StandardMaterial3D.new(); chrome.albedo_color = Color(0.78, 0.8, 0.84); chrome.metallic = 1.0; chrome.roughness = 0.12
	var R = func(n): return skel.get_bone_global_rest(skel.find_bone(n))
	# glowing chest reactor + light
	core_mat = StandardMaterial3D.new(); core_mat.albedo_color = glow; core_mat.emission_enabled = true; core_mat.emission = glow; core_mat.emission_energy_multiplier = 6.0
	var core = MeshInstance3D.new(); var sm = SphereMesh.new(); sm.radius = 0.06; sm.height = 0.12; core.mesh = sm; core.material_override = core_mat
	_attach("spine_03", core, Transform3D(Basis(), R.call("spine_03").origin + Vector3(0, 0.02, 0.13)))
	var lt = OmniLight3D.new(); lt.light_color = glow; lt.light_energy = 1.5 if not boss else 2.5; lt.omni_range = 2.5
	_attach("spine_03", lt, Transform3D(Basis(), R.call("spine_03").origin + Vector3(0, 0.02, 0.3)))
	# eyes glow through the photo face
	for sx in [-1.0, 1.0]:
		var e = MeshInstance3D.new(); var es = SphereMesh.new(); es.radius = 0.012; es.height = 0.024; e.mesh = es
		var em = StandardMaterial3D.new(); em.albedo_color = glow; em.emission_enabled = true; em.emission = glow; em.emission_energy_multiplier = 9.0; em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; e.material_override = em
		_attach("Head", e, Transform3D(Basis(), R.call("Head").origin + Vector3(sx * 0.034, 0.105, 0.128)))
	if boss:
		for side in ["l", "r"]:
			var sx = -1.0 if side == "r" else 1.0
			var pa = MeshInstance3D.new(); var pb = BoxMesh.new(); pb.size = Vector3(0.2, 0.08, 0.2); pa.mesh = pb; pa.material_override = chrome
			_attach("upperarm_" + side, pa, Transform3D(Basis(Vector3.FORWARD, sx * 0.3), R.call("upperarm_" + side).origin + Vector3(sx * 0.03, 0.08, 0)))
			var sp = MeshInstance3D.new(); var cm = CylinderMesh.new(); cm.top_radius = 0.0; cm.bottom_radius = 0.035; cm.height = 0.16; sp.mesh = cm; sp.material_override = chrome
			_attach("upperarm_" + side, sp, Transform3D(Basis(), R.call("upperarm_" + side).origin + Vector3(sx * 0.03, 0.18, 0)))
		var hp = MeshInstance3D.new(); var tm = TorusMesh.new(); tm.inner_radius = 0.12; tm.outer_radius = 0.145; hp.mesh = tm; hp.material_override = chrome
		_attach("Head", hp, Transform3D(Basis(Vector3.FORWARD, PI / 2), R.call("Head").origin + Vector3(0, 0.1, -0.01)))
		var chain = MeshInstance3D.new(); var ch = TorusMesh.new(); ch.inner_radius = 0.11; ch.outer_radius = 0.13; chain.mesh = ch
		var gold = StandardMaterial3D.new(); gold.albedo_color = Color(1.0, 0.78, 0.3); gold.metallic = 1.0; gold.roughness = 0.2; chain.material_override = gold
		_attach("spine_03", chain, Transform3D(Basis(Vector3.RIGHT, 1.2), R.call("neck_01").origin + Vector3(0, -0.06, 0.06)))

func _attach(bone: String, node: Node3D, model_xf: Transform3D) -> void:
	var ba = BoneAttachment3D.new(); ba.bone_name = bone; skel.add_child(ba)
	ba.add_child(node); node.transform = skel.get_bone_global_rest(skel.find_bone(bone)).affine_inverse() * model_xf

func _add_hair(name: String, col: Color) -> void:
	if not _hair.has(name): _hair[name] = load("res://assets/chars/%s.glb" % name)
	var k = col.to_html()
	if not _hair_mat.has(k):
		var m = StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.55; m.specular = 0.35
		m.cull_mode = BaseMaterial3D.CULL_DISABLED; _hair_mat[k] = m
	var inst = _hair[name].instantiate()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		var tex = null
		var sm = m.mesh.surface_get_material(0)
		if sm is BaseMaterial3D: tex = sm.albedo_texture
		var mat: StandardMaterial3D = _hair_mat[k]
		if tex and mat.albedo_texture == null:
			mat = mat.duplicate(); mat.albedo_texture = tex; mat.albedo_color = Color(col.r * 1.6, col.g * 1.6, col.b * 1.6); _hair_mat[k] = mat
		var nm = MeshInstance3D.new(); nm.mesh = m.mesh; nm.skin = m.skin; nm.material_override = mat
		skel.add_child(nm); nm.skeleton = NodePath("..")
	inst.free()

func _head_attach(node: Node3D, model_xf: Transform3D) -> void:
	var ba = BoneAttachment3D.new(); ba.bone_name = "Head"; skel.add_child(ba)
	var bi = skel.find_bone("Head")
	var rest = skel.get_bone_global_rest(bi)
	ba.add_child(node); node.transform = rest.affine_inverse() * model_xf

func _photo_face(face: String, skin: Color) -> void:
	var fm = StandardMaterial3D.new(); fm.roughness = 0.75; fm.cull_mode = BaseMaterial3D.CULL_DISABLED; fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; fm.alpha_scissor_threshold = 0.25
	fm.albedo_texture = load("res://assets/%s.png" % face); fm.albedo_color = Color(0.92, 0.9, 0.88)
	face_mi = MeshInstance3D.new(); face_mi.mesh = HumanS._face_plate(); face_mi.material_override = fm
	face_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hb = skel.get_bone_global_rest(skel.find_bone("Head")).origin
	# unit-sphere patch around the head centre, facing +Z (model forward)
	_head_attach(face_mi, Transform3D(Basis().scaled(Vector3(0.112, 0.126, 0.142)), Vector3(0, hb.y + 0.097, -0.004)))

func _cop_cap() -> void:
	var hb = skel.get_bone_global_rest(skel.find_bone("Head")).origin
	var cm = StandardMaterial3D.new(); cm.albedo_color = Color(0.06, 0.08, 0.15); cm.roughness = 0.7
	var cap = MeshInstance3D.new(); var cy = CylinderMesh.new(); cy.top_radius = 0.118; cy.bottom_radius = 0.105; cy.height = 0.07; cap.mesh = cy; cap.material_override = cm
	_head_attach(cap, Transform3D(Basis(), Vector3(0, hb.y + 0.2, -0.005)))
	var brim = MeshInstance3D.new(); var bm = BoxMesh.new(); bm.size = Vector3(0.17, 0.012, 0.09); brim.mesh = bm; brim.material_override = cm
	_head_attach(brim, Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3(0, hb.y + 0.17, 0.11)))

func _anim(name: String) -> AnimationNodeAnimation:
	var a = AnimationNodeAnimation.new()
	a.animation = ("ual1/" if _lib1.has_animation(name) else "ual2/") + name
	return a

func _upper_filter(n: AnimationNode) -> void:
	n.filter_enabled = true
	for b in UPPER: n.set_filter_path(NodePath("Armature/Skeleton3D:" + b), true)
	for side in ["l", "r"]:
		for f in ["index", "middle", "ring", "pinky", "thumb"]:
			for i in [1, 2, 3]: n.set_filter_path(NodePath("Armature/Skeleton3D:%s_0%d_%s" % [f, i, side]), true)

func _build_tree() -> void:
	tree = AnimationTree.new(); model.add_child(tree)
	tree.root_node = NodePath("..")
	tree.add_animation_library("ual1", _lib1); tree.add_animation_library("ual2", _lib2)
	var bt = AnimationNodeBlendTree.new()
	var loco = AnimationNodeBlendSpace1D.new(); loco.min_space = 0.0; loco.max_space = 9.0
	var pts = [["Idle", 0.0], ["Walk", 1.5], ["Jog_Fwd", 3.6], ["Sprint", 6.6]]
	if monster in ["shadow", "mangled", "faceling"]: pts = [["Zombie_Idle", 0.0], ["Zombie_Walk_Fwd", 1.0], ["Jog_Fwd", 3.6], ["Sprint", 6.0]]
	elif monster == "hound": pts = [["Crouch_Idle", 0.0], ["Crouch_Fwd", 1.2], ["Sprint", 7.0]]
	for p in pts: loco.add_blend_point(_anim(p[0]), p[1])
	bt.add_node("loco", loco)
	bt.add_node("ts", AnimationNodeTimeScale.new())
	var aimbs = AnimationNodeBlendSpace1D.new(); aimbs.min_space = -1.0; aimbs.max_space = 1.0
	aimbs.add_blend_point(_anim("Pistol_Aim_Down"), -1.0); aimbs.add_blend_point(_anim("Pistol_Aim_Neutral"), 0.0); aimbs.add_blend_point(_anim("Pistol_Aim_Up"), 1.0)
	bt.add_node("aimpose", aimbs)
	var aim2 = AnimationNodeBlend2.new(); _upper_filter(aim2); bt.add_node("aim", aim2)
	var up = AnimationNodeOneShot.new(); _upper_filter(up); up.fadein_time = 0.12; up.fadeout_time = 0.2; bt.add_node("up", up)
	_up_anim = _anim("Consume"); bt.add_node("upanim", _up_anim)
	var act = AnimationNodeOneShot.new(); act.fadein_time = 0.08; act.fadeout_time = 0.18; bt.add_node("act", act)
	_act_anim = _anim("Punch_Jab"); bt.add_node("actanim", _act_anim)
	var st = AnimationNodeTransition.new(); st.xfade_time = 0.18
	for s in ["alive", "down", "getup", "drive"]: st.add_input(s)
	bt.add_node("state", st)
	bt.add_node("downanim", _anim("Death01")); bt.add_node("getupanim", _anim("LayToIdle")); bt.add_node("driveanim", _anim("Driving"))
	bt.connect_node("ts", 0, "loco")
	bt.connect_node("aim", 0, "ts"); bt.connect_node("aim", 1, "aimpose")
	bt.connect_node("up", 0, "aim"); bt.connect_node("up", 1, "upanim")
	bt.connect_node("act", 0, "up"); bt.connect_node("act", 1, "actanim")
	bt.connect_node("state", 0, "act"); bt.connect_node("state", 1, "downanim"); bt.connect_node("state", 2, "getupanim"); bt.connect_node("state", 3, "driveanim")
	bt.connect_node("output", 0, "state")
	tree.tree_root = bt
	tree.active = true
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.set("parameters/loco/blend_position", 0.0)
	tree.set("parameters/ts/scale", 1.0)
	tree.set("parameters/aim/blend_amount", 0.0)
	tree.set("parameters/state/transition_request", "alive")

func _build_guns() -> void:
	hand_att = BoneAttachment3D.new(); hand_att.bone_name = "hand_r"; skel.add_child(hand_att)
	var bi = skel.find_bone("hand_r"); var rest = skel.get_bone_global_rest(bi)
	# frame in model space at the bind pose (T-pose, right arm along -X): barrel along the fingers
	var fwd = (skel.get_bone_global_rest(skel.find_bone("middle_01_r")).origin - rest.origin).normalized()
	var upv = Vector3.UP
	var side = fwd.cross(upv).normalized(); upv = side.cross(fwd).normalized()
	var gb = Basis(side, upv, -fwd)   # gun's -Z = barrel
	var holder = Node3D.new(); hand_att.add_child(holder)
	holder.transform = rest.affine_inverse() * Transform3D(gb, rest.origin + fwd * 0.07 + upv * 0.0)
	var gm = StandardMaterial3D.new(); gm.albedo_color = Color(0.07, 0.07, 0.08); gm.metallic = 0.8; gm.roughness = 0.35
	gun_pistol = Node3D.new(); holder.add_child(gun_pistol)
	_box(gun_pistol, Vector3(0.032, 0.045, 0.19), gm, Vector3(0, 0.035, -0.06)); _box(gun_pistol, Vector3(0.03, 0.1, 0.045), gm, Vector3(0, -0.01, 0.0), Vector3(0.25, 0, 0))
	gun_rifle = Node3D.new(); holder.add_child(gun_rifle)
	_box(gun_rifle, Vector3(0.05, 0.08, 0.5), gm, Vector3(0, 0.04, -0.12)); _box(gun_rifle, Vector3(0.022, 0.022, 0.32), gm, Vector3(0, 0.05, -0.52))
	_box(gun_rifle, Vector3(0.04, 0.14, 0.05), gm, Vector3(0, -0.04, -0.17), Vector3(-0.2, 0, 0)); _box(gun_rifle, Vector3(0.045, 0.09, 0.22), gm, Vector3(0, 0.0, 0.2))
	muzzle = Node3D.new(); holder.add_child(muzzle); muzzle.position = Vector3(0, 0.04, -0.4)
	gun_pistol.visible = false; gun_rifle.visible = false

func _box(p: Node3D, s: Vector3, m: Material, pos: Vector3, rot = Vector3.ZERO) -> void:
	var mi = MeshInstance3D.new(); var b = BoxMesh.new(); b.size = s; mi.mesh = b; mi.material_override = m; mi.position = pos; mi.rotation = rot; p.add_child(mi)

# ------------------------------------------------------------------ API (same as human.gd)
func do_punch(k = -1) -> void:
	punch_kind = (punch_kind + 1) % 3 if k < 0 else k
	_one_shot(["Punch_Jab", "Punch_Cross", "Melee_Hook"][punch_kind], 1.35)
func do_kick() -> void: _one_shot("Melee_Hook", 1.2)
func knock(tm = 3.0) -> void:
	down_t = tm; fall = 1.0
	if _down_state != 1: _down_state = 1; tree.set("parameters/state/transition_request", "down")
func flinch() -> void:
	_flash = 1.0
	if _down_state == 0: _one_shot("Hit_Chest" if randf() < 0.6 else "Hit_Head", 1.4)
func do_gesture(_g = "agree", tm = 1.8) -> void:
	_one_shot(["Yes", "Idle_No", "Interact"][randi() % 3] if _g != "agree" else "Yes", 1.0)
func fire() -> void: recoil = 1.0
func do_scare() -> void: _one_shot("Zombie_Scratch", 1.6)
func set_weapon(wp: String) -> void:
	weapon = wp; gun_pistol.visible = wp == "pistol"; gun_rifle.visible = wp == "rifle"
func set_face(face: String) -> void:
	if face_mi == null: return
	var m: StandardMaterial3D = face_mi.material_override.duplicate(); m.albedo_texture = load("res://assets/%s.png" % face); face_mi.material_override = m
func hide_model(h: bool) -> void: _hidden = h; visible = not h
func muzzle_pos() -> Vector3: return muzzle.global_position
func do_drink() -> void:
	drink_t = 2.0
	if bottle == null:
		bottle = load("res://scripts/backrooms.gd")._bottle(); hand_att.add_child(bottle); bottle.position = Vector3(0, 0.08, 0)
	bottle.visible = true
	_up_anim.animation = "ual2/Consume"
	tree.set("parameters/up/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
func drinking() -> bool: return drink_t > 0.0
func set_driving(on: bool) -> void:
	driving = on
	tree.set("parameters/state/transition_request", "drive" if on else "alive")

var seat_car: Node3D
var seat_xf = Transform3D()
const SEAT_Y = {"sports": -0.02, "sedan": 0.08, "taxi": 0.08, "police": 0.08, "hatch": 0.12, "suv": 0.32, "pickup": 0.34, "bus": 0.85, "armored": 0.75}
func sit_in(car) -> void:
	# visible driver: seated with the Driving clip, glued to the car's (interpolated) transform
	seat_car = car
	if car == null:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT if kind == "npc" or kind == "cop" else Node.PHYSICS_INTERPOLATION_MODE_ON
		set_driving(false); return
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var S: Dictionary = car.S
	var z = (0.34 if car.type != "sports" else 0.05) if car.type != "bus" else -S.len * 0.5 + 1.5
	seat_xf = Transform3D(Basis(Vector3.UP, PI), Vector3(-S.W * 0.22, SEAT_Y.get(car.type, 0.1), z))
	_hidden = false; visible = true
	set_driving(true)

func _one_shot(name: String, spd = 1.0) -> void:
	_act_anim.animation = ("ual1/" if _lib1.has_animation(name) else "ual2/") + name
	tree.set("parameters/act/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	_act_anim.play_mode = AnimationNodeAnimation.PLAY_MODE_FORWARD
	tree.speed_scale = 1.0
	_act_speed = spd
var _act_speed = 1.0

func tick(dt: float, cam_pos: Vector3) -> void:
	var d2 = global_position.distance_squared_to(cam_pos)
	visible = not _hidden and not fp_hide and d2 < 170.0 * 170.0
	if seat_car and is_instance_valid(seat_car):
		global_transform = seat_car.get_global_transform_interpolated() * seat_xf
		scale = Vector3.ONE * _scl
	if not visible: return
	if seat_car == null: rotation.y = yaw
	# far people animate at a lower rate (cheap crowds)
	var far = d2 > 55.0 * 55.0
	_acc += dt
	if far and _acc < 0.066: return
	var adt = _acc; _acc = 0.0
	var s = clampf(speed, 0.0, 10.0)
	var cur = float(tree.get("parameters/loco/blend_position"))
	tree.set("parameters/loco/blend_position", lerpf(cur, s, clampf(adt * 8.0, 0.0, 1.0)))
	tree.set("parameters/ts/scale", (1.0 if s < 6.6 else s / 6.6) * (1.35 if monster == "hound" else 1.0))
	var aiming = aim and weapon != "fists" and _down_state == 0 and not driving
	var ab = float(tree.get("parameters/aim/blend_amount"))
	tree.set("parameters/aim/blend_amount", move_toward(ab, 1.0 if (aiming or weapon == "rifle") else 0.0, adt * 6.0))
	tree.set("parameters/aimpose/blend_position", clampf(-aim_pitch * 1.6 + recoil * 0.25, -1.0, 1.0) if aiming else -0.35)
	recoil = max(0.0, recoil - adt * 8.0)
	if drink_t > 0.0:
		drink_t -= adt
		if drink_t <= 0.0 and bottle: bottle.visible = false
	if _down_state == 1:
		down_t -= adt
		if down_t <= 0.0: _down_state = 2; _getup_t = 2.1; tree.set("parameters/state/transition_request", "getup")
	elif _down_state == 2:
		_getup_t -= adt; fall = max(0.0, _getup_t / 2.1)
		if _getup_t <= 0.0: _down_state = 0; fall = 0.0; tree.set("parameters/state/transition_request", "drive" if driving else "alive")
	if _flash > 0.0:
		_flash = max(0.0, _flash - adt * 5.0); body_mi.set_instance_shader_parameter("flash", _flash * 0.35)
	tree.advance(adt * (_act_speed if bool(tree.get("parameters/act/active")) else 1.0))
var _acc = 0.0
var _scl = 1.0
var fp_hide = false
