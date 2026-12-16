extends SceneTree
var n = 0
func _process(dt):
	n += 1
	if n == 2:
		var C = load("res://scripts/car.gd"); var P = load("res://scripts/person.gd"); var H = load("res://scripts/human.gd")
		for t in ["sedan", "sports", "sedan", "suv", "sports"]:
			var t0 = Time.get_ticks_usec(); var c = C.new(); get_root().add_child(c); c.setup(t); print("car ", t, " ", (Time.get_ticks_usec() - t0) / 1000.0, " ms")
		for i in 4:
			var t0 = Time.get_ticks_usec(); var p = P.new(); get_root().add_child(p); p.setup({}); print("person ", (Time.get_ticks_usec() - t0) / 1000.0, " ms")
		var t1 = Time.get_ticks_usec(); var h = H.new(); get_root().add_child(h); h.setup({}); print("old human ", (Time.get_ticks_usec() - t1) / 1000.0, " ms")
		quit()
	return false
