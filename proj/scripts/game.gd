extends Node
## Global game data: cars, tracks, save file, input setup.

const PACKAGE := "com.khaled.crazytoycars"
const SUPPORT_EMAIL := "eng.khaled.musician@gmail.com"
## Premium cars/items are shown but locked until in-app purchases are added.
var premium_owned := false

func car_locked(i: int) -> bool:
	return bool(CARS[i].get("premium", false)) and not premium_owned

const SAVE_PATH := "user://save.cfg"
const LAPS := 3

const CARS := [
	{"name": "Monster Red", "model": "res://models/ai/red.glb"},
	{"name": "Blue Bolt", "model": "res://models/ai/blue.glb"},
	{"name": "Jungle Jeep", "model": "res://models/ai/jeep.glb"},
	{"name": "Sand Buggy", "model": "res://models/ai/yellow.glb"},
	{"name": "Purple Flame", "model": "res://models/ai/purple.glb"},
	{"name": "Orange Rally", "model": "res://models/ai/orange.glb"},
	{"name": "Toy Tank", "model": "res://models/ai/tank.glb", "premium": true},
	{"name": "Robo Racer", "model": "res://models/ai/robot.glb", "premium": true},
	{"name": "Rocket Truck", "model": "res://models/ai/rocket_truck.glb", "premium": true},
	{"name": "Golden Star", "model": "res://models/ai/gold.glb", "premium": true},
]

const TRACKS := [
	{"name": "Sunny Park", "moves": "RRRRRRRRDDDLLLDDDLLLLLUUUUUU", "seed": 11,
		"sky_top": Color(0.35, 0.6, 1.0), "sky_horizon": Color(0.75, 0.88, 1.0), "sun": 1.3, "sun_color": Color(1, 0.97, 0.9), "sun_angle": -50.0, "ai_speed": 0.93},
	{"name": "Twisty Town", "moves": "RRRRRDDRRRDDDLLDDLLLLLLUULUUUUUR", "seed": 23,
		"sky_top": Color(0.45, 0.4, 0.95), "sky_horizon": Color(1.0, 0.75, 0.6), "sun": 1.15, "sun_color": Color(1, 0.85, 0.7), "sun_angle": -30.0, "ai_speed": 0.97},
	{"name": "Dusk Speedway", "moves": "RRRRRRRRDDDDDLLLUULLLDDDDLLUUUUUUU", "seed": 37,
		"sky_top": Color(0.15, 0.12, 0.4), "sky_horizon": Color(0.95, 0.45, 0.45), "sun": 0.9, "sun_color": Color(1, 0.7, 0.55), "sun_angle": -22.0, "ai_speed": 1.0},
	{"name": "Candy Land", "moves": "RRRRRDDDLLDDDRRRDDLLLLLLLUUUUUUUUR", "seed": 51, "theme": "candy",
		"sky_top": Color(0.85, 0.6, 0.9), "sky_horizon": Color(1.0, 0.8, 0.9), "sun": 1.2, "sun_color": Color(1, 0.95, 0.95), "sun_angle": -45.0, "ai_speed": 1.0,
		"sky_tex": "res://art/candy_sky.jpg", "ground_tex": "res://art/candy_ground.jpg", "grass": Color(1.0, 0.62, 0.78),
		"props": ["res://art/candy_lollipop.png", "res://art/candy_cupcake.png", "res://art/candy_cane.png", "res://art/candy_bear.png"]},
	{"name": "Snow Mountain", "moves": "RRRRRRRDDLLLLDDRRRRDDLLLLLLLLUUUUUUR", "seed": 63, "theme": "snow",
		"sky_top": Color(0.5, 0.75, 1.0), "sky_horizon": Color(0.85, 0.92, 1.0), "sun": 1.1, "sun_color": Color(1, 1, 1), "sun_angle": -40.0, "ai_speed": 1.03,
		"sky_tex": "res://art/snow_sky.jpg", "ground_tex": "res://art/snow_ground.jpg", "grass": Color(0.9, 0.95, 1.0),
		"props": ["res://art/snow_tree.png", "res://art/snow_tree.png", "res://art/snow_man.png", "res://art/snow_igloo.png", "res://art/snow_crystal.png"]},
]

var car_index := 0
var track_index := 0
var unlocked := 5   # all tracks open for testing
var best := {}          # track index (String) -> best place
var rated := false
var music_on := true
var sound_on := true

# ---- championship cup ----
const CUP_POINTS := [10, 8, 6, 4, 2, 1]
var cup_active := false
var cup_round := 0
var cup_points := {}          # name -> points
var cup_ai := []              # [{name, model}] fixed rivals for the whole cup

