class_name Car
extends Node3D
## Arcade toy car. Movement is kinematic on a flat track; the race manager
## calls step() every physics frame.

const MODEL_SCALE := 2.0
const TURN_RATE := 2.2
const STUN_TIME := 3.0

var race: Node
var track: Track
var is_player := false
var ai := true
var display_name := ""
var color := Color.WHITE

var yaw := 0.0
var speed := 0.0
var max_speed := 17.0
var accel := 8.0
var steer := 0.0
var brake := false

var idx := 0
var frac := 0.0
var lateral := 0.0
var lap := 0
var finished := false
var place := 0

var item := ""
var stun := 0.0
var invuln := 0.0
var lane := 0.0
var lane_timer := 0.0
var item_timer := 0.0

var shield := 0.0           # seconds of bubble protection left
var boost := 0.0            # seconds of nitro left
var _shield_sprite: Sprite3D
var _ice_sprite: Sprite3D
var _boost_puff := 0.0

var pivot: Node3D            # rotates for flips
var model: Node3D
var height := 0.8
var _blink := 0.0


func setup(model_path: String) -> void:
	pivot = Node3D.new()
	add_child(pivot)
	model = Game.make_car_model(model_path, 2.1)
	pivot.add_child(model)
	height = 1.2
	_shield_sprite = Sprite3D.new()
	_shield_sprite.texture = preload("res://fx/shield_bubble.png")
	_shield_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_shield_sprite.pixel_size = 3.4 / 512.0
	_shield_sprite.modulate = Color(1, 1, 1, 0.7)
	_shield_sprite.shaded = false
	_shield_sprite.position.y = 0.9
	_shield_sprite.visible = false
	add_child(_shield_sprite)
	_ice_sprite = Sprite3D.new()
	_ice_sprite.texture = preload("res://fx/ice_cube.png")
	_ice_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_ice_sprite.pixel_size = 3.2 / 512.0
	_ice_sprite.modulate = Color(1, 1, 1, 0.85)
	_ice_sprite.shaded = false
	_ice_sprite.position.y = 1.4
	_ice_sprite.visible = false
	add_child(_ice_sprite)
	pivot.position.y = height * 0.5
	model.position.y = -height * 0.5
	lane = randf_range(-1.8, 1.8)
	item_timer = randf_range(1.5, 4.0)


func heading() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))


func progress() -> float:
	return lap * track.N + idx + frac


func is_stunned() -> bool:
	return stun > 0.0


