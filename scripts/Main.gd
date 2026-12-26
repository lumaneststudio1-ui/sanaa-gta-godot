extends Node3D

var world: SanaaWorld
var traffic: TrafficManager
var audio: EngineAudio
var hud: GameHUD
var vehicle: YemeniVehicle
var player: SanaaPlayer
var cam: Camera3D

var started: bool = false
var in_vehicle: bool = false
var time_idx: int = 0
var cam_idx: int = 0
var vehicle_idx: int = 0
var muted: bool = false

var wp_active: bool = false
var wp_pos: Vector3 = Vector3.ZERO
var wp_label: String = ""

var _cam_yaw_lag: float = 0.0
var _foot_camera_yaw: float = 0.0
var _loc_timer: float = 0.0
var _cached_loc: Dictionary = {"street": "شارع الزبيري", "area": "ميدان التحرير"}

const CAM_MODES := [
	{"label": "خلف السيارة (GTA)", "dist": 8.8, "height": 3.5, "look": 9.0, "hood": false},
	{"label": "منظور الكبوت الداخلي", "dist": -0.5, "height": 1.72, "look": 20.0, "hood": true},
	{"label": "بانوراما المدينة", "dist": 14.2, "height": 6.4, "look": 8.0, "hood": false},
	{"label": "منظور علوي كلاسيك", "dist": 3.0, "height": 42.0, "look": 3.0, "hood": false},
]

func _ready() -> void:
	world = SanaaWorld.new()
	add_child(world)
	world.build_world()

	traffic = TrafficManager.new()
	add_child(traffic)
	traffic.setup_traffic(world.map_data)

	audio = EngineAudio.new()
	add_child(audio)

	cam = Camera3D.new()
	cam.fov = 58.0
	cam.near = 0.85
	cam.far = 1650.0
	cam.current = true
	add_child(cam)

	hud_setup()

	var sp: Dictionary = world.map_data.get("meta", {}).get("spawn", {})
	_spawn_vehicle(0, Vector3(float(sp.get("x", -94.3)), 0.85, float(sp.get("z", 292.6))), float(sp.get("rot", 1.95)))
	player = SanaaPlayer.new()
	add_child(player)
	player.global_position = vehicle.global_position + Vector3(-2.5, -0.55, 0.0)
	player.rotation.y = vehicle.rotation.y
	player.visible = false
	player.set_physics_process(false)
	_apply_time(0)

func hud_setup() -> void:
	hud = GameHUD.new()
	add_child(hud)
	hud.setup_hud(world.map_data)
	hud.start_game_pressed.connect(_on_start_game)
	hud.vehicle_selected.connect(_spawn_vehicle)
	hud.time_toggle_pressed.connect(_cycle_time)
	hud.camera_toggle_pressed.connect(_cycle_camera)
	hud.sound_toggle_pressed.connect(_toggle_sound)
	hud.teleport_requested.connect(_on_teleport)
	hud.waypoint_requested.connect(_on_set_waypoint)
	hud.waypoint_cleared.connect(_on_clear_waypoint)
	hud.interact_pressed.connect(_toggle_vehicle)
	hud.jump_pressed.connect(_on_player_jump)

func _on_start_game(v_idx: int) -> void:
	started = true
	if v_idx != vehicle_idx:
		_spawn_vehicle(v_idx)
	in_vehicle = false
	player.global_position = vehicle.global_position + Vector3(-2.5, -0.55, 0.0)
	player.rotation.y = vehicle.rotation.y
	_foot_camera_yaw = player.rotation.y
	player.visible = true
	player.set_physics_process(true)
	hud.set_pedestrian_mode(true)
	hud.set_interaction_hint(true)
	hud.show_toast("تحرك بحرية — اقترب من السيارة واضغط (اركب السيارة)")

