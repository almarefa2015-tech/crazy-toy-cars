extends Control
## Main menu: live track map, car picker with 3D preview, track picker.

signal start_race

var car_holder: Node3D
var lbl_car: Label
var lbl_track: Label
var lbl_track_info: Label
var btn_race: Button
var btn_cup: Button
var lock_icon: TextureRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size = get_viewport().get_visible_rect().size
	get_viewport().size_changed.connect(func(): size = get_viewport().get_visible_rect().size)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.07, 0.2)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# live 3D map of the selected track, with toy cars driving around it
	var msvc := SubViewportContainer.new()
	msvc.stretch = true
	msvc.anchor_left = 0.0
	msvc.anchor_right = 0.42
	msvc.anchor_top = 0.0
	msvc.anchor_bottom = 1.0
	add_child(msvc)
	map_vp = SubViewport.new()
	map_vp.own_world_3d = true
	map_vp.msaa_3d = Viewport.MSAA_2X
	msvc.add_child(map_vp)
	map_root = Node3D.new()
	map_vp.add_child(map_root)
	map_cam = Camera3D.new()
	map_cam.fov = 45
	map_vp.add_child(map_cam)
	var frame := Panel.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0, 0, 0, 0)
	fs.border_color = Color(0.75, 1.0, 0.2)
	fs.set_border_width_all(6)
	fs.set_corner_radius_all(18)
	frame.add_theme_stylebox_override("panel", fs)
	frame.anchor_left = 0.0
	frame.anchor_right = 0.42
	frame.anchor_top = 0.0
	frame.anchor_bottom = 1.0
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	map_title = _label("", 40, Color(1, 0.9, 0.2))
	map_title.anchor_left = 0.0
	map_title.anchor_right = 0.42
	map_title.anchor_top = 0.02
	map_title.anchor_bottom = 0.12
	add_child(map_title)

	var right := VBoxContainer.new()
	right.anchor_left = 0.44
	right.anchor_right = 0.98
	right.anchor_top = 0.08
	right.anchor_bottom = 0.98
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 4)
	add_child(right)

	var h1 := _label("CHOOSE YOUR CAR", 34, Color(0.75, 1.0, 0.2))
	right.add_child(h1)

	# car preview
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(row)
	row.add_child(_arrow("res://ui/btn_left.png", func(): _change_car(-1)))
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(320, 170)
	svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	svc.add_child(vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.3, 3.0)
	cam.fov = 40
	vp.add_child(cam)
	cam.look_at(Vector3(0, 0.25, 0))
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, 35, 0)
	light.light_energy = 1.2
	vp.add_child(light)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.7, 0.95)
	env.ambient_light_energy = 0.8
	we.environment = env
	vp.add_child(we)
	var turntable := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.05
	cyl.height = 0.08
	turntable.mesh = cyl
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.55, 0.25, 0.85)
	tm.emission_enabled = true
	tm.emission = Color(0.35, 0.9, 0.1)
	tm.emission_energy_multiplier = 0.35
	turntable.material_override = tm
	turntable.position.y = -0.04
	vp.add_child(turntable)
	car_holder = Node3D.new()
	vp.add_child(car_holder)
	row.add_child(_arrow("res://ui/btn_right.png", func(): _change_car(1)))

	lbl_car = _label("", 30)
	right.add_child(lbl_car)

	var h2 := _label("TRACK", 30, Color(0.75, 1.0, 0.2))
	right.add_child(h2)
	var trow := HBoxContainer.new()
	trow.alignment = BoxContainer.ALIGNMENT_CENTER
	trow.add_theme_constant_override("separation", 14)
	right.add_child(trow)
	trow.add_child(_arrow("res://ui/btn_left.png", func(): _change_track(-1), 0.27))
	lock_icon = TextureRect.new()
	lock_icon.texture = load("res://ui/icon_lock.png")
	lock_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock_icon.custom_minimum_size = Vector2(44, 44)
	lock_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	trow.add_child(lock_icon)
	lbl_track = _label("", 32)
	lbl_track.custom_minimum_size = Vector2(300, 0)
	trow.add_child(lbl_track)
	trow.add_child(_arrow("res://ui/btn_right.png", func(): _change_track(1), 0.27))
	lbl_track_info = _label("", 22, Color(0.8, 0.8, 1.0))
	right.add_child(lbl_track_info)

	var RaceScript = preload("res://scripts/race.gd")
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 18)
	right.add_child(brow)
	btn_race = RaceScript.make_button("RACE!", func():
		if _blocked():
			return
		Game.cup_active = false
		start_race.emit(), Color(0.35, 0.75, 0.1))
	btn_race.custom_minimum_size = Vector2(240, 76)
	btn_race.add_theme_font_size_override("font_size", 42)
	brow.add_child(btn_race)
	btn_cup = RaceScript.make_button("CUP 🏆", func():
		if _blocked(true):
			return
		Game.start_cup()
		start_race.emit(), Color(0.95, 0.6, 0.1))
	btn_cup.text = "CUP"
	btn_cup.custom_minimum_size = Vector2(200, 76)
	btn_cup.add_theme_font_size_override("font_size", 42)
	brow.add_child(btn_cup)
	var cup_info := _label("CUP = all 5 tracks in a row, most points wins!", 18, Color(0.85, 0.85, 1.0))
	right.add_child(cup_info)

	# music / sound toggles (top right)
	var tg := HBoxContainer.new()
	tg.anchor_left = 1.0
	tg.anchor_right = 1.0
	tg.offset_left = -330
	tg.offset_right = -16
	tg.offset_top = 12
	tg.alignment = BoxContainer.ALIGNMENT_END
	tg.add_theme_constant_override("separation", 10)
	add_child(tg)
	var bm: Button = RaceScript.make_button("", func(): pass, Color(0.45, 0.2, 0.8))
	var bs: Button = RaceScript.make_button("", func(): pass, Color(0.45, 0.2, 0.8))
	for b in [bm, bs]:
		b.custom_minimum_size = Vector2(150, 52)
		b.add_theme_font_size_override("font_size", 20)
		tg.add_child(b)
	var refresh := func():
		bm.text = "MUSIC: " + ("ON" if Game.music_on else "OFF")
		bs.text = "SOUND: " + ("ON" if Game.sound_on else "OFF")
	bm.pressed.connect(func():
		Game.music_on = not Game.music_on
		Game.update_music()
		Game.save_data()
		refresh.call())
	bs.pressed.connect(func():
		Game.sound_on = not Game.sound_on
		Game.save_data()
		refresh.call())
	refresh.call()

	var sup := Button.new()
	sup.flat = true
	sup.text = "Help: " + Game.SUPPORT_EMAIL
	sup.add_theme_font_size_override("font_size", 15)
	sup.add_theme_color_override("font_color", Color(0.85, 0.85, 1.0, 0.8))
	sup.anchor_left = 0.42
	sup.offset_left = 14
	sup.offset_top = 10
	sup.pressed.connect(func(): OS.shell_open("mailto:" + Game.SUPPORT_EMAIL + "?subject=Crazy%20Toy%20Cars"))
	add_child(sup)

	_change_car(0)
	_change_track(0)


