extends SceneTree

func _initialize() -> void:
	call_deferred("_run_drive_test")

func _run_drive_test() -> void:
	var stage := Node3D.new()
	root.add_child(stage)

	var ground := StaticBody3D.new()
	ground.name = "DriveTestGround"
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(100.0, 1.0, 100.0)
	ground_collision.shape = ground_shape
	ground_collision.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(ground_collision)
	stage.add_child(ground)

	var car := YemeniVehicle.new()
	stage.add_child(car)
	car.use_imported_visual_model = false
	car.configure_vehicle(0)
	car.global_position = Vector3(0.0, 0.0, 0.0)
	car.rotation = Vector3.ZERO

	for frame in range(90):
		await physics_frame

	var start_z := car.global_position.z
	car.ctrl_brake = 0.0
	car.ctrl_throttle = 1.0
	for frame in range(240):
		await physics_frame

	var distance_forward := car.global_position.z - start_z
	print("VEHICLE_DRIVE_SMOKE: forward_distance_m=%.3f speed_kmh=%.2f" % [distance_forward, car.speed_kmh])
	if distance_forward < 1.0 or car.forward_speed <= 0.0:
		push_error("Vehicle failed to drive forward. Check wheel-ground contact and engine-force direction.")
		quit(1)
		return

	print("VEHICLE_DRIVE_SMOKE: PASS")
	quit(0)
