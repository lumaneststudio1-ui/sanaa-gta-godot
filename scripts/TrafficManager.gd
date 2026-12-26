extends Node3D
class_name TrafficManager

var cars: Array = []

const COLORS := [
	Color(0.96, 0.97, 0.98),
	Color(0.85, 0.76, 0.60),
	Color(0.88, 0.90, 0.92),
	Color(0.98, 0.80, 0.08),
	Color(0.58, 0.64, 0.72),
	Color(0.50, 0.12, 0.12),
	Color(0.12, 0.24, 0.54),
	Color(0.05, 0.38, 0.27),
]

func setup_traffic(map_data: Dictionary) -> void:
	cars.clear()
	var paths: Array = map_data.get("trafficPaths", [])
	var meta: Dictionary = map_data.get("meta", {})
	var bound_x := float(meta.get("boundX", 860.0))
	var bound_z := float(meta.get("boundZ", 660.0))
	var valid_paths: Array = []

	# A number of OSM-derived paths extend far outside the playable Sana'a
	# district. Only keep complete paths within the world bounds, so vehicles
	# actually appear on the roads the player can reach.
	for path in paths:
		if not path is Array or path.size() < 3:
			continue
		var inside := true
		for point in path:
			if not point is Array or point.size() < 2:
				inside = false
				break
			if absf(float(point[0])) > bound_x or absf(float(point[1])) > bound_z:
				inside = false
				break
		if inside:
			valid_paths.append(path)

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261226
	# Deterministic Fisher-Yates shuffle keeps builds reproducible but spreads
	# traffic across the valid routes rather than always using the first paths.
	for i in range(valid_paths.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = valid_paths[i]
		valid_paths[i] = valid_paths[j]
		valid_paths[j] = tmp

	var count := mini(18, valid_paths.size())

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.045, 0.085, 0.13)
	glass_mat.roughness = 0.16
	glass_mat.metallic = 0.35

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.95, 0.76)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.83, 0.52)
	head_mat.emission_energy_multiplier = 1.2

	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(0.82, 0.035, 0.025)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.025, 0.015)
	tail_mat.emission_energy_multiplier = 1.0

	for i in range(count):
		var path: Array = valid_paths[i]
		var node := _build_car_mesh(i, glass_mat, head_mat, tail_mat)
		add_child(node)
		var seg := rng.randi_range(0, path.size() - 2)
		var t := rng.randf()
		var initial := Vector3(float(path[seg][0]), 0.12, float(path[seg][1]))
		cars.append({
			"node": node,
			"path": path,
			"seg": seg,
			"t": t,
			"dir": 1 if i % 2 == 0 else -1,
			"speed": 5.8 + float(i % 6) * 1.25,
			"pos": initial,
		})

