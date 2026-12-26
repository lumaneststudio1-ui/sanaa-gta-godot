extends Control
class_name MinimapControl

var map_data: Dictionary = {}
var baked_tex: Texture2D
var bound_x: float = 860.0
var bound_z: float = 660.0
var player_pos: Vector3 = Vector3.ZERO
var player_rot: float = 0.0
var traffic_cars: Array = []
var waypoint_active: bool = false
var waypoint_pos: Vector3 = Vector3.ZERO
var is_full_mode: bool = false
var _redraw_acc: float = 0.0

signal map_tapped(world_pos: Vector3)

func setup(data: Dictionary, full_mode: bool = false) -> void:
	map_data = data
	is_full_mode = full_mode
	bound_x = float(data.get("meta", {}).get("boundX", 860.0))
	bound_z = float(data.get("meta", {}).get("boundZ", 660.0))
	baked_tex = load("res://assets/textures/sanaa_minimap.jpg")
	clip_contents = true

func update_state(pos: Vector3, rot_y: float, traffic: Array, wp_active: bool, wp_pos: Vector3, delta: float = 0.05) -> void:
	player_pos = pos
	player_rot = rot_y
	traffic_cars = traffic
	waypoint_active = wp_active
	waypoint_pos = wp_pos
	_redraw_acc += delta
	if _redraw_acc >= 0.05 or is_full_mode:
		_redraw_acc = 0.0
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not is_full_mode:
		return
	if event is InputEventScreenTouch and event.pressed:
		_emit_tap(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_emit_tap(event.position)

func _emit_tap(local_pos: Vector2) -> void:
	var sc := minf(size.x / (bound_x * 2.0), size.y / (bound_z * 2.0)) * 0.96
	var center := size * 0.5
	var wx := (local_pos.x - center.x) / sc
	var wz := (local_pos.y - center.y) / sc
	map_tapped.emit(Vector3(wx, 0.0, wz))

func _draw() -> void:
	if baked_tex == null:
		return

	var center := size * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.09, 0.15, 0.96), true)

	if is_full_mode:
		var sc := minf(size.x / (bound_x * 2.0), size.y / (bound_z * 2.0)) * 0.96
		draw_set_transform(center, 0.0, Vector2(sc, sc))
		draw_texture_rect(baked_tex, Rect2(-bound_x, -bound_z, bound_x * 2.0, bound_z * 2.0), false)

		if waypoint_active:
			draw_line(Vector2(player_pos.x, player_pos.z), Vector2(waypoint_pos.x, waypoint_pos.z), Color(0.98, 0.78, 0.14), 6.0)
			draw_circle(Vector2(waypoint_pos.x, waypoint_pos.z), 18.0, Color(0.98, 0.78, 0.14))

		draw_circle(Vector2(player_pos.x, player_pos.z), 16.0, Color(0.13, 0.85, 0.48))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		# Ultra-fast 1-draw-call rotating GTA radar!
		var zoom := 0.42
		draw_set_transform(center, player_rot - PI, Vector2(zoom, zoom))
		draw_texture_rect(
			baked_tex,
			Rect2(-bound_x - player_pos.x, -bound_z - player_pos.z, bound_x * 2.0, bound_z * 2.0),
			false
		)

		if waypoint_active:
			var wp_v := Vector2(waypoint_pos.x - player_pos.x, waypoint_pos.z - player_pos.z)
			draw_line(Vector2.ZERO, wp_v, Color(0.98, 0.78, 0.14, 0.95), 6.0)
			draw_circle(wp_v, 14.0, Color(0.98, 0.78, 0.14))

		for car in traffic_cars:
			var cp: Vector3 = car["pos"]
			var dv := Vector2(cp.x - player_pos.x, cp.z - player_pos.z)
			if dv.length_squared() < 300.0 * 300.0:
				draw_circle(dv, 5.5, Color(0.22, 0.75, 0.97))

		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_rect(Rect2(Vector2(1.5, 1.5), size - Vector2(3, 3)), Color(0.96, 0.62, 0.08, 0.9), false, 3.0)

		var arrow := PackedVector2Array([
			center + Vector2(0, -10),
			center + Vector2(7, 8),
			center + Vector2(0, 4),
			center + Vector2(-7, 8),
		])
		draw_colored_polygon(arrow, Color.WHITE)
		draw_polyline(arrow, Color(0.06, 0.09, 0.15), 2.0, true)