func _process(delta: float) -> void:
	car_holder.rotation.y += delta * 0.9
	if map_track == null or map_track.N == 0:
		return
	_map_t += delta
	var a := _map_t * 0.15
	map_cam.position = map_center + Vector3(sin(a) * map_radius, map_radius * 1.05, cos(a) * map_radius)
	map_cam.look_at(map_center)
	for i in map_cars.size():
		var c: Node3D = map_cars[i]
		var f := fmod(_map_t * 0.05 + float(i) / map_cars.size(), 1.0) * map_track.N
		var k := int(f) % map_track.N
		var p0 := map_track.samples[k]
		var p1 := map_track.samples[(k + 1) % map_track.N]
		var pos := p0.lerp(p1, f - floor(f))
		c.position = pos
		c.look_at(pos + map_track.tangents[k], Vector3.UP)


var map_vp: SubViewport
var map_root: Node3D
var map_cam: Camera3D
var map_title: Label
var map_track: Track
var map_cars: Array = []
var map_center := Vector3.ZERO
var map_radius := 40.0
var _map_t := 0.0
var _map_shown := -1


func _build_map() -> void:
	if _map_shown == Game.track_index:
		return
	_map_shown = Game.track_index
	for ch in map_root.get_children():
		ch.queue_free()
	map_cars.clear()
	var t: Dictionary = Game.TRACKS[Game.track_index]
	map_title.text = t["name"]
	var env := Environment.new()
	var sky := Sky.new()
	if t.has("sky_tex"):
		var pm := PanoramaSkyMaterial.new()
		pm.panorama = load(t["sky_tex"])
		sky.sky_material = pm
	else:
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = t["sky_top"]
		sm.sky_horizon_color = t["sky_horizon"]
		sm.ground_horizon_color = t["sky_horizon"]
		sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 0.97, 0.95)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	map_root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = t["sun"] * 0.8
	sun.light_color = t["sun_color"]
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	map_root.add_child(sun)
	map_track = Track.new()
	map_root.add_child(map_track)
	map_track.build(t["moves"], t["seed"], t)
	var lo := Vector3(INF, 0, INF)
	var hi := Vector3(-INF, 0, -INF)
	for p in map_track.samples:
		lo = Vector3(minf(lo.x, p.x), 0, minf(lo.z, p.z))
		hi = Vector3(maxf(hi.x, p.x), 0, maxf(hi.z, p.z))
	map_center = (lo + hi) * 0.5
	map_radius = maxf(hi.x - lo.x, hi.z - lo.z) * 0.95 + 10.0
	for i in 4:
		var holder := Node3D.new()
		var cm: Node3D = Game.make_car_model(Game.CARS[(Game.car_index + i * 3) % Game.CARS.size()]["model"], 3.4)
		cm.rotation.y = PI
		holder.add_child(cm)
		map_root.add_child(holder)
		map_cars.append(holder)