func _build_car_mesh(seed_idx: int, glass_mat: Material, head_mat: Material, tail_mat: Material) -> Node3D:
	var root := AnimatableBody3D.new()
	root.collision_layer = 2
	root.collision_mask = 1
	root.sync_to_physics = true
	var is_taxi := seed_idx % 4 == 0
	var is_minibus := seed_idx % 5 == 1
	var is_large_bus := seed_idx % 17 == 9
	var is_bus := is_minibus or is_large_bus
	var is_pickup := not is_bus and not is_taxi and seed_idx % 6 == 2

	# Physical hitboxes make the drivable player car collide with moving traffic.
	var hitbox := CollisionShape3D.new()
	var hitbox_shape := BoxShape3D.new()
	hitbox_shape.size = Vector3(
		2.8 if is_large_bus else (1.95 if is_minibus else 2.1),
		3.2 if is_large_bus else (2.2 if is_minibus else 1.75),
		11.4 if is_large_bus else (5.0 if is_minibus else (5.3 if is_pickup else 4.8))
	)
	hitbox.shape = hitbox_shape
	hitbox.position.y = 1.55 if is_large_bus else (1.02 if is_minibus else 0.88)
	root.add_child(hitbox)

	var body_color: Color = COLORS[0] if is_taxi else COLORS[(seed_idx * 3 + 1) % COLORS.size()]
	var imported_path := "res://assets/models/sanaa_taxi.glb" if is_taxi else (
		"res://assets/models/sanaa_bus.glb" if is_large_bus else (
			"res://assets/models/sanaa_van.glb" if is_minibus else (
				"res://assets/models/sanaa_pickup.glb" if is_pickup else (
					"res://assets/models/sanaa_sedan.glb" if seed_idx % 2 == 0 else "res://assets/models/sanaa_suv.glb"
				)
			)
		)
	)
	if ResourceLoader.exists(imported_path):
		var imported_scene := ResourceLoader.load(imported_path) as PackedScene
		if imported_scene != null:
			var imported_model := imported_scene.instantiate() as Node3D
			if imported_model != null:
				# Toolbench vehicles are modelled in real-world metres, face +Z,
				# and expose four separate wheel nodes with centred origins.
				imported_model.rotation.y = 0.0
				root.add_child(imported_model)
				var wheel_nodes: Array[Node3D] = []
				_collect_model_wheels(imported_model, wheel_nodes)
				root.set_meta("wheel_nodes", wheel_nodes)
				return root

	var body_mat := _make_mat(body_color, 0.32, 0.18)
	var trim_mat := _make_mat(Color(0.08, 0.09, 0.10), 0.68, 0.12)
	var chrome_mat := _make_mat(Color(0.68, 0.72, 0.76), 0.22, 0.82)
	var taxi_yellow := _make_mat(Color(0.98, 0.76, 0.035), 0.28, 0.12)

	if is_bus:
		# Yemeni route minibus: tall cabin, segmented side windows and bumpers.
		_box(root, Vector3(1.84, 0.76, 4.35), Vector3(0, 0.80, 0), body_mat)
		_box(root, Vector3(1.80, 1.02, 4.10), Vector3(0, 1.57, -0.04), body_mat)
		_box(root, Vector3(1.70, 0.11, 3.92), Vector3(0, 2.12, -0.04), trim_mat)
		_box(root, Vector3(1.72, 0.13, 4.32), Vector3(0, 1.05, 0), taxi_yellow)
		_box(root, Vector3(1.62, 0.62, 0.08), Vector3(0, 1.63, 2.04), glass_mat)
		_box(root, Vector3(1.58, 0.60, 0.08), Vector3(0, 1.63, -2.06), glass_mat)
		for side in [-1.0, 1.0]:
			for z in [-1.45, -0.45, 0.55, 1.40]:
				_box(root, Vector3(0.035, 0.54, 0.72), Vector3(side * 0.91, 1.66, z), glass_mat)
			_box(root, Vector3(0.08, 0.14, 0.20), Vector3(side * 0.97, 1.42, 1.22), trim_mat)
	else:
		# Compact sedan / pickup proportions with separate hood, cabin and tail.
		_box(root, Vector3(1.82, 0.50, 4.22), Vector3(0, 0.70, 0), body_mat)
		_box(root, Vector3(1.78, 0.30, 1.18), Vector3(0, 0.94, 1.48), body_mat)
		_box(root, Vector3(1.72, 0.28, 0.82), Vector3(0, 0.90, -1.58), body_mat)
		_box(root, Vector3(1.56, 0.68, 1.95), Vector3(0, 1.34, -0.20), body_mat)
		_box(root, Vector3(1.48, 0.10, 1.30), Vector3(0, 1.72, -0.24), body_mat)
		_box(root, Vector3(1.46, 0.51, 0.075), Vector3(0, 1.39, 0.83), glass_mat)
		_box(root, Vector3(1.42, 0.48, 0.075), Vector3(0, 1.38, -1.20), glass_mat)
		for side in [-1.0, 1.0]:
			_box(root, Vector3(0.035, 0.46, 0.72), Vector3(side * 0.80, 1.38, 0.20), glass_mat)
			_box(root, Vector3(0.035, 0.44, 0.66), Vector3(side * 0.80, 1.38, -0.65), glass_mat)
			_box(root, Vector3(0.06, 0.14, 0.20), Vector3(side * 0.94, 1.25, 0.78), trim_mat)
			_box(root, Vector3(0.07, 0.06, 0.20), Vector3(side * 0.92, 1.08, -0.18), chrome_mat)

		if is_taxi:
			_box(root, Vector3(1.86, 0.14, 2.90), Vector3(0, 0.92, 0.0), taxi_yellow)
			_box(root, Vector3(0.54, 0.17, 0.26), Vector3(0, 1.83, -0.08), taxi_yellow)
		elif is_pickup:
			# Open utility bed, common among pickups and 4x4s in Yemen.
			_box(root, Vector3(1.66, 0.10, 1.18), Vector3(0, 1.00, -1.45), trim_mat)
			_box(root, Vector3(0.10, 0.40, 1.26), Vector3(-0.82, 1.18, -1.46), body_mat)
			_box(root, Vector3(0.10, 0.40, 1.26), Vector3(0.82, 1.18, -1.46), body_mat)

	# Shared bumpers, grille, lights, plates and four physical-looking wheel meshes.
	var front_z := 2.16 if is_bus else 2.15
	var rear_z := -2.22 if is_bus else -2.16
	_box(root, Vector3(1.84, 0.18, 0.16), Vector3(0, 0.66, front_z), trim_mat)
	_box(root, Vector3(1.84, 0.16, 0.16), Vector3(0, 0.64, rear_z), trim_mat)
	_box(root, Vector3(0.70, 0.25, 0.045), Vector3(0, 0.88, front_z + 0.09), trim_mat)
	_box(root, Vector3(0.48, 0.12, 0.03), Vector3(0, 0.86, front_z + 0.12), chrome_mat)
	for side in [-1.0, 1.0]:
		_box(root, Vector3(0.28, 0.16, 0.05), Vector3(side * 0.65, 0.97, front_z + 0.09), head_mat)
		_box(root, Vector3(0.26, 0.17, 0.05), Vector3(side * 0.66, 0.95, rear_z - 0.08), tail_mat)
		_box(root, Vector3(0.12, 0.12, 0.035), Vector3(side * 0.66, 0.77, rear_z - 0.09), head_mat)

	var tire_mat := _make_mat(Color(0.045, 0.05, 0.055), 0.9, 0.02)
	var rim_mat := _make_mat(Color(0.62, 0.66, 0.70), 0.24, 0.86)
	var wheel_radius := 0.37 if is_bus else (0.43 if is_pickup else 0.36)
	var wheel_z := 1.48 if is_bus else 1.36
	var visual_wheels: Array[Node3D] = []
	for side in [-1.0, 1.0]:
		for z_sign in [-1.0, 1.0]:
			var wheel := Node3D.new()
			wheel.position = Vector3(side * 0.94, wheel_radius, z_sign * wheel_z)
			root.add_child(wheel)
			visual_wheels.append(wheel)

			var tire := MeshInstance3D.new()
			var tire_mesh := CylinderMesh.new()
			tire_mesh.top_radius = wheel_radius
			tire_mesh.bottom_radius = wheel_radius
			tire_mesh.height = 0.30
			tire_mesh.radial_segments = 24
			tire_mesh.material = tire_mat
			tire.mesh = tire_mesh
			tire.rotation.z = PI * 0.5
			wheel.add_child(tire)

			var rim := MeshInstance3D.new()
			var rim_mesh := CylinderMesh.new()
			rim_mesh.top_radius = wheel_radius * 0.56
			rim_mesh.bottom_radius = wheel_radius * 0.56
			rim_mesh.height = 0.32
			rim_mesh.radial_segments = 18
			rim_mesh.material = rim_mat
			rim.mesh = rim_mesh
			rim.rotation.z = PI * 0.5
			wheel.add_child(rim)

			var hub := MeshInstance3D.new()
			var hub_mesh := CylinderMesh.new()
			hub_mesh.top_radius = wheel_radius * 0.18
			hub_mesh.bottom_radius = wheel_radius * 0.18
			hub_mesh.height = 0.34
			hub_mesh.radial_segments = 14
			hub_mesh.material = chrome_mat
			hub.mesh = hub_mesh
			hub.rotation.z = PI * 0.5
			wheel.add_child(hub)

	return root