## Called when a weapon hits the car. Returns true if the hit counted.
func hit(kind: String) -> bool:
	if shield > 0.0:
		shield = 0.0
		_shield_sprite.visible = false
		FX.burst(race, position + Vector3.UP, FX.TEX_STAR, Color(1, 0.9, 1.0), 18, 0.9, 7.0, 0.6)
		return false
	if stun > 0.0 or invuln > 0.0:
		return false
	stun = STUN_TIME
	if kind == "gum" or kind == "ice":
		# no flip: stuck in gum / frozen in an ice cube
		if kind == "ice":
			_ice_sprite.visible = true
			_ice_sprite.scale = Vector3.ONE * 0.3
			create_tween().tween_property(_ice_sprite, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			var tw0 := create_tween()
			tw0.tween_property(pivot, "scale", Vector3(1.15, 0.8, 1.15), 0.2)
			tw0.tween_property(pivot, "scale", Vector3.ONE, 0.3).set_delay(2.4)
		return true
	var base_y := height * 0.5
	pivot.position = Vector3(0, base_y, 0)
	pivot.rotation = Vector3.ZERO
	var side := 1.0 if randf() < 0.5 else -1.0
	var tw := create_tween()
	# 1) thrown up and flipped upside down
	tw.tween_property(pivot, "position:y", base_y + 1.8, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(pivot, "rotation:z", PI * side, 0.65)
	if kind == "oil":
		tw.parallel().tween_property(pivot, "rotation:y", TAU * 2.0, 0.9)
	tw.tween_property(pivot, "position:y", base_y, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# 2) lies upside down
	tw.tween_interval(1.05)
	# 3) hops and turns back over
	tw.tween_property(pivot, "position:y", base_y + 1.1, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(pivot, "rotation:z", TAU * side, 0.55)
	tw.tween_property(pivot, "position:y", base_y, 0.25).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): pivot.rotation = Vector3.ZERO)
	return true


func activate_shield(t: float) -> void:
	shield = t
	_shield_sprite.visible = true
	_shield_sprite.scale = Vector3.ONE * 0.2
	create_tween().tween_property(_shield_sprite, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func step(dt: float, racing: bool) -> void:
	if shield > 0.0:
		shield -= dt
		if shield <= 0.0:
			_shield_sprite.visible = false
	if boost > 0.0:
		boost -= dt
		_boost_puff -= dt
		if _boost_puff <= 0.0:
			_boost_puff = 0.04
			FX.burst(race, position - heading() * 1.3 + Vector3.UP * 0.5, FX.TEX_FLAME, Color(0.35, 0.6, 1.0), 2, 1.0, 1.5, 0.3)
	if stun > 0.0:
		stun -= dt
		speed = move_toward(speed, 0.0, 40.0 * dt)
		if stun <= 0.0:
			invuln = 1.6
			if _ice_sprite.visible:
				_ice_sprite.visible = false
				FX.burst(race, position + Vector3.UP, FX.TEX_STAR, Color(0.7, 0.9, 1.0), 16, 0.8, 6.0, 0.5)
	else:
		if invuln > 0.0:
			invuln -= dt
			_blink += dt
			model.visible = invuln <= 0.0 or fmod(_blink, 0.2) < 0.13
		else:
			model.visible = true
		var target := max_speed if racing else 0.0
		if boost > 0.0 and racing:
			target = max_speed * 1.55
		if brake:
			target = max_speed * 0.35
		if speed > target:
			speed = move_toward(speed, target, accel * 2.5 * dt)
		else:
			speed = move_toward(speed, target, accel * (3.0 if boost > 0.0 else 1.0) * dt)
		var grip := clampf(absf(speed) / 6.0, 0.0, 1.0)
		yaw -= steer * TURN_RATE * grip * dt

	position += heading() * speed * dt

	# keep on track
	var loc := track.locate(position, idx)
	var new_idx: int = loc[0]
	if idx > track.N * 3 / 4 and new_idx < track.N / 4:
		lap += 1
	elif idx < track.N / 4 and new_idx > track.N * 3 / 4:
		lap -= 1
	idx = new_idx
	frac = loc[1]
	lateral = loc[2]
	if absf(lateral) > Track.HALF_W:
		var r := track.right_at(idx)
		position -= r * (lateral - signf(lateral) * Track.HALF_W)
		lateral = signf(lateral) * Track.HALF_W
		speed *= pow(0.35, dt)
		# nudge heading along the wall
		var t := track.tangents[idx]
		var wall_yaw := atan2(t.x, t.z)
		if heading().dot(t) < 0:
			wall_yaw += PI
		yaw = lerp_angle(yaw, wall_yaw, clampf(4.0 * dt, 0, 1))
	position.y = 0.0
	rotation.y = yaw
	# body lean
	if stun <= 0.0:
		pivot.rotation.z = lerp_angle(pivot.rotation.z, steer * 0.08 * clampf(speed / maxf(max_speed, 1.0), 0, 1), 8 * dt)


## Simple racing AI
func think(dt: float, rank_ahead: Car, rank_behind: Car) -> void:
	lane_timer -= dt
	if lane_timer <= 0.0:
		lane_timer = randf_range(2.0, 5.0)
		lane = randf_range(-1.8, 1.8)
	var look := 7 + int(speed * 0.25)
	var ti := (idx + look) % track.N
	var target := track.samples[ti] + track.right_at(ti) * lane
	var to := target - position
	var want := atan2(to.x, to.z)
	var diff := wrapf(want - yaw, -PI, PI)
	steer = clampf(-diff * 2.2, -1.0, 1.0)
	# slow down for sharp bends
	var t1 := track.tangents[(idx + 4) % track.N]
	var t2 := track.tangents[(idx + 14) % track.N]
	brake = t1.dot(t2) < 0.3 and speed > max_speed * 0.8
	# use items
	if item != "":
		item_timer -= dt
		if item_timer <= 0.0:
			var use := false
			match item:
				"rocket", "zap", "water", "ice":
					use = rank_ahead != null and rank_ahead.position.distance_to(position) < 35.0
				"nitro", "shield":
					use = true
				"hammer":
					use = (rank_ahead != null and rank_ahead.position.distance_to(position) < 8.0) or (rank_behind != null and rank_behind.position.distance_to(position) < 8.0)
				"nails", "oil", "gum":
					use = rank_behind != null and rank_behind.position.distance_to(position) < 18.0
			if use or item_timer < -6.0:
				race.use_item(self)
				item_timer = randf_range(1.0, 3.5)
