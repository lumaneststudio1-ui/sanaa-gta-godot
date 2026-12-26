extends VehicleBody3D
class_name YemeniVehicle

# Calibrated to Godot 4's VehicleBody3D suspension physics sweet spot:
# Snappy real acceleration, true visible 4-wheel suspension bounce over speed bumps,
# zero chassis scraping, and smooth counter-steerable handbrake drifting!
const CATALOG := [
	{
		"id": "shas",
		"name": "شاص 4x4",
		"tagline": "عزم جبار وثبات مع نظام تعليق قوي",
		"mass": 1600.0,
		"engine_power": 820.0,
		"brake_power": 48.0,
		"max_kmh": 160.0,
		"drive": "all",
		"wheel_r": 0.47,
		"susp_stiff": 44.0,
		"susp_travel": 0.30,
		"grip": 1.45,
	},
	{
		"id": "habba",
		"name": "حبة وربع 4x4",
		"tagline": "خفة حركة والتفاف سريع في الزحمة",
		"mass": 1450.0,
		"engine_power": 760.0,
		"brake_power": 44.0,
		"max_kmh": 168.0,
		"drive": "all",
		"wheel_r": 0.45,
		"susp_stiff": 48.0,
		"susp_travel": 0.27,
		"grip": 1.55,
	},
	{
		"id": "taxi",
		"name": "تاكسي صنعاء",
		"tagline": "الأسرع في شارع الزبيري والدريفت",
		"mass": 1320.0,
		"engine_power": 720.0,
		"brake_power": 42.0,
		"max_kmh": 185.0,
		"drive": "front",
		"wheel_r": 0.37,
		"susp_stiff": 52.0,
		"susp_travel": 0.22,
		"grip": 1.6,
	},
	{
		"id": "bus",
		"name": "باص خط (دباب)",
		"tagline": "فرزة التحرير — باب اليمن — الزبيري",
		"mass": 2250.0,
		"engine_power": 1080.0,
		"brake_power": 62.0,
		"max_kmh": 135.0,
		"drive": "rear",
		"wheel_r": 0.38,
		"susp_stiff": 40.0,
		"susp_travel": 0.26,
		"grip": 1.28,
	},
]

var spec: Dictionary = CATALOG[0]
var rear_wheels: Array[VehicleWheel3D] = []
var front_wheels: Array[VehicleWheel3D] = []
var brake_mat: StandardMaterial3D
var reverse_mat: StandardMaterial3D
var headlight_l: SpotLight3D
var headlight_r: SpotLight3D

var ctrl_throttle: float = 0.0
var ctrl_brake: float = 0.0
var ctrl_steer: float = 0.0
var ctrl_handbrake: bool = false
var ctrl_boost: bool = false

var speed_kmh: float = 0.0
var forward_speed: float = 0.0
var current_gear: int = 0
var rpm_norm: float = 0.18
var turbo_charge: float = 100.0
var is_drifting: bool = false
var is_boosting: bool = false
var use_imported_visual_model: bool = true

