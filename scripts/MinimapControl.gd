extends Control
class_name MinimapControl

var map_data: Dictionary = {}
var sat_tex: Texture2D
var player_pos: Vector3 = Vector3.ZERO
var player_rot: float = 0.0
var traffic_cars: Array = []
var waypoint_active: bool = false
var waypoint_pos: Vector3 = Vector3.ZERO
var is_full_mode: bool = false

signal map_tapped(world_pos: Vector3)

func setup(data: Dictionary, full_mode: bool = false) -> void:
	map_data = data
	is_full_mode = full_mode
	sat_tex = load("res://assets/textures/sanaa_satellite.jpg")
	clip_contents = true

func update_state(pos: Vector3, rot_y: float, traffic: Array, wp_active: bool, wp_pos: Vector3) -> void:
	player_pos = pos
	player_rot = rot_y
	traffic_cars = traffic
	waypoint_active = wp_active
	waypoint_pos = wp_pos
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not is_full_mode:
		return
	if event is InputEventScreenTouch and event.pressed:
		_emit_tap(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_emit_tap(event.position)

func _emit_tap(local_pos: Vector2) -> void:
	var bound_x := float(map_data.get("meta", {}).get("boundX", 860.0))
	var bound_z := float(map_data.get("meta", {}).get("boundZ", 660.0))
	var sc := minf(size.x / (bound_x * 2.0), size.y / (bound_z * 2.0)) * 0.94
	var center := size * 0.5
	var wx := (local_pos.x - center.x) / sc
	var wz := (local_pos.y - center.y) / sc
	map_tapped.emit(Vector3(wx, 0.0, wz))

func _draw() -> void:
	if map_data.is_empty():
		return

	var center := size * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.09, 0.15, 0.95), true)

	if is_full_mode:
		_draw_full_map(center)
	else:
		_draw_radar(center)

func _draw_radar(center: Vector2) -> void:
	var zoom := 0.44
	var rot_angle := player_rot - PI

	draw_set_transform(center, rot_angle, Vector2(zoom, zoom))

	# Satellite image aligned 1:1 to world meters around player
	var sat: Variant = map_data.get("meta", {}).get("satellite", null)
	if sat_tex != null and sat != null and typeof(sat) == TYPE_DICTIONARY:
		var rx := float(sat["minX"]) - player_pos.x
		var rz := float(sat["minZ"]) - player_pos.z
		var rw := float(sat["width"])
		var rh := float(sat["height"])
		draw_texture_rect(sat_tex, Rect2(rx, rz, rw, rh), false, Color(0.82, 0.84, 0.88, 0.78))

	# Draw primary & secondary OSM roads cleanly
	for r in map_data.get("roads", []):
		var tier := int(r.get("t", 3))
		if tier > 2:
			continue
		var pts: Array = r.get("p", [])
		if pts.size() < 2:
			continue
		var poly := PackedVector2Array()
		for p in pts:
			poly.append(Vector2(float(p[0]) - player_pos.x, float(p[1]) - player_pos.z))
		var col := Color(0.96, 0.62, 0.08, 0.95) if tier == 0 else Color(0.92, 0.95, 0.98, 0.75)
		var lw := 7.0 if tier == 0 else 4.2
		draw_polyline(poly, col, lw, true)

	# GPS Waypoint line
	if waypoint_active:
		var wp_v := Vector2(waypoint_pos.x - player_pos.x, waypoint_pos.z - player_pos.z)
		draw_line(Vector2.ZERO, wp_v, Color(0.98, 0.78, 0.14, 0.95), 6.0)
		draw_circle(wp_v, 14.0, Color(0.98, 0.78, 0.14))

	# AI Traffic dots
	for car in traffic_cars:
		var cp: Vector3 = car["pos"]
		var dv := Vector2(cp.x - player_pos.x, cp.z - player_pos.z)
		if dv.length_squared() < 320.0 * 320.0:
			draw_circle(dv, 5.5, Color(0.22, 0.75, 0.97))

	# Landmark pins
	for lm in map_data.get("landmarks", []):
		var lv := Vector2(float(lm["x"]) - player_pos.x, float(lm["z"]) - player_pos.z)
		if lv.length_squared() < 320.0 * 320.0:
			var c := Color.from_string(str(lm.get("c", "#fbbf24")), Color.GOLD)
			draw_circle(lv, 8.0, c)

	# Reset transform for crisp HUD overlay (border, North indicator, player arrow)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Border frame
	draw_rect(Rect2(Vector2(1.5, 1.5), size - Vector2(3, 3)), Color(0.96, 0.62, 0.08, 0.9), false, 3.0)

	# Center player arrow pointing UP
	var arrow := PackedVector2Array([
		center + Vector2(0, -10),
		center + Vector2(7, 8),
		center + Vector2(0, 4),
		center + Vector2(-7, 8),
	])
	draw_colored_polygon(arrow, Color.WHITE)
	draw_polyline(arrow, Color(0.06, 0.09, 0.15), 2.0, true)

func _draw_full_map(center: Vector2) -> void:
	var bound_x := float(map_data.get("meta", {}).get("boundX", 860.0))
	var bound_z := float(map_data.get("meta", {}).get("boundZ", 660.0))
	var sc := minf(size.x / (bound_x * 2.0), size.y / (bound_z * 2.0)) * 0.94

	draw_set_transform(center, 0.0, Vector2(sc, sc))

	var sat: Variant = map_data.get("meta", {}).get("satellite", null)
	if sat_tex != null and sat != null and typeof(sat) == TYPE_DICTIONARY:
		draw_texture_rect(
			sat_tex,
			Rect2(float(sat["minX"]), float(sat["minZ"]), float(sat["width"]), float(sat["height"])),
			false,
			Color(0.85, 0.87, 0.90, 0.82)
		)

	for r in map_data.get("roads", []):
		var tier := int(r.get("t", 3))
		if tier > 2:
			continue
		var pts: Array = r.get("p", [])
		if pts.size() < 2:
			continue
		var poly := PackedVector2Array()
		for p in pts:
			poly.append(Vector2(float(p[0]), float(p[1])))
		var col := Color(0.96, 0.62, 0.08, 0.92) if tier == 0 else Color(0.92, 0.95, 0.98, 0.72)
		draw_polyline(poly, col, 6.5 if tier == 0 else 3.5, true)

	if waypoint_active:
		draw_line(Vector2(player_pos.x, player_pos.z), Vector2(waypoint_pos.x, waypoint_pos.z), Color(0.98, 0.78, 0.14), 5.0)
		draw_circle(Vector2(waypoint_pos.x, waypoint_pos.z), 16.0, Color(0.98, 0.78, 0.14))

	for lm in map_data.get("landmarks", []):
		var lv := Vector2(float(lm["x"]), float(lm["z"]))
		var c := Color.from_string(str(lm.get("c", "#fbbf24")), Color.GOLD)
		draw_circle(lv, 12.0, c)

	# Player position dot
	draw_circle(Vector2(player_pos.x, player_pos.z), 15.0, Color(0.13, 0.82, 0.45))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
