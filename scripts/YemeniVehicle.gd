extends VehicleBody3D
class_name YemeniVehicle

const CATALOG := [
	{
		"id": "shas",
		"name": "شاص تويوتا 4x4",
		"tagline": "عزم جبار وثبات مع نظام تعليق قوي",
		"mass": 1950.0,
		"engine_power": 5400.0,
		"brake_power": 85.0,
		"max_kmh": 155.0,
		"awd": true,
		"wheel_r": 0.47,
		"susp_stiff": 42.0,
		"susp_travel": 0.28,
		"grip": 2.7,
	},
	{
		"id": "habba",
		"name": "حبة وربع 4x4",
		"tagline": "خفة حركة والتفاف سريع في الزحمة",
		"mass": 1680.0,
		"engine_power": 5100.0,
		"brake_power": 82.0,
		"max_kmh": 162.0,
		"awd": true,
		"wheel_r": 0.45,
		"susp_stiff": 46.0,
		"susp_travel": 0.25,
		"grip": 2.85,
	},
	{
		"id": "taxi",
		"name": "تاكسي صنعاء",
		"tagline": "الأسرع في شارع الزبيري والدريفت",
		"mass": 1360.0,
		"engine_power": 4600.0,
		"brake_power": 78.0,
		"max_kmh": 178.0,
		"awd": true,
		"wheel_r": 0.37,
		"susp_stiff": 54.0,
		"susp_travel": 0.20,
		"grip": 2.95,
	},
	{
		"id": "bus",
		"name": "باص خط (دباب)",
		"tagline": "فرزة التحرير — باب اليمن — الزبيري",
		"mass": 1750.0,
		"engine_power": 4200.0,
		"brake_power": 72.0,
		"max_kmh": 128.0,
		"awd": false,
		"wheel_r": 0.38,
		"susp_stiff": 38.0,
		"susp_travel": 0.26,
		"grip": 2.55,
	},
]

var spec: Dictionary = CATALOG[0]
var rear_wheels: Array[VehicleWheel3D] = []
var front_wheels: Array[VehicleWheel3D] = []
var brake_mat: StandardMaterial3D
var reverse_mat: StandardMaterial3D
var headlight_l: SpotLight3D
var headlight_r: SpotLight3D

# Controls fed from Main / GameHUD
var ctrl_throttle: float = 0.0   # 0..1
var ctrl_brake: float = 0.0      # 0..1
var ctrl_steer: float = 0.0      # -1 (right) .. +1 (left)
var ctrl_handbrake: bool = false
var ctrl_boost: bool = false

# Live telemetry
var speed_kmh: float = 0.0
var forward_speed: float = 0.0
var current_gear: int = 0        # -1=R, 0=N, 1..6
var rpm_norm: float = 0.18
var turbo_charge: float = 100.0
var is_drifting: bool = false
var is_boosting: bool = false

func configure_vehicle(idx: int) -> void:
	spec = CATALOG[posmod(idx, CATALOG.size())]
	mass = float(spec["mass"])
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.32, 0.05)
	linear_damp = 0.08
	angular_damp = 0.35

	var phys := PhysicsMaterial.new()
	phys.friction = 0.35
	phys.bounce = 0.05
	physics_material_override = phys

	_build_chassis_and_wheels(str(spec["id"]))

func set_headlight_energy(energy: float) -> void:
	if headlight_l != null:
		headlight_l.light_energy = energy
	if headlight_r != null:
		headlight_r.light_energy = energy