func configure_vehicle(idx: int) -> void:
	spec = CATALOG[posmod(idx, CATALOG.size())]
	mass = float(spec["mass"])
	# World and building bodies remain on layer 1; AI traffic uses layer 2.
	collision_mask = collision_mask | 2
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.45, 0.05)
	linear_damp = 0.04
	angular_damp = 0.25

	var phys := PhysicsMaterial.new()
	phys.friction = 1.0
	phys.bounce = 0.02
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
	var max_kmh := float(spec["max_kmh"])
	var speed_frac := clampf(speed_kmh / max_kmh, 0.0, 1.25)

	# Crisp, realistic speed-sensitive steering (turns effortlessly in town, rock-steady at 140+ km/h!)
	var max_steer_rad := lerpf(deg_to_rad(36.0), deg_to_rad(13.0), clampf(speed_kmh / 125.0, 0.0, 1.0))
	var target_steer := ctrl_steer * max_steer_rad
	steering = move_toward(steering, target_steer, delta * 5.2)

	# Turbo boost
	is_boosting = ctrl_boost and ctrl_throttle > 0.2 and turbo_charge > 2.0
	if is_boosting:
		turbo_charge = maxf(0.0, turbo_charge - 26.0 * delta)
	else:
		turbo_charge = minf(100.0, turbo_charge + 16.0 * delta)

	var max_power := float(spec["engine_power"]) * (1.48 if is_boosting else 1.0)
	var max_spd_ms := (max_kmh / 3.6) * (1.22 if is_boosting else 1.0)

	var eng := 0.0
	var brk := 0.0

	if ctrl_throttle > 0.05:
		if forward_speed < -0.8:
			brk = float(spec["brake_power"])
		elif forward_speed < max_spd_ms:
			# Punchy low-end launch torque tapering smoothly toward top speed
			var torque_curve := lerpf(1.42, 0.58, clampf(speed_frac, 0.0, 1.0))
			eng = ctrl_throttle * max_power * torque_curve
	elif ctrl_brake > 0.05:
		if forward_speed > 1.0:
			brk = ctrl_brake * float(spec["brake_power"])
		elif forward_speed > -14.0:
			eng = -ctrl_brake * max_power * 0.58
	else:
		# Hold rock-solid at standstill; smooth coasting at speed
		brk = 42.0 if speed_kmh < 2.2 else 0.65

	# Real Handbrake Drift: lowers rear tire lateral grip & lets you hold sweeping drifts!
	var base_grip := float(spec["grip"])
	if ctrl_handbrake and speed_kmh > 14.0:
		brk = maxf(brk, 22.0)
		is_drifting = true
		for rw in rear_wheels:
			rw.wheel_friction_slip = 0.72
	else:
		is_drifting = false
		for rw in rear_wheels:
			rw.wheel_friction_slip = base_grip

	# The physics smoke test verifies this chassis/wheel setup advances along local +Z
	# with positive engine force, matching the visible front of the Sana'a vehicle models.
	engine_force = eng
	brake = brk

	# Keep within playable Sana'a basin
	if absf(global_position.x) > 840.0 or absf(global_position.z) > 640.0:
		global_position.x = clampf(global_position.x, -835.0, 835.0)
		global_position.z = clampf(global_position.z, -635.0, 635.0)
		linear_velocity *= -0.25

	# Auto upright safeguard
	if global_transform.basis.y.y < 0.30 and linear_velocity.length() < 2.5:
		global_position.y += 1.2
		rotation.x = 0.0
		rotation.z = 0.0

	# 6-speed automatic gearbox telemetry
	if forward_speed < -0.6:
		current_gear = -1
		rpm_norm = clampf(0.25 + (speed_kmh / 45.0) * 0.7, 0.2, 1.0)
	elif speed_kmh < 2.5:
		current_gear = 0
		rpm_norm = 0.16 + ctrl_throttle * 0.35
	else:
		var thresholds: Array[float] = [0.0, 26.0, 52.0, 84.0, 118.0, 152.0, 230.0]
		var g: int = 1
		while g < 6 and speed_kmh > thresholds[g]:
			g += 1
		current_gear = g
		var frac: float = (speed_kmh - thresholds[g - 1]) / maxf(1.0, thresholds[g] - thresholds[g - 1])
		rpm_norm = clampf(0.32 + frac * 0.64 + (0.14 if is_boosting else 0.0), 0.2, 1.0)

	if brake_mat != null:
		brake_mat.emission_energy_multiplier = 3.2 if (ctrl_brake > 0.1 or ctrl_handbrake) else 0.45
	if reverse_mat != null:
		reverse_mat.emission_energy_multiplier = 2.8 if forward_speed < -0.4 else 0.05


