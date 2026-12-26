extends Node3D
class_name SanaaWorld

var map_data: Dictionary = {}
var world_env: WorldEnvironment
var env_res: Environment
var sky_mat: ProceduralSkyMaterial
var sun_light: DirectionalLight3D
var lamp_bulb_mat: StandardMaterial3D
var waypoint_root: Node3D
var waypoint_ring: MeshInstance3D

var _named_segments: Array = []

const TIME_PRESETS := [
	{
		"id": "day",
		"label": "نهار صنعاء",
		"icon": "☀️",
		"sky_top": Color(0.14, 0.40, 0.78),
		"sky_horizon": Color(0.76, 0.85, 0.94),
		"ground_horizon": Color(0.78, 0.70, 0.58),
		"sun_color": Color(1.0, 0.97, 0.90),
		"sun_energy": 2.1,
		"sun_rot": Vector3(-52.0, 38.0, 0.0),
		"ambient_energy": 0.95,
		"fog_color": Color(0.84, 0.82, 0.76),
		"fog_begin": 260.0,
		"fog_end": 1450.0,
		"lamp_emissive": 0.0,
		"headlight_energy": 0.0,
	},
	{
		"id": "sunset",
		"label": "مغرب صنعاء",
		"icon": "🌅",
		"sky_top": Color(0.14, 0.19, 0.38),
		"sky_horizon": Color(0.95, 0.54, 0.30),
		"ground_horizon": Color(0.55, 0.35, 0.25),
		"sun_color": Color(1.0, 0.68, 0.40),
		"sun_energy": 1.85,
		"sun_rot": Vector3(-18.0, -58.0, 0.0),
		"ambient_energy": 0.75,
		"fog_color": Color(0.85, 0.56, 0.39),
		"fog_begin": 190.0,
		"fog_end": 1150.0,
		"lamp_emissive": 2.4,
		"headlight_energy": 3.5,
	},
	{
		"id": "night",
		"label": "ليل صنعاء",
		"icon": "🌙",
		"sky_top": Color(0.02, 0.04, 0.10),
		"sky_horizon": Color(0.06, 0.11, 0.22),
		"ground_horizon": Color(0.05, 0.07, 0.12),
		"sun_color": Color(0.55, 0.70, 0.95),
		"sun_energy": 0.42,
		"sun_rot": Vector3(-42.0, -130.0, 0.0),
		"ambient_energy": 0.38,
		"fog_color": Color(0.05, 0.08, 0.15),
		"fog_begin": 110.0,
		"fog_end": 720.0,
		"lamp_emissive": 4.2,
		"headlight_energy": 8.5,
	},
]

func build_world() -> void:
	var txt := FileAccess.get_file_as_string("res://assets/data/sanaa_map.json")
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Failed to parse sanaa_map.json")
		return
	map_data = parsed

	_setup_lighting()
	_build_ground_and_satellite()
	_build_roads()
	_build_buildings()
	_build_speed_bumps()
	_build_bab_al_yaman()
	_build_gantries()
	_build_streetlamps()
	_build_trees()
	_build_mountains()
	_build_landmarks_and_waypoint()
	_index_named_roads()
	apply_time_preset(0)

func _setup_lighting() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sun_angle_max = 22.0
	sky_mat.sun_curve = 0.08

	var sky := Sky.new()
	sky.sky_material = sky_mat

	env_res = Environment.new()
	env_res.background_mode = Environment.BG_SKY
	env_res.sky = sky
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.tonemap_exposure = 1.08
	env_res.fog_enabled = true
	env_res.fog_mode = Environment.FOG_MODE_DEPTH

	world_env = WorldEnvironment.new()
	world_env.environment = env_res
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun_light.directional_shadow_max_distance = 62.0
	sun_light.shadow_bias = 0.05
	add_child(sun_light)

func apply_time_preset(idx: int) -> Dictionary:
	var p: Dictionary = TIME_PRESETS[posmod(idx, TIME_PRESETS.size())]
	sky_mat.sky_top_color = p["sky_top"]
	sky_mat.sky_horizon_color = p["sky_horizon"]
	sky_mat.ground_bottom_color = p["ground_horizon"].darkened(0.25)
	sky_mat.ground_horizon_color = p["ground_horizon"]
	sun_light.light_color = p["sun_color"]
	sun_light.light_energy = p["sun_energy"]
	sun_light.rotation_degrees = p["sun_rot"]
	env_res.ambient_light_energy = p["ambient_energy"]
	env_res.fog_light_color = p["fog_color"]
	env_res.fog_depth_begin = p["fog_begin"]
	env_res.fog_depth_end = p["fog_end"]
	if lamp_bulb_mat != null:
		lamp_bulb_mat.emission_energy_multiplier = p["lamp_emissive"]
	return p

