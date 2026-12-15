extends Node
## Engine/tyre/wind/siren loops, one-shot SFX pool and 4 radio stations.

const STATIONS = [
	{"name": "PHONK 104.9", "dj": "drift phonk · Gainesville after dark", "file": "radio_phonk"},
	{"name": "SUNSET WAVE 88.3", "dj": "synthwave for Archer Rd sunsets", "file": "radio_wave"},
	{"name": "SWAMP TRAP 99.5", "dj": "Gator Nation bass", "file": "radio_trap"},
	{"name": "LO-FI GLENN 91.1", "dj": "beats to steal cars to", "file": "radio_lofi"},
]
var game
var engine: AudioStreamPlayer
var skid: AudioStreamPlayer
var wind: AudioStreamPlayer
var city: AudioStreamPlayer
var radio: AudioStreamPlayer
var station = 0          # index; STATIONS.size() = radio off
var radio_on = false
var _st_time = [0.0, 0.0, 0.0, 0.0]
var pool: Array = []
var streams = {}
var vol_master = 0.8
var vol_music = 0.7
var vo: AudioStreamPlayer

func _stream(n: String, loop = false) -> AudioStream:
	var key = n + ("L" if loop else "")
	if streams.has(key): return streams[key]
	var s: AudioStreamOggVorbis = load("res://assets/snd/%s.ogg" % n).duplicate()
	s.loop = loop; streams[key] = s; return s

func _loop(n: String, vol = -10.0) -> AudioStreamPlayer:
	var p = AudioStreamPlayer.new(); p.stream = _stream(n, true); p.volume_db = vol; add_child(p); p.play(); return p

func setup(g) -> void:
	game = g
	engine = _loop("engine", -80); skid = _loop("skid", -80); wind = _loop("wind", -80); city = _loop("city", -18)
	radio = AudioStreamPlayer.new(); add_child(radio)
	vo = AudioStreamPlayer.new(); vo.volume_db = 2.0; add_child(vo)
	for i in 12:
		var p = AudioStreamPlayer3D.new(); p.unit_size = 12.0; p.max_distance = 220.0; add_child(p); pool.append(p)
	apply_volume()

func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(max(0.001, vol_master)))
	radio.volume_db = linear_to_db(max(0.001, vol_music)) - 4.0

func sfx(n: String, pos = null, vol = 0.0, pitch = 1.0) -> void:
	var p: AudioStreamPlayer3D = null
	for q in pool:
		if not q.playing: p = q; break
	if p == null: p = pool[0]
	p.stream = _stream(n); p.volume_db = vol; p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.global_position = pos if pos != null else (game.cam.global_position if game and game.cam else Vector3.ZERO)
	p.play()

func set_radio(on: bool) -> void:
	radio_on = on
	_update_radio()

func next_station() -> void:
	_save_time()
	station = (station + 1) % (STATIONS.size() + 1)
	_update_radio()
	if game and game.hud: game.hud.show_radio(STATIONS[station].name if station < STATIONS.size() else "RADIO OFF", STATIONS[station].dj if station < STATIONS.size() else "")

func _save_time() -> void:
	if radio.playing and station < STATIONS.size(): _st_time[station] = radio.get_playback_position()

func _update_radio() -> void:
	if not radio_on or station >= STATIONS.size():
		_save_time(); radio.stop(); return
	var s = _stream(STATIONS[station].file, true)
	if radio.stream != s or not radio.playing:
		radio.stream = s; radio.play(_st_time[station] + randf() * 2.0)

func tick(dt: float) -> void:
	_st_time = _st_time.map(func(x): return x + dt)
	var car = game.P.car if game else null
	if car and game.mode == "play":
		var rpm = clampf(abs(car.speed) / car.S.top, 0.0, 1.0)
		var gear_rpm = fmod(rpm * 5.0, 1.0) * 0.6 + 0.4 if rpm > 0.05 else 0.25
		var pitch = 0.55 + gear_rpm * 1.1 + rpm * 0.5 + car.throttle * 0.08
		engine.pitch_scale = lerpf(engine.pitch_scale, pitch, dt * 8.0)
		engine.volume_db = lerpf(engine.volume_db, -14.0 + car.throttle * 6.0, dt * 6.0)
		var sl = clampf((car.slip_amount - 0.35) * 1.4, 0.0, 1.0) * (1.0 if car.grounded > 0 and abs(car.speed) > 3 else 0.0)
		skid.volume_db = lerpf(skid.volume_db, linear_to_db(max(0.0001, sl * 0.5)), dt * 10.0)
		wind.volume_db = linear_to_db(max(0.0001, clampf(abs(car.speed) / 60.0, 0.0, 1.0) * 0.35))
	else:
		engine.volume_db = -80; skid.volume_db = -80; wind.volume_db = -80
	city.volume_db = -20.0 + (2.0 if not car else -4.0)

func voice(text: String) -> void:
	var path = "res://assets/vo/%s.ogg" % text.md5_text()
	if not ResourceLoader.exists(path): return
	vo.stream = load(path); vo.play()
	radio.volume_db = linear_to_db(max(0.001, vol_music)) - 14.0
	await vo.finished
	apply_volume()
