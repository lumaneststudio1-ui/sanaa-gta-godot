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
	var paths: Array = map_data.get("trafficPaths", [])
	var count := mini(18, paths.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.09, 0.15, 0.23)
	glass_mat.roughness = 0.1
	glass_mat.metallic = 0.85

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(1, 0.98, 0.88)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1, 0.94, 0.72)

	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(0.9, 0.1, 0.1)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.12, 0.12)

	for i in range(count):
		var path: Array = paths[i]
		if path.size() < 2:
			continue
		var node := _build_car_mesh(i, glass_mat, head_mat, tail_mat)
		add_child(node)
		cars.append({
			"node": node,
			"path": path,
			"seg": rng.randi_range(0, path.size() - 2),
			"t": rng.randf(),
			"dir": 1 if i % 2 == 0 else -1,
			"speed": 6.5 + float(i % 5) * 1.6,
			"pos": Vector3(float(path[0][0]), 0.12, float(path[0][1])),
		})

func _build_car_mesh(seed_idx: int, glass_mat: Material, head_mat: Material, tail_mat: Material) -> Node3D:
	var root := Node3D.new()
	var is_taxi := (seed_idx % 4 == 0)
	var is_bus := (seed_idx % 5 == 1)
	var col: Color = COLORS[0] if is_taxi else COLORS[seed_idx % COLORS.size()]
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = col
	body_mat.roughness = 0.30
	body_mat.metallic = 0.25

	if is_bus:
		_box(root, Vector3(1.8, 1.65, 4.1), Vector3(0, 1.15, 0), body_mat)
		var st_mat := StandardMaterial3D.new()
		st_mat.albedo_color = Color(0.96, 0.62, 0.05)
		_box(root, Vector3(1.84, 0.26, 4.14), Vector3(0, 0.95, 0), st_mat)
		_box(root, Vector3(1.83, 0.55, 3.6), Vector3(0, 1.60, 0), glass_mat)
	else:
		_box(root, Vector3(1.78, 0.58, 4.2), Vector3(0, 0.64, 0), body_mat)
		_box(root, Vector3(1.56, 0.60, 1.9), Vector3(0, 1.20, -0.1), body_mat)
		_box(root, Vector3(1.60, 0.44, 1.68), Vector3(0, 1.22, -0.1), glass_mat)
		if is_taxi:
			var ym := StandardMaterial3D.new()
			ym.albedo_color = Color(0.98, 0.80, 0.09)
			_box(root, Vector3(1.81, 0.60, 1.05), Vector3(0, 0.65, 1.56), ym)
			_box(root, Vector3(0.50, 0.16, 0.20), Vector3(0, 1.58, 0.05), head_mat)

	_box(root, Vector3(1.4, 0.18, 0.08), Vector3(0, 0.72, 2.1), head_mat)
	_box(root, Vector3(1.4, 0.18, 0.08), Vector3(0, 0.74, -2.1), tail_mat)
	return root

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
		var speed_mul := 0.15 if pdist_sq < 140.0 else 1.0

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