func _spawn_vehicle(idx: int, override_pos: Variant = null, override_rot: Variant = null) -> void:
	var pos := Vector3(-94.3, 0.85, 292.6)
	var rot_y := 1.95
	if vehicle != null:
		pos = vehicle.global_position + Vector3(0.0, 0.5, 0.0)
		rot_y = vehicle.rotation.y
		vehicle.queue_free()
	if override_pos != null:
		pos = override_pos
	if override_rot != null:
		rot_y = float(override_rot)

	vehicle_idx = posmod(idx, YemeniVehicle.CATALOG.size())
	vehicle = YemeniVehicle.new()
	vehicle.configure_vehicle(vehicle_idx)
	vehicle.position = pos
	vehicle.rotation = Vector3(0.0, rot_y, 0.0)
	add_child(vehicle)

	var preset: Dictionary = SanaaWorld.TIME_PRESETS[time_idx]
	vehicle.set_headlight_energy(float(preset["headlight_energy"]))
	audio.set_vehicle_tone(str(vehicle.spec["id"]))
	_cam_yaw_lag = rot_y
	if player != null and started and not in_vehicle:
		player.global_position = vehicle.global_position + Vector3(-2.5, -0.55, 0.0)
	if started:
		hud.show_toast("تم اختيار: %s" % str(vehicle.spec["name"]))

func _toggle_vehicle() -> void:
	if not started or vehicle == null or player == null:
		return
	if in_vehicle:
		if vehicle.speed_kmh > 12.0:
			hud.show_toast("خفف السرعة قبل النزول")
			return
		var side := vehicle.global_transform.basis.x
		player.global_position = vehicle.global_position + side * 2.25 + Vector3(0.0, -0.55, 0.0)
		player.rotation.y = vehicle.rotation.y
		_foot_camera_yaw = player.rotation.y
		player.velocity = Vector3.ZERO
		player.visible = true
		player.set_physics_process(true)
		in_vehicle = false
		hud.set_pedestrian_mode(true)
		hud.set_interaction_hint(_player_near_vehicle())
		hud.show_toast("نزلت من السيارة")
	else:
		if not _player_near_vehicle():
			hud.show_toast("اقترب من السيارة أولاً")
			return
		in_vehicle = true
		player.visible = false
		player.set_physics_process(false)
		vehicle.ctrl_throttle = 0.0
		vehicle.ctrl_brake = 1.0
		hud.set_pedestrian_mode(false)
		hud.show_toast("قد السيارة — اضغط زر التفاعل للنزول")

func _player_near_vehicle() -> bool:
	return player != null and vehicle != null and player.global_position.distance_to(vehicle.global_position) < 5.0

func _on_player_jump() -> void:
	if started and not in_vehicle and player != null:
		player.jump_requested = true

func _apply_time(idx: int) -> void:
	time_idx = posmod(idx, SanaaWorld.TIME_PRESETS.size())
	var preset := world.apply_time_preset(time_idx)
	if vehicle != null:
		vehicle.set_headlight_energy(float(preset["headlight_energy"]))
	if hud.btn_time != null:
		hud.btn_time.text = str(preset["label"]).split(" ")[0]
	if started:
		hud.show_toast("الوقت: %s" % str(preset["label"]))

func _cycle_time() -> void:
	_apply_time(time_idx + 1)

func _cycle_camera() -> void:
	cam_idx = (cam_idx + 1) % CAM_MODES.size()
	hud.show_toast("الكاميرا: %s" % str(CAM_MODES[cam_idx]["label"]))

func _toggle_sound() -> void:
	muted = not muted
	audio.set_muted(muted)
	hud.btn_sound.text = "صامت" if muted else "صوت"

func _on_teleport(pos: Vector3, rot_y: float, label: String) -> void:
	if vehicle == null:
		return
	vehicle.global_position = pos
	vehicle.rotation = Vector3(0.0, rot_y, 0.0)
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO
	if player != null and not in_vehicle:
		player.global_position = pos + Vector3(-2.5, -0.55, 0.0)
		_foot_camera_yaw = rot_y
	_cam_yaw_lag = rot_y
	hud.show_toast("وصلت إلى: %s" % label)

func _on_set_waypoint(pos: Vector3, label: String) -> void:
	wp_active = true
	wp_pos = pos
	wp_label = label
	world.set_waypoint_pos(pos, true)
	hud.show_toast("تم تحديد المسار: %s" % label)

func _on_clear_waypoint() -> void:
	wp_active = false
	world.set_waypoint_pos(Vector3.ZERO, false)
	hud.show_toast("تم إلغاء المسار")