func _physics_process(delta: float) -> void:
	var fwd := global_transform.basis.z
	forward_speed = linear_velocity.dot(fwd)
	speed_kmh = linear_velocity.length() * 3.6
	var speed_frac := clampf(speed_kmh / float(spec["max_kmh"]), 0.0, 1.2)

	# Smooth speed-sensitive real steering (wider angle at low speed, steady at highway speed)
	var max_steer_rad := lerpf(deg_to_rad(34.0), deg_to_rad(13.0), clampf(speed_kmh / 120.0, 0.0, 1.0))
	var target_steer := ctrl_steer * max_steer_rad
	steering = move_toward(steering, target_steer, delta * 3.2)

	# Turbo boost logic
	is_boosting = ctrl_boost and ctrl_throttle > 0.2 and turbo_charge > 2.0
	if is_boosting:
		turbo_charge = maxf(0.0, turbo_charge - 28.0 * delta)
	else:
		turbo_charge = minf(100.0, turbo_charge + 14.0 * delta)

	# Engine force & brake / reverse logic
	var max_power := float(spec["engine_power"]) * (1.42 if is_boosting else 1.0)
	var max_spd_ms := float(spec["max_kmh"]) / 3.6 * (1.22 if is_boosting else 1.0)

	var eng := 0.0
	var brk := 0.0

	if ctrl_throttle > 0.05:
		if forward_speed < -1.0:
			brk = float(spec["brake_power"])
		elif forward_speed < max_spd_ms:
			var torque_curve := lerpf(1.25, 0.55, clampf(speed_frac, 0.0, 1.0))
			eng = ctrl_throttle * max_power * torque_curve
	elif ctrl_brake > 0.05:
		if forward_speed > 1.2:
			brk = ctrl_brake * float(spec["brake_power"])
		elif forward_speed > -14.0:
			eng = -ctrl_brake * max_power * 0.52
	else:
		# Natural gentle engine braking
		brk = 1.6

	# Handbrake drift: dramatically reduces rear wheel traction slip for real controlled drifting!
	var base_grip := float(spec["grip"])
	if ctrl_handbrake and speed_kmh > 16.0:
		brk = maxf(brk, 18.0)
		is_drifting = true
		for rw in rear_wheels:
			rw.wheel_friction_slip = 0.58
	else:
		is_drifting = false
		for rw in rear_wheels:
			rw.wheel_friction_slip = base_grip

	engine_force = eng
	brake = brk

	# Keep within playable Sana'a basin
	if absf(global_position.x) > 840.0 or absf(global_position.z) > 640.0:
		global_position.x = clampf(global_position.x, -835.0, 835.0)
		global_position.z = clampf(global_position.z, -635.0, 635.0)
		linear_velocity *= -0.25

	# Auto upright safeguard if a wild crash tips the vehicle
	if global_transform.basis.y.y < 0.25 and linear_velocity.length() < 2.0:
		global_position.y += 1.2
		rotation.x = 0.0
		rotation.z = 0.0

	# 6-speed gearbox & RPM telemetry
	if forward_speed < -0.6:
		current_gear = -1
		rpm_norm = clampf(0.25 + (speed_kmh / 45.0) * 0.7, 0.2, 1.0)
	elif speed_kmh < 2.5:
		current_gear = 0
		rpm_norm = 0.16 + ctrl_throttle * 0.35
	else:
		var thresholds: Array[float] = [0.0, 26.0, 52.0, 82.0, 114.0, 146.0, 220.0]
		var g: int = 1
		while g < 6 and speed_kmh > thresholds[g]:
			g += 1
		current_gear = g
		var frac: float = (speed_kmh - thresholds[g - 1]) / maxf(1.0, thresholds[g] - thresholds[g - 1])
		rpm_norm = clampf(0.32 + frac * 0.64 + (0.12 if is_boosting else 0.0), 0.2, 1.0)

	# Update brake & reverse lights
	if brake_mat != null:
		brake_mat.emission_energy_multiplier = 3.2 if (ctrl_brake > 0.1 or ctrl_handbrake) else 0.45
	if reverse_mat != null:
		reverse_mat.emission_energy_multiplier = 2.8 if forward_speed < -0.4 else 0.05

func _make_mat(col: Color, rough: float = 0.28, metal: float = 0.25) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_x: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation.x = rot_x
	parent.add_child(mi)
	return mi