func _build_ground_and_satellite() -> void:
	# Solid physics ground collider covering the entire Sana'a basin
	var ground_body := StaticBody3D.new()
	ground_body.name = "GroundCollider"
	var phys_mat := PhysicsMaterial.new()
	phys_mat.friction = 1.0
	phys_mat.bounce = 0.0
	ground_body.physics_material_override = phys_mat

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5000.0, 2.0, 5000.0)
	col.shape = box
	col.position = Vector3(0.0, -1.0, 0.0)
	ground_body.add_child(col)
	add_child(ground_body)

	# Outer highland earth backdrop
	var outer_mesh := MeshInstance3D.new()
	var outer_plane := PlaneMesh.new()
	outer_plane.size = Vector2(4600.0, 4600.0)
	var outer_mat := StandardMaterial3D.new()
	outer_mat.albedo_color = Color(0.75, 0.65, 0.52)
	outer_mat.roughness = 0.96
	outer_plane.material = outer_mat
	outer_mesh.mesh = outer_plane
	outer_mesh.position = Vector3(0.0, -0.35, 0.0)
	add_child(outer_mesh)

	# Exact 1:1 REAL Zoom-17 Satellite Photography of Central Sana'a!
	var sat: Variant = map_data.get("meta", {}).get("satellite", null)
	if sat != null and typeof(sat) == TYPE_DICTIONARY:
		var sat_tex: Texture2D = load("res://assets/textures/sanaa_satellite.jpg")
		var sat_mesh := MeshInstance3D.new()
		var sat_plane := PlaneMesh.new()
		sat_plane.size = Vector2(float(sat["width"]), float(sat["height"]))
		var sat_mat := StandardMaterial3D.new()
		sat_mat.albedo_texture = sat_tex
		sat_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		sat_mat.roughness = 0.94
		sat_plane.material = sat_mat
		sat_mesh.mesh = sat_plane
		sat_mesh.position = Vector3(float(sat["centerX"]), -0.12, float(sat["centerZ"]))
		add_child(sat_mesh)

func _build_roads() -> void:
	var roads: Array = map_data.get("roads", [])
	var side_roads: Array = []
	var two_way: Array = []
	var one_way: Array = []
	for r in roads:
		var tier := int(r.get("t", 3))
		if tier >= 2:
			side_roads.append(r)
		elif int(r.get("o", 0)) == 1:
			one_way.append(r)
		else:
			two_way.append(r)

	_add_road_mesh(side_roads, "res://assets/textures/tex_asphalt_side.png", -0.05, 1.0)
	_add_road_mesh(two_way, "res://assets/textures/tex_asphalt_two_way.png", -0.015, 1.0)
	_add_road_mesh(one_way, "res://assets/textures/tex_asphalt_one_way.png", 0.015, 1.0)