func _add_vehicle_exterior_details(
	body: Node3D,
	vid: String,
	mat_black: Material,
	mat_chrome: Material,
	mat_head: Material,
	mat_brake: Material,
	mat_reverse: Material
) -> void:
	var front_z := 2.48 if vid == "shas" else (2.18 if vid == "bus" else (2.12 if vid == "habba" else 2.20))
	var rear_z := -2.62 if vid == "shas" else (-2.20 if vid == "bus" else -2.12)
	var body_width := 1.84 if vid != "taxi" else 1.82

	# Raised front/rear bumpers, grille bars and plate recesses make the silhouettes
	# read as road vehicles rather than unadorned primitive boxes.
	_add_box(body, Vector3(body_width + 0.10, 0.20, 0.16), Vector3(0.0, 0.70, front_z), mat_black)
	_add_box(body, Vector3(body_width + 0.10, 0.18, 0.16), Vector3(0.0, 0.68, rear_z), mat_black)
	_add_box(body, Vector3(0.78, 0.28, 0.055), Vector3(0.0, 0.91, front_z + 0.075), mat_black)
	for bar in range(4):
		_add_box(body, Vector3(0.72, 0.025, 0.025), Vector3(0.0, 0.82 + float(bar) * 0.06, front_z + 0.11), mat_chrome)

	var plate_mat := _make_mat(Color(0.92, 0.94, 0.92), 0.35, 0.12)
	_add_box(body, Vector3(0.48, 0.14, 0.025), Vector3(0.0, 0.88, front_z + 0.12), plate_mat)
	_add_box(body, Vector3(0.48, 0.14, 0.025), Vector3(0.0, 0.86, rear_z - 0.09), plate_mat)
	for side in [-1.0, 1.0]:
		_add_box(body, Vector3(0.28, 0.16, 0.035), Vector3(side * (body_width * 0.36), 1.07, front_z + 0.12), mat_head)
		_add_box(body, Vector3(0.25, 0.18, 0.035), Vector3(side * (body_width * 0.39), 1.04, rear_z - 0.10), mat_brake)
		_add_box(body, Vector3(0.12, 0.12, 0.025), Vector3(side * (body_width * 0.39), 0.88, rear_z - 0.10), mat_reverse)

	# Mirrors, handles and side trim are repeated on both sides.
	for side in [-1.0, 1.0]:
		var mirror := _add_box(body, Vector3(0.16, 0.12, 0.22), Vector3(side * (body_width * 0.54), 1.43, 0.82), mat_black)
		mirror.rotation.z = side * -0.12
		_add_box(body, Vector3(0.06, 0.05, 0.18), Vector3(side * (body_width * 0.51), 1.12, 0.28), mat_chrome)
		_add_box(body, Vector3(0.06, 0.05, 0.18), Vector3(side * (body_width * 0.51), 1.12, -0.55), mat_chrome)
		_add_box(body, Vector3(0.035, 0.08, 0.16), Vector3(side * (body_width * 0.51), 0.78, 1.15), mat_black)

	# Round wheel hubs and visible lug hardware.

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
	# High-clearance CollisionBox (bottom at y >= 0.65m so wheels ALWAYS carry 100% of weight!)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	if vid == "shas":
		box.size = Vector3(1.86, 0.95, 4.95)
		col.position = Vector3(0.0, 1.18, 0.0)
	elif vid == "bus":
		box.size = Vector3(1.82, 1.35, 4.30)
		col.position = Vector3(0.0, 1.35, 0.0)
	else:
		box.size = Vector3(1.80, 0.88, 4.25)
		col.position = Vector3(0.0, 1.10, 0.0)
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

		_add_box(body, Vector3(1.74, 0.24, 4.85), Vector3(0, 0.62, 0), mat_black)
		_add_box(body, Vector3(1.88, 0.58, 1.58), Vector3(0, 1.02, 1.62), sand)
		_add_box(body, Vector3(1.24, 0.12, 1.48), Vector3(0, 1.32, 1.58), sand)
		_add_box(body, Vector3(1.90, 0.62, 1.38), Vector3(0, 1.02, 0.32), sand)
		_add_box(body, Vector3(1.78, 0.72, 1.22), Vector3(0, 1.62, 0.26), mat_black)
		_add_box(body, Vector3(1.82, 0.12, 1.36), Vector3(0, 2.02, 0.24), sand)
		_add_box(body, Vector3(1.72, 0.68, 0.08), Vector3(0, 1.66, 0.96), mat_glass, -0.34)
		_add_box(body, Vector3(1.64, 0.54, 0.08), Vector3(0, 1.66, -0.38), mat_glass)
		_add_box(body, Vector3(1.82, 0.54, 0.96), Vector3(0, 1.66, 0.26), mat_glass)
		_add_box(body, Vector3(1.93, 0.10, 4.42), Vector3(0, 1.13, -0.05), stripe)
		_add_box(body, Vector3(1.93, 0.04, 4.42), Vector3(0, 1.06, -0.05), gold)
		_add_box(body, Vector3(1.88, 0.14, 2.28), Vector3(0, 0.83, -1.44), mat_black)
		_add_box(body, Vector3(0.13, 0.58, 2.28), Vector3(-0.89, 1.12, -1.44), sand)
		_add_box(body, Vector3(0.13, 0.58, 2.28), Vector3(0.89, 1.12, -1.44), sand)
		_add_box(body, Vector3(1.88, 0.58, 0.13), Vector3(0, 1.12, -2.51), sand)
		_add_box(body, Vector3(1.72, 0.08, 0.08), Vector3(0, 2.02, -0.45), mat_black)
		_add_box(body, Vector3(0.08, 0.72, 0.08), Vector3(-0.82, 1.68, -0.45), mat_black)
		_add_box(body, Vector3(0.08, 0.72, 0.08), Vector3(0.82, 1.68, -0.45), mat_black)
		_add_box(body, Vector3(0.11, 0.98, 0.11), Vector3(-0.97, 1.60, 0.92), mat_black)
		_add_box(body, Vector3(1.98, 0.28, 0.24), Vector3(0, 0.74, 2.50), mat_black)
		_add_box(body, Vector3(1.20, 0.34, 0.08), Vector3(0, 1.06, 2.42), mat_chrome)
		_add_box(body, Vector3(1.98, 0.22, 0.20), Vector3(0, 0.68, -2.60), mat_chrome)
		_add_box(body, Vector3(0.34, 0.22, 0.10), Vector3(-0.68, 1.08, 2.43), mat_head)
		_add_box(body, Vector3(0.34, 0.22, 0.10), Vector3(0.68, 1.08, 2.43), mat_head)
		_add_box(body, Vector3(0.24, 0.26, 0.08), Vector3(-0.78, 1.08, -2.58), brake_mat)
		_add_box(body, Vector3(0.24, 0.26, 0.08), Vector3(0.78, 1.08, -2.58), brake_mat)
		_add_box(body, Vector3(0.18, 0.12, 0.08), Vector3(-0.78, 0.88, -2.58), reverse_mat)
		_add_box(body, Vector3(0.18, 0.12, 0.08), Vector3(0.78, 0.88, -2.58), reverse_mat)

		wheel_coords = [
			[Vector3(-0.96, 0.60, 1.56), true],
			[Vector3(0.96, 0.60, 1.56), true],
			[Vector3(-0.96, 0.60, -1.48), false],
			[Vector3(0.96, 0.60, -1.48), false],
		]
	elif vid == "habba":
		var white := _make_mat(Color(0.96, 0.95, 0.92), 0.20, 0.25)
		var red_st := _make_mat(Color(0.86, 0.15, 0.15), 0.3, 0.15)
		var gold_st := _make_mat(Color(0.96, 0.62, 0.08), 0.3, 0.2)

		_add_box(body, Vector3(1.76, 0.24, 4.10), Vector3(0, 0.58, 0), mat_black)
		_add_box(body, Vector3(1.84, 0.64, 1.38), Vector3(0, 1.00, 1.32), white)
		_add_box(body, Vector3(1.86, 0.66, 2.66), Vector3(0, 1.00, -0.62), white)
		_add_box(body, Vector3(1.78, 0.82, 2.44), Vector3(0, 1.68, -0.58), white)
		_add_box(body, Vector3(1.68, 0.64, 0.08), Vector3(0, 1.70, 0.68), mat_glass, -0.28)
		_add_box(body, Vector3(1.62, 0.54, 0.08), Vector3(0, 1.70, -1.82), mat_glass)
		_add_box(body, Vector3(1.81, 0.54, 2.12), Vector3(0, 1.70, -0.58), mat_glass)
		_add_box(body, Vector3(1.89, 0.10, 3.70), Vector3(0, 1.14, -0.02), red_st)
		_add_box(body, Vector3(1.89, 0.06, 3.70), Vector3(0, 1.04, -0.02), gold_st)
		_add_box(body, Vector3(1.56, 0.07, 1.90), Vector3(0, 2.14, -0.58), mat_black)
		_add_box(body, Vector3(1.94, 0.26, 0.22), Vector3(0, 0.70, 2.08), mat_black)
		_add_box(body, Vector3(1.20, 0.34, 0.08), Vector3(0, 1.04, 2.02), mat_chrome)
		_add_box(body, Vector3(0.34, 0.22, 0.10), Vector3(-0.66, 1.06, 2.02), mat_head)
		_add_box(body, Vector3(0.34, 0.22, 0.10), Vector3(0.66, 1.06, 2.02), mat_head)
		_add_box(body, Vector3(0.24, 0.30, 0.08), Vector3(-0.78, 1.08, -1.96), brake_mat)
		_add_box(body, Vector3(0.24, 0.30, 0.08), Vector3(0.78, 1.08, -1.96), brake_mat)

		wheel_coords = [
			[Vector3(-0.93, 0.58, 1.24), true],
			[Vector3(0.93, 0.58, 1.24), true],
			[Vector3(-0.93, 0.58, -1.24), false],
			[Vector3(0.93, 0.58, -1.24), false],
		]
	elif vid == "bus":
		var white := _make_mat(Color(0.97, 0.98, 0.99), 0.24, 0.2)
		var amber := _make_mat(Color(0.96, 0.62, 0.07), 0.3, 0.15)
		var red_s := _make_mat(Color(0.86, 0.15, 0.15), 0.35, 0.1)

		_add_box(body, Vector3(1.76, 0.22, 4.35), Vector3(0, 0.52, 0), mat_black)
		_add_box(body, Vector3(1.84, 0.84, 4.32), Vector3(0, 1.00, 0), white)
		_add_box(body, Vector3(1.88, 0.24, 4.35), Vector3(0, 1.04, 0), amber)
		_add_box(body, Vector3(1.88, 0.07, 4.35), Vector3(0, 0.88, 0), red_s)
		_add_box(body, Vector3(1.78, 0.86, 4.14), Vector3(0, 1.81, -0.05), white)
		_add_box(body, Vector3(1.66, 0.64, 0.10), Vector3(0, 1.80, 2.06), mat_glass, -0.18)
		_add_box(body, Vector3(1.62, 0.56, 0.10), Vector3(0, 1.81, -2.12), mat_glass)
		_add_box(body, Vector3(1.82, 0.58, 3.45), Vector3(0, 1.81, -0.05), mat_glass)
		_add_box(body, Vector3(1.54, 0.10, 2.80), Vector3(0, 2.30, -0.20), mat_chrome)
		_add_box(body, Vector3(0.34, 0.22, 0.10), Vector3(-0.66, 1.04, 2.18), mat_head)
		_add_box(body, Vector3(0.34, 0.22, 0.10), Vector3(0.66, 1.04, 2.18), mat_head)
		_add_box(body, Vector3(0.24, 0.38, 0.10), Vector3(-0.78, 1.06, -2.18), brake_mat)
		_add_box(body, Vector3(0.24, 0.38, 0.10), Vector3(0.78, 1.06, -2.18), brake_mat)

		wheel_coords = [
			[Vector3(-0.90, 0.54, 1.32), true],
			[Vector3(0.90, 0.54, 1.32), true],
			[Vector3(-0.90, 0.54, -1.28), false],
			[Vector3(0.90, 0.54, -1.28), false],
		]
	else:
		var white := _make_mat(Color(0.97, 0.98, 0.99), 0.18, 0.32)
		var yellow := _make_mat(Color(0.98, 0.80, 0.09), 0.22, 0.28)
		var sign_mat := _make_mat(Color(1.0, 0.94, 0.54), 0.2, 0.1)
		sign_mat.emission_enabled = true
		sign_mat.emission = Color(0.96, 0.62, 0.05)
		sign_mat.emission_energy_multiplier = 1.6

		_add_box(body, Vector3(1.82, 0.52, 4.38), Vector3(0, 0.74, 0), white)
		_add_box(body, Vector3(1.84, 0.54, 1.20), Vector3(0, 0.75, 1.56), yellow)
		_add_box(body, Vector3(1.84, 0.54, 1.04), Vector3(0, 0.75, -1.65), yellow)
		_add_box(body, Vector3(1.86, 0.09, 4.20), Vector3(0, 0.79, 0), yellow)
		_add_box(body, Vector3(1.62, 0.56, 1.72), Vector3(0, 1.28, -0.14), white)
		_add_box(body, Vector3(1.54, 0.56, 0.08), Vector3(0, 1.26, 0.84), mat_glass, -0.52)
		_add_box(body, Vector3(1.54, 0.56, 0.08), Vector3(0, 1.26, -1.10), mat_glass, 0.54)
		_add_box(body, Vector3(1.66, 0.44, 1.50), Vector3(0, 1.29, -0.14), mat_glass)
		_add_box(body, Vector3(0.58, 0.18, 0.24), Vector3(0, 1.66, 0.02), sign_mat)
		_add_box(body, Vector3(1.86, 0.20, 0.18), Vector3(0, 0.54, 2.22), mat_black)
		_add_box(body, Vector3(1.86, 0.20, 0.18), Vector3(0, 0.54, -2.22), mat_black)
		_add_box(body, Vector3(0.38, 0.18, 0.10), Vector3(-0.66, 0.83, 2.18), mat_head)
		_add_box(body, Vector3(0.38, 0.18, 0.10), Vector3(0.66, 0.83, 2.18), mat_head)
		_add_box(body, Vector3(0.42, 0.18, 0.10), Vector3(-0.64, 0.85, -2.18), brake_mat)
		_add_box(body, Vector3(0.42, 0.18, 0.10), Vector3(0.64, 0.85, -2.18), brake_mat)
		_add_box(body, Vector3(0.20, 0.12, 0.10), Vector3(-0.34, 0.85, -2.18), reverse_mat)
		_add_box(body, Vector3(0.20, 0.12, 0.10), Vector3(0.34, 0.85, -2.18), reverse_mat)

		wheel_coords = [
			[Vector3(-0.88, 0.52, 1.32), true],
			[Vector3(0.88, 0.52, 1.32), true],
			[Vector3(-0.88, 0.52, -1.28), false],
			[Vector3(0.88, 0.52, -1.28), false],
		]

	_add_vehicle_exterior_details(body, vid, mat_black, mat_chrome, mat_head, brake_mat, reverse_mat)

	var tire_mat := _make_mat(Color(0.09, 0.10, 0.11), 0.88, 0.08)
	var rim_mat := _make_mat(Color(0.86, 0.88, 0.92), 0.20, 0.88)
	var wr := float(spec["wheel_r"])

	for item in wheel_coords:
		var wpos: Vector3 = item[0]
		var is_front: bool = item[1]
		var wh := VehicleWheel3D.new()
		wh.position = wpos
		wh.wheel_radius = wr
		wh.wheel_rest_length = 0.24
		wh.suspension_travel = float(spec["susp_travel"])
		wh.suspension_stiffness = float(spec["susp_stiff"])
		wh.suspension_max_force = 8500.0
		wh.damping_compression = 1.9
		wh.damping_relaxation = 2.6
		wh.wheel_friction_slip = float(spec["grip"]) + (0.12 if is_front else 0.0)
		wh.wheel_roll_influence = 0.12
		wh.use_as_steering = is_front
		var drive_type := str(spec.get("drive", "all"))
		wh.use_as_traction = drive_type == "all" or (drive_type == "front" and is_front) or (drive_type == "rear" and not is_front)

		var tire := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = wr
		tc.bottom_radius = wr
		tc.height = 0.30
		tc.radial_segments = 32
		tc.material = tire_mat
		tire.mesh = tc
		tire.rotation.z = PI * 0.5
		wh.add_child(tire)

		var rim := MeshInstance3D.new()
		var rc := CylinderMesh.new()
		rc.top_radius = wr * 0.58
		rc.bottom_radius = wr * 0.58
		rc.height = 0.32
		rc.radial_segments = 20
		rc.material = rim_mat
		rim.mesh = rc
		rim.rotation.z = PI * 0.5
		wh.add_child(rim)

		var hub := MeshInstance3D.new()
		var hub_mesh := CylinderMesh.new()
		hub_mesh.top_radius = wr * 0.20
		hub_mesh.bottom_radius = wr * 0.20
		hub_mesh.height = 0.35
		hub_mesh.radial_segments = 20
		hub_mesh.material = mat_chrome
		hub.mesh = hub_mesh
		hub.rotation.z = PI * 0.5
		wh.add_child(hub)

		add_child(wh)
		if is_front:
			front_wheels.append(wh)
		else:
			rear_wheels.append(wh)

	headlight_l = SpotLight3D.new()
	headlight_l.light_color = Color(1.0, 0.95, 0.82)
	headlight_l.light_energy = 0.0
	headlight_l.spot_range = 52.0
	headlight_l.spot_angle = 36.0
	headlight_l.position = Vector3(-0.66, 1.06, 2.35)
	headlight_l.rotation_degrees = Vector3(-6.0, 180.0, 0.0)
	add_child(headlight_l)

	headlight_r = SpotLight3D.new()
	headlight_r.light_color = Color(1.0, 0.95, 0.82)
	headlight_r.light_energy = 0.0
	headlight_r.spot_range = 52.0
	headlight_r.spot_angle = 36.0
	headlight_r.position = Vector3(0.66, 1.06, 2.35)
	headlight_r.rotation_degrees = Vector3(-6.0, 180.0, 0.0)
	add_child(headlight_r)

	# Replace the placeholder box body with a licensed, real-scale glTF vehicle
	# whenever its model was downloaded by CI. Physics chassis/wheels remain
	# VehicleBody3D + VehicleWheel3D and are independent from the render asset.
	var imported_path := "res://assets/models/sanaa_pickup.glb"
	match vid:
		"habba":
			imported_path = "res://assets/models/sanaa_suv.glb"
		"taxi":
			imported_path = "res://assets/models/sanaa_taxi.glb"
		"bus":
			imported_path = "res://assets/models/sanaa_van.glb"
	if use_imported_visual_model and ResourceLoader.exists(imported_path):
		var imported_scene := ResourceLoader.load(imported_path) as PackedScene
		if imported_scene != null:
			var imported_model := imported_scene.instantiate() as Node3D
			if imported_model != null:
				# The licensed source models already face +Z in Godot. Wheels are
				# separate nodes and are replaced by the live VehicleWheel3D objects.
				imported_model.rotation.y = 0.0
				add_child(imported_model)
				body.visible = false
				_hide_imported_wheel_meshes(imported_model)

func _hide_imported_wheel_meshes(node: Node) -> void:
	for child in node.get_children():
		if child is Node3D:
			var node_name := str(child.name).to_lower()
			if "wheel" in node_name or "tire" in node_name or "rim" in node_name:
				child.visible = false
				continue
		_hide_imported_wheel_meshes(child)