func _build_chassis_and_wheels(vid: String) -> void:
	# Main Physics Collision Box (slightly elevated for realistic ground clearance)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	if vid == "shas":
		box.size = Vector3(1.9, 1.15, 5.05)
		col.position = Vector3(0.0, 1.05, 0.0)
	elif vid == "bus":
		box.size = Vector3(1.86, 1.55, 4.38)
		col.position = Vector3(0.0, 1.22, 0.0)
	else:
		box.size = Vector3(1.84, 1.08, 4.35)
		col.position = Vector3(0.0, 0.98, 0.0)
	col.shape = box
	add_child(col)

	var body := Node3D.new()
	body.name = "BodyVisual"
	add_child(body)

	var mat_black := _make_mat(Color(0.11, 0.12, 0.14), 0.65, 0.2)
	var mat_chrome := _make_mat(Color(0.92, 0.94, 0.97), 0.15, 0.92)
	var mat_glass := _make_mat(Color(0.08, 0.14, 0.22), 0.08, 0.88)
	var mat_head := _make_mat(Color(1.0, 0.99, 0.92), 0.1, 0.1)
	mat_head.emission_enabled = true
	mat_head.emission = Color(1.0, 0.95, 0.78)
	mat_head.emission_energy_multiplier = 1.6

	brake_mat = _make_mat(Color(0.65, 0.08, 0.08), 0.2, 0.1)
	brake_mat.emission_enabled = true
	brake_mat.emission = Color(1.0, 0.12, 0.12)
	brake_mat.emission_energy_multiplier = 0.45

	reverse_mat = _make_mat(Color(0.9, 0.9, 0.9), 0.2, 0.1)
	reverse_mat.emission_enabled = true
	reverse_mat.emission = Color(1.0, 1.0, 1.0)
	reverse_mat.emission_energy_multiplier = 0.05

	var wheel_coords: Array = []

	if vid == "shas":
		var sand := _make_mat(Color(0.85, 0.76, 0.60), 0.25, 0.26)
		var stripe := _make_mat(Color(0.60, 0.22, 0.08), 0.35, 0.1)
		var gold := _make_mat(Color(0.95, 0.62, 0.08), 0.3, 0.2)

		_add_box(body, Vector3(1.74, 0.24, 4.85), Vector3(0, 0.56, 0), mat_black)
		_add_box(body, Vector3(1.88, 0.58, 1.58), Vector3(0, 0.98, 1.62), sand)
		_add_box(body, Vector3(1.24, 0.12, 1.48), Vector3(0, 1.28, 1.58), sand)
		_add_box(body, Vector3(1.90, 0.62, 1.38), Vector3(0, 0.98, 0.32), sand)
		_add_box(body, Vector3(1.78, 0.72, 1.22), Vector3(0, 1.58, 0.26), mat_black)
		_add_box(body, Vector3(1.82, 0.12, 1.36), Vector3(0, 1.98, 0.24), sand)
		# Sloped windshield + windows
		_add_box(body, Vector3(1.72, 0.68, 0.08), Vector3(0, 1.62, 0.96), mat_glass, -0.34)
		_add_box(body, Vector3(1.64, 0.54, 0.08), Vector3(0, 1.62, -0.38), mat_glass)
		_add_box(body, Vector3(1.82, 0.54, 0.96), Vector3(0, 1.62, 0.26), mat_glass)
		_add_box(body, Vector3(1.93, 0.10, 4.42), Vector3(0, 1.09, -0.05), stripe)
		_add_box(body, Vector3(1.93, 0.04, 4.42), Vector3(0, 1.02, -0.05), gold)
		# Cargo flatbed
		_add_box(body, Vector3(1.88, 0.14, 2.28), Vector3(0, 0.79, -1.44), mat_black)
		_add_box(body, Vector3(0.13, 0.58, 2.28), Vector3(-0.89, 1.08, -1.44), sand)
		_add_box(body, Vector3(0.13, 0.58, 2.28), Vector3(0.89, 1.08, -1.44), sand)
		_add_box(body, Vector3(1.88, 0.58, 0.13), Vector3(0, 1.08, -2.51), sand)
		# Rollbar + snorkel
		_add_box(body, Vector3(1.72, 0.08, 0.08), Vector3(0, 1.98, -0.45), mat_black)
		_add_box(body, Vector3(0.08, 0.72, 0.08), Vector3(-0.82, 1.64, -0.45), mat_black)
		_add_box(body, Vector3(0.08, 0.72, 0.08), Vector3(0.82, 1.64, -0.45), mat_black)
		_add_box(body, Vector3(0.11, 0.98, 0.11), Vector3(-0.97, 1.56, 0.92), mat_black)
		# Bullbar + grille + lights
		_add_box(body, Vector3(1.98, 0.28, 0.24), Vector3(0, 0.70, 2.50), mat_black)
		_add_box(body, Vector3(1.20, 0.34, 0.08), Vector3(0, 1.02, 2.42), mat_chrome)
		_add_box(body, Vector3(1.98, 0.22, 0.20), Vector3(0, 0.64, -2.60), mat_chrome)
		_add_box(body, Vector3(0.34, 0.22, 0.10), Vector3(-0.68, 1.04, 2.43), mat_head)
		_add_box(body, Vector3(0.34, 0.22, 0.10), Vector3(0.68, 1.04, 2.43), mat_head)
		_add_box(body, Vector3(0.24, 0.26, 0.08), Vector3(-0.78, 1.04, -2.58), brake_mat)
		_add_box(body, Vector3(0.24, 0.26, 0.08), Vector3(0.78, 1.04, -2.58), brake_mat)
		_add_box(body, Vector3(0.18, 0.12, 0.08), Vector3(-0.78, 0.84, -2.58), reverse_mat)
		_add_box(body, Vector3(0.18, 0.12, 0.08), Vector3(0.78, 0.84, -2.58), reverse_mat)

		wheel_coords = [
			[Vector3(-0.96, 0.56, 1.56), true],
			[Vector3(0.96, 0.56, 1.56), true],
			[Vector3(-0.96, 0.56, -1.48), false],
			[Vector3(0.96, 0.56, -1.48), false],
		]
	elif vid == "habba":
		var white := _make_mat(Color(0.96, 0.95, 0.92), 0.20, 0.25)
		var red_st := _make_mat(Color(0.86, 0.15, 0.15), 0.3, 0.15)
		var gold_st := _make_mat(Color(0.96, 0.62, 0.08), 0.3, 0.2)

		_add_box(body, Vector3(1.76, 0.24, 4.10), Vector3(0, 0.52, 0), mat_black)
		_add_box(body, Vector3(1.84, 0.64, 1.38), Vector3(0, 0.96, 1.32), white)
		_add_box(body, Vector3(1.86, 0.66, 2.66), Vector3(0, 0.96, -0.62), white)
		_add_box(body, Vector3(1.78, 0.82, 2.44), Vector3(0, 1.64, -0.58), white)
		_add_box(body, Vector3(1.68, 0.64, 0.08), Vector3(0, 1.66, 0.68), mat_glass, -0.28)
		_add_box(body, Vector3(1.62, 0.54, 0.08), Vector3(0, 1.66, -1.82), mat_glass)
		_add_box(body, Vector3(1.81, 0.54, 2.12), Vector3(0, 1.66, -0.58), mat_glass)
		_add_box(body, Vector3(1.89, 0.10, 3.70), Vector3(0, 1.10, -0.02), red_st)
		_add_box(body, Vector3(1.89, 0.06, 3.70), Vector3(0, 1.00, -0.02), gold_st)
		_add_box(body, Vector3(1.56, 0.07, 1.90), Vector3(0, 2.10, -0.58), mat_black)
		_add_box(body, Vector3(1.94, 0.26, 0.22), Vector3(0, 0.66, 2.08), mat_black)
		_add_box(body, Vector3(1.20, 0.34, 0.08), Vector3(0, 1.00, 2.02), mat_chrome)
		_add_box(body, Vector3(0.34, 0.22, 0.10), Vector3(-0.66, 1.02, 2.02), mat_head)
		_add_box(body, Vector3(0.34, 0.22, 0.10), Vector3(0.66, 1.02, 2.02), mat_head)
		_add_box(body, Vector3(0.24, 0.30, 0.08), Vector3(-0.78, 1.04, -1.96), brake_mat)
		_add_box(body, Vector3(0.24, 0.30, 0.08), Vector3(0.78, 1.04, -1.96), brake_mat)

		wheel_coords = [
			[Vector3(-0.93, 0.54, 1.24), true],
			[Vector3(0.93, 0.54, 1.24), true],
			[Vector3(-0.93, 0.54, -1.24), false],
			[Vector3(0.93, 0.54, -1.24), false],
		]
	elif vid == "bus":
		var white := _make_mat(Color(0.97, 0.98, 0.99), 0.24, 0.2)
		var amber := _make_mat(Color(0.96, 0.62, 0.07), 0.3, 0.15)
		var red_s := _make_mat(Color(0.86, 0.15, 0.15), 0.35, 0.1)

		_add_box(body, Vector3(1.76, 0.22, 4.35), Vector3(0, 0.44, 0), mat_black)
		_add_box(body, Vector3(1.84, 0.84, 4.32), Vector3(0, 0.94, 0), white)
		_add_box(body, Vector3(1.88, 0.24, 4.35), Vector3(0, 0.98, 0), amber)
		_add_box(body, Vector3(1.88, 0.07, 4.35), Vector3(0, 0.82, 0), red_s)
		_add_box(body, Vector3(1.78, 0.86, 4.14), Vector3(0, 1.75, -0.05), white)
		_add_box(body, Vector3(1.66, 0.64, 0.10), Vector3(0, 1.74, 2.06), mat_glass, -0.18)
		_add_box(body, Vector3(1.62, 0.56, 0.10), Vector3(0, 1.75, -2.12), mat_glass)
		_add_box(body, Vector3(1.82, 0.58, 3.45), Vector3(0, 1.75, -0.05), mat_glass)
		_add_box(body, Vector3(1.54, 0.10, 2.80), Vector3(0, 2.24, -0.20), mat_chrome)
		_add_box(body, Vector3(0.34, 0.22, 0.10), Vector3(-0.66, 0.98, 2.18), mat_head)
		_add_box(body, Vector3(0.34, 0.22, 0.10), Vector3(0.66, 0.98, 2.18), mat_head)
		_add_box(body, Vector3(0.24, 0.38, 0.10), Vector3(-0.78, 1.00, -2.18), brake_mat)
		_add_box(body, Vector3(0.24, 0.38, 0.10), Vector3(0.78, 1.00, -2.18), brake_mat)

		wheel_coords = [
			[Vector3(-0.90, 0.48, 1.32), true],
			[Vector3(0.90, 0.48, 1.32), true],
			[Vector3(-0.90, 0.48, -1.28), false],
			[Vector3(0.90, 0.48, -1.28), false],
		]
	else:
		# تاكسي صنعاء
		var white := _make_mat(Color(0.97, 0.98, 0.99), 0.18, 0.32)
		var yellow := _make_mat(Color(0.98, 0.80, 0.09), 0.22, 0.28)
		var sign_mat := _make_mat(Color(1.0, 0.94, 0.54), 0.2, 0.1)
		sign_mat.emission_enabled = true
		sign_mat.emission = Color(0.96, 0.62, 0.05)
		sign_mat.emission_energy_multiplier = 1.6

		_add_box(body, Vector3(1.82, 0.52, 4.38), Vector3(0, 0.68, 0), white)
		_add_box(body, Vector3(1.84, 0.54, 1.20), Vector3(0, 0.69, 1.56), yellow)
		_add_box(body, Vector3(1.84, 0.54, 1.04), Vector3(0, 0.69, -1.65), yellow)
		_add_box(body, Vector3(1.86, 0.09, 4.20), Vector3(0, 0.73, 0), yellow)
		_add_box(body, Vector3(1.62, 0.56, 1.72), Vector3(0, 1.22, -0.14), white)
		_add_box(body, Vector3(1.54, 0.56, 0.08), Vector3(0, 1.20, 0.84), mat_glass, -0.52)
		_add_box(body, Vector3(1.54, 0.56, 0.08), Vector3(0, 1.20, -1.10), mat_glass, 0.54)
		_add_box(body, Vector3(1.66, 0.44, 1.50), Vector3(0, 1.23, -0.14), mat_glass)
		_add_box(body, Vector3(0.58, 0.18, 0.24), Vector3(0, 1.60, 0.02), sign_mat)
		_add_box(body, Vector3(1.86, 0.20, 0.18), Vector3(0, 0.48, 2.22), mat_black)
		_add_box(body, Vector3(1.86, 0.20, 0.18), Vector3(0, 0.48, -2.22), mat_black)
		_add_box(body, Vector3(0.38, 0.18, 0.10), Vector3(-0.66, 0.77, 2.18), mat_head)
		_add_box(body, Vector3(0.38, 0.18, 0.10), Vector3(0.66, 0.77, 2.18), mat_head)
		_add_box(body, Vector3(0.42, 0.18, 0.10), Vector3(-0.64, 0.79, -2.18), brake_mat)
		_add_box(body, Vector3(0.42, 0.18, 0.10), Vector3(0.64, 0.79, -2.18), brake_mat)
		_add_box(body, Vector3(0.20, 0.12, 0.10), Vector3(-0.34, 0.79, -2.18), reverse_mat)
		_add_box(body, Vector3(0.20, 0.12, 0.10), Vector3(0.34, 0.79, -2.18), reverse_mat)

		wheel_coords = [
			[Vector3(-0.88, 0.46, 1.32), true],
			[Vector3(0.88, 0.46, 1.32), true],
			[Vector3(-0.88, 0.46, -1.28), false],
			[Vector3(0.88, 0.46, -1.28), false],
		]

	# Mount 4 real Godot VehicleWheel3D suspension wheels!
	var tire_mat := _make_mat(Color(0.09, 0.10, 0.11), 0.88, 0.08)
	var rim_mat := _make_mat(Color(0.86, 0.88, 0.92), 0.20, 0.88)
	var wr := float(spec["wheel_r"])

	for item in wheel_coords:
		var wpos: Vector3 = item[0]
		var is_front: bool = item[1]
		var wh := VehicleWheel3D.new()
		wh.position = wpos
		wh.wheel_radius = wr
		wh.wheel_rest_length = 0.22
		wh.suspension_travel = float(spec["susp_travel"])
		wh.suspension_stiffness = float(spec["susp_stiff"])
		wh.damping_compression = 2.6
		wh.damping_relaxation = 3.2
		wh.wheel_friction_slip = float(spec["grip"])
		wh.wheel_roll_influence = 0.18
		wh.use_as_steering = is_front
		wh.use_as_traction = true if bool(spec["awd"]) else (not is_front)

		var tire := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = wr
		tc.bottom_radius = wr
		tc.height = 0.30
		tc.radial_segments = 16
		tc.material = tire_mat
		tire.mesh = tc
		tire.rotation.z = PI * 0.5
		wh.add_child(tire)

		var rim := MeshInstance3D.new()
		var rc := CylinderMesh.new()
		rc.top_radius = wr * 0.58
		rc.bottom_radius = wr * 0.58
		rc.height = 0.32
		rc.radial_segments = 12
		rc.material = rim_mat
		rim.mesh = rc
		rim.rotation.z = PI * 0.5
		wh.add_child(rim)

		add_child(wh)
		if is_front:
			front_wheels.append(wh)
		else:
			rear_wheels.append(wh)

	# Forward 3D Headlight beams (SpotLight3D points along -Z locally, so rotate 180° around Y to shine along +Z!)
	headlight_l = SpotLight3D.new()
	headlight_l.light_color = Color(1.0, 0.95, 0.82)
	headlight_l.light_energy = 0.0
	headlight_l.spot_range = 52.0
	headlight_l.spot_angle = 36.0
	headlight_l.position = Vector3(-0.66, 1.02, 2.35)
	headlight_l.rotation_degrees = Vector3(-6.0, 180.0, 0.0)
	add_child(headlight_l)

	headlight_r = SpotLight3D.new()
	headlight_r.light_color = Color(1.0, 0.95, 0.82)
	headlight_r.light_energy = 0.0
	headlight_r.spot_range = 52.0
	headlight_r.spot_angle = 36.0
	headlight_r.position = Vector3(0.66, 1.02, 2.35)
	headlight_r.rotation_degrees = Vector3(-6.0, 180.0, 0.0)
	add_child(headlight_r)