func _add_road_mesh(road_list: Array, tex_path: String, y_h: float, _alpha_val: float) -> void:
	if road_list.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Vector3.UP
	var seg_counter: int = 0

	for r in road_list:
		var pts: Array = r.get("p", [])
		var hw := float(r.get("w", 6.0)) * 0.5
		var dist_acc := 0.0
		for i in range(pts.size() - 1):
			var ax := float(pts[i][0])
			var az := float(pts[i][1])
			var bx := float(pts[i + 1][0])
			var bz := float(pts[i + 1][1])
			var dx := bx - ax
			var dz := bz - az
			var seg_len := sqrt(dx * dx + dz * dz)
			if seg_len < 0.2:
				continue
			var nx := (-dz / seg_len) * hw
			var nz := (dx / seg_len) * hw
			var ex := (dx / seg_len) * (hw * 0.14)
			var ez := (dz / seg_len) * (hw * 0.14)
			# Tiny unique micro-height per segment eliminates Z-fighting shimmer at joints!
			var yy := y_h + float(seg_counter % 9) * 0.0022
			seg_counter += 1

			var p1 := Vector3(ax - ex + nx, yy, az - ez + nz)
			var p2 := Vector3(ax - ex - nx, yy, az - ez - nz)
			var p3 := Vector3(bx + ex + nx, yy, bz + ez + nz)
			var p4 := Vector3(bx + ex - nx, yy, bz + ez - nz)

			var v0 := dist_acc / 16.0
			var v1 := (dist_acc + seg_len) / 16.0
			dist_acc += seg_len

			st.set_normal(up); st.set_uv(Vector2(0.0, v0)); st.add_vertex(p1)
			st.set_normal(up); st.set_uv(Vector2(1.0, v0)); st.add_vertex(p2)
			st.set_normal(up); st.set_uv(Vector2(0.0, v1)); st.add_vertex(p3)

			st.set_normal(up); st.set_uv(Vector2(1.0, v0)); st.add_vertex(p2)
			st.set_normal(up); st.set_uv(Vector2(1.0, v1)); st.add_vertex(p4)
			st.set_normal(up); st.set_uv(Vector2(0.0, v1)); st.add_vertex(p3)

	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(tex_path)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.roughness = 0.88
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_buildings() -> void:
	var buildings: Array = map_data.get("buildings", [])
	var sts: Array[SurfaceTool] = []
	for s in range(4):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts.append(st)

	var chunk_bodies: Dictionary = {}
	var mosque_list: Array = []
	var tank_list: Array = []

	for idx in range(buildings.size()):
		var b: Dictionary = buildings[idx]
		var bx := float(b["x"])
		var bz := float(b["z"])
		var bw := float(b["w"])
		var bd := float(b["d"])
		var bh := float(b["h"])
		var ang := float(b["a"])
		var style := clampi(int(b.get("s", 0)), 0, 3)

		_append_box_to_st(sts[style], bx, bz, bw, bh, bd, -ang)

		# Chunked 200m x 200m StaticBody3D tiles for ultra-fast mobile physics broadphase!
		var ckey := Vector2i(int(floor(bx / 200.0)), int(floor(bz / 200.0)))
		var cb: StaticBody3D
		if chunk_bodies.has(ckey):
			cb = chunk_bodies[ckey]
		else:
			cb = StaticBody3D.new()
			cb.name = "BldgChunk_%d_%d" % [ckey.x, ckey.y]
			add_child(cb)
			chunk_bodies[ckey] = cb

		var shape := BoxShape3D.new()
		shape.size = Vector3(bw, bh, bd)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.transform = Transform3D(Basis(Vector3.UP, -ang), Vector3(bx, bh * 0.5, bz))
		cb.add_child(cs)

		if style == 3:
			mosque_list.append(b)
		elif idx % 2 == 0 and tank_list.size() < 340:
			tank_list.append([bx + bw * 0.2, bh + 0.72, bz - bd * 0.18, idx % 3 == 0])

	var tex_paths := [
		"res://assets/textures/tex_old_sanaa.png",
		"res://assets/textures/tex_yemeni_stone.png",
		"res://assets/textures/tex_commercial.png",
		"res://assets/textures/tex_mosque.png",
	]
	for s in range(4):
		var mesh: ArrayMesh = sts[s].commit()
		if mesh.get_surface_count() == 0:
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load(tex_paths[s])
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.roughness = 0.80
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

	# Instanced Sana'a rooftop water tanks (خزانات المياه فوق أسطح البيوت)
	if not tank_list.is_empty():
		var tank_mesh := CylinderMesh.new()
		tank_mesh.top_radius = 0.75
		tank_mesh.bottom_radius = 0.75
		tank_mesh.height = 1.4
		tank_mesh.radial_segments = 8
		var tank_mat := StandardMaterial3D.new()
		tank_mat.albedo_color = Color(0.14, 0.17, 0.22)
		tank_mat.roughness = 0.5
		tank_mesh.material = tank_mat

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = tank_mesh
		mm.instance_count = tank_list.size()
		for i in range(tank_list.size()):
			var t = tank_list[i]
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(t[0], t[1], t[2])))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		add_child(mmi)

	# White Mosque Domes & Minarets
	var dome_mat := StandardMaterial3D.new()
	dome_mat.albedo_color = Color(0.97, 0.96, 0.93)
	dome_mat.roughness = 0.5
	var minaret_mat := StandardMaterial3D.new()
	minaret_mat.albedo_color = Color(0.72, 0.42, 0.26)
	minaret_mat.roughness = 0.82

	for m in mosque_list:
		var mx := float(m["x"])
		var mz := float(m["z"])
		var mw := float(m["w"])
		var md := float(m["d"])
		var mh := float(m["h"])
		var r := maxf(3.0, minf(mw, md) * 0.30)

		var dome := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = r
		sph.height = r * 1.6
		sph.radial_segments = 14
		sph.rings = 8
		sph.material = dome_mat
		dome.mesh = sph
		dome.position = Vector3(mx, mh + r * 0.2, mz)
		add_child(dome)

		var min_h := mh + 15.0
		var min_mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.05
		cyl.bottom_radius = 1.4
		cyl.height = min_h
		cyl.radial_segments = 10
		cyl.material = minaret_mat
		min_mi.mesh = cyl
		min_mi.position = Vector3(mx + mw * 0.34, min_h * 0.5, mz + md * 0.34)
		add_child(min_mi)

