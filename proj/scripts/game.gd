extends Node
## Global game data: cars, tracks, save file, input setup.

const PACKAGE := "com.khaled.crazytoycars"
const SAVE_PATH := "user://save.cfg"
const LAPS := 3

const CARS := [
	{"name": "Monster Red", "model": "res://models/ai/red.glb"},
	{"name": "Blue Bolt", "model": "res://models/ai/blue.glb", "yaw": -90.0},
	{"name": "Jungle Jeep", "model": "res://models/ai/jeep.glb"},
	{"name": "Sand Buggy", "model": "res://models/ai/yellow.glb"},
	{"name": "Purple Flame", "model": "res://models/ai/purple.glb", "yaw": 90.0},
	{"name": "Orange Rally", "model": "res://models/ai/orange.glb", "yaw": 90.0},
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
var rate_asks := 0


func _ready() -> void:
	_setup_input()
	load_data()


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
	car_index = clampi(car_index, 0, CARS.size() - 1)
	unlocked = TRACKS.size()
	track_index = clampi(track_index, 0, unlocked - 1)


func save_data() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "car", car_index)
	cf.set_value("game", "track", track_index)
	cf.set_value("game", "unlocked", unlocked)
	cf.set_value("game", "best", best)
	cf.set_value("game", "rated", rated)
	cf.set_value("game", "rate_asks", rate_asks)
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