func _label(text: String, size: int, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.15, 0.02, 0.3))
	l.add_theme_constant_override("outline_size", maxi(6, size / 5))
	return l


func _arrow(tex: String, cb: Callable, s := 0.42) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = load(tex)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	var sz: Vector2 = b.texture_normal.get_size() * s
	b.custom_minimum_size = sz
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func(): Game.sfx("click", -6))
	b.pressed.connect(cb)
	return b


func _change_car(d: int) -> void:
	Game.car_index = posmod(Game.car_index + d, Game.CARS.size())
	Game.save_data()
	for ch in car_holder.get_children():
		ch.queue_free()
	var m: Node3D = Game.make_car_model(Game.CARS[Game.car_index]["model"], 1.9)
	car_holder.add_child(m)
	lbl_car.text = Game.CARS[Game.car_index]["name"]
	if Game.car_locked(Game.car_index):
		lbl_car.text += "  - COMING SOON"
	_refresh_buttons()


func _change_track(d: int) -> void:
	Game.track_index = posmod(Game.track_index + d, Game.TRACKS.size())
	_build_map()
	var locked := Game.track_index >= Game.unlocked
	lbl_track.text = Game.TRACKS[Game.track_index]["name"]
	lock_icon.visible = locked
	_refresh_buttons()
	var key := str(Game.track_index)
	if locked:
		lbl_track_info.text = "Finish top 3 on the previous track to unlock"
	elif Game.best.has(key):
		lbl_track_info.text = "Best: %s place" % Game.place_text(int(Game.best[key]))
	else:
		lbl_track_info.text = "%d laps  -  6 racers" % Game.LAPS
	if not locked:
		Game.save_data()


func _refresh_buttons() -> void:
	if btn_race == null or btn_cup == null:
		return
	var car_lock := Game.car_locked(Game.car_index)
	var track_lock := Game.track_index >= Game.unlocked
	btn_race.modulate = Color(1, 1, 1, 0.55 if (car_lock or track_lock) else 1.0)
	btn_cup.modulate = Color(1, 1, 1, 0.55 if car_lock else 1.0)


## Explain why the player can't start instead of silently ignoring the tap.
func _blocked(cup := false) -> bool:
	var msg := ""
	if Game.car_locked(Game.car_index):
		msg = "This car is COMING SOON - pick another car!"
	elif not cup and Game.track_index >= Game.unlocked:
		msg = "Track locked - finish top 3 on the previous track!"
	if msg == "":
		return false
	lbl_track_info.text = msg
	lbl_track_info.add_theme_color_override("font_color", Color(1.0, 0.6, 0.2))
	var tw := create_tween()
	lbl_track_info.pivot_offset = lbl_track_info.size * 0.5
	tw.tween_property(lbl_track_info, "scale", Vector2.ONE * 1.12, 0.12)
	tw.tween_property(lbl_track_info, "scale", Vector2.ONE, 0.12)
	get_tree().create_timer(2.5).timeout.connect(func():
		if is_instance_valid(lbl_track_info):
			lbl_track_info.add_theme_color_override("font_color", Color(0.8, 0.8, 1.0))
			_change_track(0))
	return true