func _append_box_to_st(st: SurfaceTool, cx: float, cz: float, w: float, h: float, d: float, rot_y: float) -> void:
	var hw := w * 0.5
	var hd := d * 0.5
	var b := Basis(Vector3.UP, rot_y)
	var base_pos := Vector3(cx, 0.0, cz)

	var c0 := base_pos + b * Vector3(-hw, 0.0, -hd)
	var c1 := base_pos + b * Vector3(hw, 0.0, -hd)
	var c2 := base_pos + b * Vector3(hw, 0.0, hd)
	var c3 := base_pos + b * Vector3(-hw, 0.0, hd)
	var t0 := base_pos + b * Vector3(-hw, h, -hd)
	var t1 := base_pos + b * Vector3(hw, h, -hd)
	var t2 := base_pos + b * Vector3(hw, h, hd)
	var t3 := base_pos + b * Vector3(-hw, h, hd)

	var rep_w := maxf(1.0, round(w / 11.0))
	var rep_d := maxf(1.0, round(d / 11.0))
	var rep_h := maxf(1.0, round(h / 14.0))

	_add_quad(st, c0, c1, t1, t0, b * Vector3(0, 0, -1), rep_w, rep_h)
	_add_quad(st, c1, c2, t2, t1, b * Vector3(1, 0, 0), rep_d, rep_h)
	_add_quad(st, c2, c3, t3, t2, b * Vector3(0, 0, 1), rep_w, rep_h)
	_add_quad(st, c3, c0, t0, t3, b * Vector3(-1, 0, 0), rep_d, rep_h)
	# Roof
	_add_quad(st, t0, t1, t2, t3, Vector3.UP, 0.06, 0.06)

func _add_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, u_max: float, v_max: float) -> void:
	st.set_normal(n); st.set_uv(Vector2(0.0, v_max)); st.add_vertex(p0)
	st.set_normal(n); st.set_uv(Vector2(u_max, v_max)); st.add_vertex(p1)
	st.set_normal(n); st.set_uv(Vector2(u_max, 0.0)); st.add_vertex(p2)

	st.set_normal(n); st.set_uv(Vector2(0.0, v_max)); st.add_vertex(p0)
	st.set_normal(n); st.set_uv(Vector2(u_max, 0.0)); st.add_vertex(p2)
	st.set_normal(n); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p3)

func _build_speed_bumps() -> void:
	# Authentic Sana'a yellow/black speed bumps (مطبات!) that physically test VehicleBody3D suspension!
	var sp: Dictionary = map_data.get("meta", {}).get("spawn", {})
	var sx := float(sp.get("x", 0.0))
	var sz := float(sp.get("z", 0.0))
	var srot := float(sp.get("rot", 0.0))
	var bump_mat := StandardMaterial3D.new()
	bump_mat.albedo_color = Color(0.92, 0.72, 0.12)
	bump_mat.roughness = 0.75

	for dist: float in [38.0, 115.0]:
		var bx: float = sx + sin(srot) * dist
		var bz: float = sz + cos(srot) * dist
		var sb := StaticBody3D.new()
		sb.position = Vector3(bx, 0.06, bz)
		sb.rotation.y = srot

		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(8.5, 0.16, 1.35)
		cs.shape = box
		sb.add_child(cs)

		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(8.5, 0.16, 1.35)
		bm.material = bump_mat
		mi.mesh = bm
		sb.add_child(mi)
		add_child(sb)