func _collect_model_wheels(node: Node, out: Array[Node3D]) -> void:
	if node is Node3D and str(node.name).begins_with("Wheel_"):
		out.append(node as Node3D)
	for child in node.get_children():
		_collect_model_wheels(child, out)

func _make_mat(col: Color, rough: float = 0.28, metal: float = 0.25) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)

func update_traffic(delta: float, player_pos: Vector3) -> void:
	for car in cars:
		var pts: Array = car["path"]
		var seg: int = car["seg"]
		var a = pts[seg]
		var b = pts[seg + 1]
		var dx := float(b[0]) - float(a[0])
		var dz := float(b[1]) - float(a[1])
		var seg_len := maxf(1.0, sqrt(dx * dx + dz * dz))

		var cur_pos: Vector3 = car["pos"]
		var pdist_sq := cur_pos.distance_squared_to(player_pos)
		# A gentle slowdown when close, avoiding obvious collisions and reducing load.
		var speed_mul := 0.28 if pdist_sq < 225.0 else 1.0

		var t: float = car["t"] + ((float(car["speed"]) * speed_mul * delta) / seg_len) * float(car["dir"])
		if t >= 1.0:
			t = 0.0
			if seg + 1 < pts.size() - 1:
				seg += 1
			else:
				car["dir"] = -1
				t = 1.0
		elif t <= 0.0:
			t = 1.0
			if seg > 0:
				seg -= 1
			else:
				car["dir"] = 1
				t = 0.0

		car["seg"] = seg
		car["t"] = t

		var ca = pts[seg]
		var cb = pts[seg + 1]
		var cdx := float(cb[0]) - float(ca[0])
		var cdz := float(cb[1]) - float(ca[1])
		var clen := maxf(1.0, sqrt(cdx * cdx + cdz * cdz))
		var dir_f := float(car["dir"])
		var rx := (-cdz / clen) * 1.9 * dir_f
		var rz := (cdx / clen) * 1.9 * dir_f

		var nx := float(ca[0]) + cdx * t + rx
		var nz := float(ca[1]) + cdz * t + rz
		var new_pos := Vector3(nx, 0.12, nz)
		car["pos"] = new_pos
		var node: Node3D = car["node"]
		node.position = new_pos
		node.rotation.y = atan2(cdx * dir_f, cdz * dir_f)

		# The asset pack exports each wheel as a separate node. Spin them around
		# their local X axle by the distance travelled, including reverse motion.
		var travelled := float(car["speed"]) * speed_mul * delta * dir_f
		var wheel_nodes: Array = node.get_meta("wheel_nodes", [])
		for wheel in wheel_nodes:
			if is_instance_valid(wheel):
				(wheel as Node3D).rotate_object_local(Vector3.RIGHT, travelled / 0.36)