var _music: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cache := {}
var rate_asks := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	load_data()
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -8
	add_child(_music)
	if ResourceLoader.exists("res://audio/music.ogg"):
		var m: AudioStream = load("res://audio/music.ogg")
		if m is AudioStreamOggVorbis:
			(m as AudioStreamOggVorbis).loop = true
		elif m is AudioStreamMP3:
			(m as AudioStreamMP3).loop = true
		_music.stream = m
	update_music()


func update_music() -> void:
	if _music.stream == null:
		return
	if music_on and not _music.playing:
		_music.play()
	elif not music_on and _music.playing:
		_music.stop()


## Play a short sound effect from res://audio/<name>.ogg
func sfx(name: String, volume_db := 0.0, pitch := 1.0) -> void:
	if not sound_on:
		return
	if not _sfx_cache.has(name):
		_sfx_cache[name] = load("res://audio/%s.ogg" % name)
	for p in _sfx_pool:
		if not p.playing:
			p.stream = _sfx_cache[name]
			p.volume_db = volume_db
			p.pitch_scale = pitch
			p.play()
			return


func start_cup() -> void:
	cup_active = true
	cup_round = 0
	cup_points = {"YOU": 0}
	cup_ai = []
	var names := ["Bolt", "Zoomy", "Turbo", "Sparky", "Dash", "Rusty", "Nitro"]
	names.shuffle()
	var models := range(CARS.size())
	models.shuffle()
	for k in 5:
		cup_ai.append({"name": names[k], "model": models[k % models.size()]})
		cup_points[names[k]] = 0
	track_index = 0


func cup_standings() -> Array:
	var arr := []
	for n in cup_points:
		arr.append([n, cup_points[n]])
	arr.sort_custom(func(a, b): return a[1] > b[1])
	return arr


func _setup_input() -> void:
	var map := {
		"steer_left": [KEY_A, KEY_LEFT],
		"steer_right": [KEY_D, KEY_RIGHT],
		"fire": [KEY_SPACE, KEY_W, KEY_UP],
		"brake": [KEY_S, KEY_DOWN],
		"pause": [KEY_ESCAPE, KEY_P],
		"swap1": [KEY_1],
		"swap2": [KEY_2],
	}
	for action in map:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)


func load_data() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	car_index = int(cf.get_value("game", "car", 0))
	track_index = int(cf.get_value("game", "track", 0))
	unlocked = int(cf.get_value("game", "unlocked", 1))
	best = cf.get_value("game", "best", {})
	rated = bool(cf.get_value("game", "rated", false))
	rate_asks = int(cf.get_value("game", "rate_asks", 0))
	music_on = bool(cf.get_value("game", "music_on", true))
	sound_on = bool(cf.get_value("game", "sound_on", true))
	car_index = clampi(car_index, 0, CARS.size() - 1)
	track_index = clampi(track_index, 0, unlocked - 1)


func save_data() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "car", car_index)
	cf.set_value("game", "track", track_index)
	cf.set_value("game", "unlocked", unlocked)
	cf.set_value("game", "best", best)
	cf.set_value("game", "rated", rated)
	cf.set_value("game", "rate_asks", rate_asks)
	cf.set_value("game", "music_on", music_on)
	cf.set_value("game", "sound_on", sound_on)
	cf.save(SAVE_PATH)


func record_result(track: int, place: int) -> void:
	var key := str(track)
	if not best.has(key) or place < int(best[key]):
		best[key] = place
	if place <= 3 and track + 1 < TRACKS.size():
		unlocked = maxi(unlocked, track + 2)
	save_data()


func open_store_page() -> void:
	rated = true
	save_data()
	if OS.get_name() == "Android":
		OS.shell_open("market://details?id=" + PACKAGE)
	else:
		OS.shell_open("https://play.google.com/store/apps/details?id=" + PACKAGE)


## Loads a car model and normalises it: 2 m long, wheels on the ground, centred.
func make_car_model(path: String, length := 2.0) -> Node3D:
	var holder := Node3D.new()
	var m: Node3D = load(path).instantiate()
	holder.add_child(m)
	for c in CARS:
		if c["model"] == path:
			m.rotation.y = deg_to_rad(float(c.get("yaw", 0.0)))
	var aabb := AABB()
	var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var xf: Transform3D = Transform3D.IDENTITY
		var n: Node = mi
		while n != null and n != holder:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var a: AABB = xf * (mi as MeshInstance3D).mesh.get_aabb()
		aabb = a if first else aabb.merge(a)
		first = false
	var s := length / maxf(aabb.size.z, 0.001)
	m.scale = Vector3.ONE * s
	var c := aabb.get_center()
	m.position = Vector3(-c.x * s, -aabb.position.y * s, -c.z * s)
	return holder


func place_text(p: int) -> String:
	match p:
		1: return "1st"
		2: return "2nd"
		3: return "3rd"
	return "%dth" % p