func _build_bab_al_yaman() -> void:
	var landmarks: Array = map_data.get("landmarks", [])
	for lm in landmarks:
		if str(lm.get("n", "")) == "باب اليمن":
			var gate := Node3D.new()
			gate.position = Vector3(float(lm["x"]), 0.0, float(lm["z"]))
			var stone := StandardMaterial3D.new()
			stone.albedo_color = Color(0.75, 0.58, 0.40)
			stone.roughness = 0.85
			var trim := StandardMaterial3D.new()
			trim.albedo_color = Color(0.96, 0.94, 0.89)
			trim.roughness = 0.7

			for side in [-1.0, 1.0]:
				var tower := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = 4.3
				cyl.bottom_radius = 5.0
				cyl.height = 13.5
				cyl.radial_segments = 14
				cyl.material = stone
				tower.mesh = cyl
				tower.position = Vector3(0.0, 6.75, side * 9.2)
				gate.add_child(tower)

				var band := MeshInstance3D.new()
				var bc := CylinderMesh.new()
				bc.top_radius = 4.5
				bc.bottom_radius = 4.5
				bc.height = 1.1
				bc.radial_segments = 14
				bc.material = trim
				band.mesh = bc
				band.position = Vector3(0.0, 12.2, side * 9.2)
				gate.add_child(band)

			var bridge := MeshInstance3D.new()
			var bmesh := BoxMesh.new()
			bmesh.size = Vector3(4.8, 4.2, 18.0)
			bmesh.material = stone
			bridge.mesh = bmesh
			bridge.position = Vector3(0.0, 11.2, 0.0)
			gate.add_child(bridge)
			add_child(gate)
			break

func _build_gantries() -> void:
	var sp: Dictionary = map_data.get("meta", {}).get("spawn", {})
	var sx := float(sp.get("x", 0.0))
	var sz := float(sp.get("z", 0.0))
	var srot := float(sp.get("rot", 0.0))
	_spawn_gantry(sx + sin(srot) * 62.0, sz + cos(srot) * 62.0, srot, "شارع الزبيري  ↑", "ميدان التحرير ←   |   باب اليمن →", 20.0)

	for lm in map_data.get("landmarks", []):
		if str(lm.get("n", "")) == "ميدان التحرير":
			_spawn_gantry(float(lm["tx"]), float(lm["tz"]), float(lm["ta"]), "ميدان التحرير", "شارع علي عبدالمغني • وسط صنعاء", 18.0)
			break

func _spawn_gantry(gx: float, gz: float, rot_y: float, line1: String, line2: String, span: float) -> void:
	var g := Node3D.new()
	g.position = Vector3(gx, 0.0, gz)
	g.rotation.y = rot_y

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.62, 0.68, 0.74)
	metal.metallic = 0.65
	metal.roughness = 0.38

	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.24
		cyl.bottom_radius = 0.28
		cyl.height = 8.4
		cyl.radial_segments = 8
		cyl.material = metal
		post.mesh = cyl
		post.position = Vector3(side * span * 0.5, 4.2, 0.0)
		g.add_child(post)

	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(span + 0.6, 0.36, 0.36)
	bm.material = metal
	beam.mesh = bm
	beam.position = Vector3(0.0, 7.8, 0.0)
	g.add_child(beam)

	var sign_mat := StandardMaterial3D.new()
	sign_mat.albedo_color = Color(0.03, 0.38, 0.27)
	sign_mat.roughness = 0.45
	var board := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(8.6, 2.5, 0.18)
	bmesh.material = sign_mat
	board.mesh = bmesh
	board.position = Vector3(0.0, 7.8, 0.0)
	g.add_child(board)

	var font: Font = load("res://assets/fonts/Cairo-Bold.ttf")
	for side_z in [-0.14, 0.14]:
		var lbl := Label3D.new()
		lbl.text = line1 + "\n" + line2
		lbl.font = font
		lbl.font_size = 76
		lbl.pixel_size = 0.0095
		lbl.modulate = Color(1.0, 0.98, 0.92)
		lbl.outline_size = 6
		lbl.position = Vector3(0.0, 7.8, side_z)
		if side_z < 0.0:
			lbl.rotation.y = PI
		g.add_child(lbl)

	add_child(g)