func _process(delta: float) -> void:
	if vehicle == null:
		return

	var active_pos := vehicle.global_position
	if started and in_vehicle:
		vehicle.ctrl_throttle = hud.throttle
		vehicle.ctrl_brake = hud.brake_val
		vehicle.ctrl_steer = hud.steer_val
		vehicle.ctrl_handbrake = hud.handbrake
		vehicle.ctrl_boost = hud.boost
		audio.update_params(vehicle.rpm_norm, hud.horn, vehicle.is_drifting)
	elif started:
		vehicle.ctrl_throttle = 0.0
		vehicle.ctrl_brake = 1.0
		vehicle.ctrl_steer = 0.0
		vehicle.ctrl_handbrake = false
		vehicle.ctrl_boost = false
		player.move_input = hud.foot_move
		player.sprinting = hud.foot_sprint
		_foot_camera_yaw += hud.consume_look_delta() * 0.008
		player.camera_yaw = _foot_camera_yaw
		active_pos = player.global_position
		audio.update_params(0.12, false, false)
	else:
		vehicle.ctrl_throttle = 0.0
		vehicle.ctrl_brake = 1.0
		audio.update_params(0.18, false, false)

	if started and not in_vehicle:
		hud.set_interaction_hint(_player_near_vehicle())

	traffic.update_traffic(delta, active_pos)
	_update_camera(delta)

	var wp_dist := 0
	if wp_active:
		var d2d := Vector2(wp_pos.x - active_pos.x, wp_pos.z - active_pos.z).length()
		wp_dist = int(round(d2d))
		if d2d < 18.0:
			hud.show_toast("وصلت إلى الوجهة: %s!" % wp_label)
			wp_active = false
			world.set_waypoint_pos(Vector3.ZERO, false)

	_loc_timer += delta
	if _loc_timer >= 0.35:
		_loc_timer = 0.0
		_cached_loc = world.find_current_location(active_pos.x, active_pos.z)

	hud.update_telemetry(vehicle, _cached_loc, wp_active, wp_label, wp_dist, traffic.cars, wp_pos, delta, active_pos, player.rotation.y if started and not in_vehicle else vehicle.rotation.y, started and not in_vehicle)

func _update_camera(delta: float) -> void:
	if started and not in_vehicle and player != null:
		var ppos := player.global_position
		var yaw := _foot_camera_yaw
		var forward := Vector3(sin(yaw), 0.0, cos(yaw))
		var desired := ppos - forward * 5.6 + Vector3(0.0, 2.8, 0.0)
		cam.global_position = cam.global_position.lerp(desired, clampf(delta * 7.0, 0.0, 1.0))
		cam.fov = lerpf(cam.fov, 62.0, clampf(delta * 4.0, 0.0, 1.0))
		cam.look_at(ppos + Vector3(0.0, 1.25, 0.0), Vector3.UP)
		return

	var vpos := vehicle.global_position
	if not started:
		var t := Time.get_ticks_msec() * 0.00025
		cam.global_position = vpos + Vector3(cos(t) * 12.0, 4.5, sin(t) * 12.0)
		cam.look_at(vpos + Vector3(0.0, 1.3, 0.0), Vector3.UP)
		return

	var cm: Dictionary = CAM_MODES[cam_idx]
	var target_fov := 68.0 if bool(cm["hood"]) else (56.0 + clampf(vehicle.speed_kmh * 0.14, 0.0, 18.0) + (5.0 if vehicle.is_boosting else 0.0))
	cam.fov = lerpf(cam.fov, target_fov, clampf(delta * 5.5, 0.0, 1.0))

	if bool(cm["hood"]):
		var fwd := vehicle.global_transform.basis.z
		var up := vehicle.global_transform.basis.y
		cam.global_position = vpos + fwd * 0.55 + up * float(cm["height"])
		cam.look_at(vpos + fwd * float(cm["look"]) + up * 1.4, Vector3.UP)
	else:
		var vrot := vehicle.rotation.y
		var diff := wrapf(vrot - _cam_yaw_lag, -PI, PI)
		_cam_yaw_lag += diff * clampf(delta * 5.2, 0.0, 1.0)
		var fx := sin(_cam_yaw_lag)
		var fz := cos(_cam_yaw_lag)
		var pull := clampf(vehicle.speed_kmh * 0.02, 0.0, 2.5) + (1.2 if vehicle.is_boosting else 0.0)
		var desired := Vector3(
			vpos.x - fx * (float(cm["dist"]) + pull),
			vpos.y + float(cm["height"]),
			vpos.z - fz * (float(cm["dist"]) + pull)
		)
		cam.global_position = cam.global_position.lerp(desired, clampf(delta * 8.0, 0.0, 1.0))
		var look_target := vpos + Vector3(sin(vrot) * float(cm["look"]), 1.35, cos(vrot) * float(cm["look"]))
		cam.look_at(look_target, Vector3.UP)
