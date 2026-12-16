extends SceneTree
var p
var n = 0
func _process(dt):
	n += 1
	if n == 1:
		var P = load("res://scripts/person.gd")
		p = P.new(); get_root().add_child(p); p.setup({}); p.speed = 1.5
	elif n < 12: p.tick(0.05, Vector3(0, 1, 5))
	else:
		var sk = p.skel; var b = sk.find_bone("thigh_l")
		print("pose ", sk.get_bone_pose_rotation(b), " rest ", sk.get_bone_rest(b).basis.get_rotation_quaternion())
		print("active ", p.tree.active, " state ", p.tree.get("parameters/state/current_state"), " loco ", p.tree.get("parameters/loco/blend_position"))
		print("anim ok ", p.tree.has_animation("ual1/Walk"), " root ", p.tree.root_node, " -> ", p.tree.get_node_or_null(p.tree.root_node))
		quit()
	return false