func _build_streetlamps() -> void:
	var lamps: Array = map_data.get("lamps", [])
	if lamps.is_empty():
		return

	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.28, 0.33, 0.40)
	pole_mat.metallic = 0.55
	pole_mat.roughness = 0.45
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.10
	pole_mesh.bottom_radius = 0.16
	pole_mesh.height = 7.6
	pole_mesh.radial_segments = 6
	pole_mesh.material = pole_mat

	lamp_bulb_mat = StandardMaterial3D.new()
	lamp_bulb_mat.albedo_color = Color(1.0, 0.95, 0.80)
	lamp_bulb_mat.emission_enabled = true
	lamp_bulb_mat.emission = Color(1.0, 0.78, 0.35)
	lamp_bulb_mat.emission_energy_multiplier = 0.0
	var bulb_mesh := BoxMesh.new()
	bulb_mesh.size = Vector3(0.42, 0.18, 0.65)
	bulb_mesh.material = lamp_bulb_mat

	var mm_pole := MultiMesh.new()
	mm_pole.transform_format = MultiMesh.TRANSFORM_3D
	mm_pole.mesh = pole_mesh
	mm_pole.instance_count = lamps.size()

	var mm_bulb := MultiMesh.new()
	mm_bulb.transform_format = MultiMesh.TRANSFORM_3D
	mm_bulb.mesh = bulb_mesh
	mm_bulb.instance_count = lamps.size()

	for i in range(lamps.size()):
		var l = lamps[i]
		var lx := float(l[0])
		var lz := float(l[1])
		var ang := float(l[2])
		var bas := Basis(Vector3.UP, ang)
		mm_pole.set_instance_transform(i, Transform3D(bas, Vector3(lx, 3.8, lz)))
		mm_bulb.set_instance_transform(i, Transform3D(bas, Vector3(lx + sin(ang) * 1.1, 7.55, lz + cos(ang) * 1.1)))

	var mmi_p := MultiMeshInstance3D.new()
	mmi_p.multimesh = mm_pole
	var mmi_b := MultiMeshInstance3D.new()
	mmi_b.multimesh = mm_bulb
	add_child(mmi_p)
	add_child(mmi_b)

func _build_trees() -> void:
	var trees: Array = map_data.get("trees", [])
	if trees.is_empty():
		return

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.44, 0.31, 0.22)
	trunk_mat.roughness = 0.9
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22
	trunk_mesh.bottom_radius = 0.36
	trunk_mesh.height = 5.4
	trunk_mesh.radial_segments = 6
	trunk_mesh.material = trunk_mat

	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.20, 0.47, 0.25)
	crown_mat.roughness = 0.85
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 2.2
	crown_mesh.height = 3.2
	crown_mesh.radial_segments = 7
	crown_mesh.rings = 4
	crown_mesh.material = crown_mat

	var mm_t := MultiMesh.new()
	mm_t.transform_format = MultiMesh.TRANSFORM_3D
	mm_t.mesh = trunk_mesh
	mm_t.instance_count = trees.size()

	var mm_c := MultiMesh.new()
	mm_c.transform_format = MultiMesh.TRANSFORM_3D
	mm_c.mesh = crown_mesh
	mm_c.instance_count = trees.size()

	for i in range(trees.size()):
		var t = trees[i]
		var tx := float(t[0])
		var tz := float(t[1])
		var sc := 0.85 + float((i * 37) % 10) * 0.04
		var b := Basis.IDENTITY.scaled(Vector3(sc, sc, sc))
		mm_t.set_instance_transform(i, Transform3D(b, Vector3(tx, 2.7 * sc, tz)))
		mm_c.set_instance_transform(i, Transform3D(b, Vector3(tx, 5.6 * sc, tz)))

	var mmi_t := MultiMeshInstance3D.new()
	mmi_t.multimesh = mm_t
	var mmi_c := MultiMeshInstance3D.new()
	mmi_c.multimesh = mm_c
	add_child(mmi_t)
	add_child(mmi_c)

func _build_mountains() -> void:
	# Jabal Nuqum (جبل نقم - East) & Jabal Ayban (جبل عيبان - West)
	var nuqum_mat := StandardMaterial3D.new()
	nuqum_mat.albedo_color = Color(0.58, 0.43, 0.33)
	nuqum_mat.roughness = 0.96
	var ayban_mat := StandardMaterial3D.new()
	ayban_mat.albedo_color = Color(0.62, 0.50, 0.40)
	ayban_mat.roughness = 0.96

	var peaks := [
		[1380.0, -340.0, 145.0, 520.0, 320.0, true],
		[1460.0, 80.0, 180.0, 580.0, 370.0, true],
		[1360.0, 520.0, 150.0, 500.0, 295.0, true],
		[1240.0, -780.0, 120.0, 460.0, 230.0, true],
		[-1480.0, -240.0, 95.0, 480.0, 260.0, false],
		[-1520.0, 340.0, 110.0, 520.0, 280.0, false],
		[0.0, -1480.0, 40.0, 560.0, 210.0, false],
		[120.0, 1460.0, 40.0, 580.0, 220.0, false],
	]
	for p in peaks:
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = p[2]
		cyl.bottom_radius = p[3]
		cyl.height = p[4]
		cyl.radial_segments = 7
		cyl.material = nuqum_mat if p[5] else ayban_mat
		mi.mesh = cyl
		mi.position = Vector3(p[0], p[4] * 0.45, p[1])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _build_landmarks_and_waypoint() -> void:
	var font: Font = load("res://assets/fonts/Cairo-Bold.ttf")
	for lm in map_data.get("landmarks", []):
		var lbl := Label3D.new()
		lbl.text = str(lm["n"])
		lbl.font = font
		lbl.font_size = 96
		lbl.pixel_size = 0.032
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = Color.from_string(str(lm.get("c", "#fbbf24")), Color.GOLD)
		lbl.outline_size = 16
		lbl.outline_modulate = Color(0.06, 0.09, 0.16, 0.95)
		lbl.position = Vector3(float(lm["x"]), 34.0, float(lm["z"]))
		add_child(lbl)

	# Glowing 3D GPS Waypoint Beacon
	waypoint_root = Node3D.new()
	waypoint_root.visible = false
	var beam := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 1.2
	bc.bottom_radius = 2.8
	bc.height = 160.0
	bc.radial_segments = 14
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.98, 0.68, 0.10, 0.35)
	bmat.emission_enabled = true
	bmat.emission = Color(0.98, 0.72, 0.14)
	bmat.emission_energy_multiplier = 2.2
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bc.material = bmat
	beam.mesh = bc
	beam.position = Vector3(0.0, 80.0, 0.0)
	waypoint_root.add_child(beam)

	waypoint_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 3.4
	torus.outer_radius = 4.6
	torus.material = bmat
	waypoint_ring.mesh = torus
	waypoint_ring.position = Vector3(0.0, 0.4, 0.0)
	waypoint_root.add_child(waypoint_ring)
	add_child(waypoint_root)

func set_waypoint_pos(pos: Vector3, active: bool) -> void:
	if waypoint_root == null:
		return
	waypoint_root.visible = active
	if active:
		waypoint_root.position = Vector3(pos.x, 0.0, pos.z)

func _index_named_roads() -> void:
	_named_segments.clear()
	for r in map_data.get("roads", []):
		var nm := str(r.get("n", ""))
		if nm.is_empty():
			continue
		var pts: Array = r.get("p", [])
		for i in range(pts.size() - 1):
			_named_segments.append([
				nm,
				float(pts[i][0]), float(pts[i][1]),
				float(pts[i + 1][0]), float(pts[i + 1][1]),
			])

func find_current_location(px: float, pz: float) -> Dictionary:
	var best_street := "وسط صنعاء"
	var best_d2 := 75.0 * 75.0
	for s in _named_segments:
		var ax: float = s[1]
		var az: float = s[2]
		var vx: float = s[3] - ax
		var vz: float = s[4] - az
		var l2 := vx * vx + vz * vz
		if l2 < 0.001:
			continue
		var t := clampf(((px - ax) * vx + (pz - az) * vz) / l2, 0.0, 1.0)
		var dx := px - (ax + t * vx)
		var dz := pz - (az + t * vz)
		var d2 := dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			best_street = s[0]

	var nearest_area := "صنعاء"
	var lm_d2 := 1e12
	for lm in map_data.get("landmarks", []):
		var dx := px - float(lm["x"])
		var dz := pz - float(lm["z"])
		var d2 := dx * dx + dz * dz
		if d2 < lm_d2:
			lm_d2 = d2
			nearest_area = str(lm["n"])

	return {
		"street": best_street,
		"area": nearest_area,
	}
