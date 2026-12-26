extends CharacterBody3D
class_name SanaaPlayer

@export var walk_speed: float = 4.8
@export var sprint_speed: float = 7.2
@export var acceleration: float = 18.0
@export var jump_velocity: float = 5.2

var move_input: Vector2 = Vector2.ZERO
var camera_yaw: float = 0.0
var sprinting: bool = false
var jump_requested: bool = false
var _visual_root: Node3D
var _left_leg: MeshInstance3D
var _right_leg: MeshInstance3D
var _left_arm: MeshInstance3D
var _right_arm: MeshInstance3D
var _anim_clock: float = 0.0

func _ready() -> void:
	name = "SanaaPlayer"
	floor_snap_length = 0.28
	floor_max_angle = deg_to_rad(48.0)
	up_direction = Vector3.UP
	_build_character()

func _build_character() -> void:
	var capsule := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.31
	shape.height = 1.78
	capsule.shape = shape
	capsule.position.y = 0.91
	add_child(capsule)

	_visual_root = Node3D.new()
	_visual_root.name = "PlayerVisual"
	add_child(_visual_root)

	var shirt := _mat(Color(0.18, 0.30, 0.42))
	var trousers := _mat(Color(0.12, 0.15, 0.19))
	var skin := _mat(Color(0.55, 0.36, 0.24))
	var shoes := _mat(Color(0.055, 0.06, 0.07))
	var torso := _mesh_capsule(0.34, 0.76, shirt)
	torso.position = Vector3(0.0, 1.18, 0.0)
	_visual_root.add_child(torso)

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.19
	head_mesh.height = 0.38
	head_mesh.material = skin
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.78, 0.0)
	_visual_root.add_child(head)

	_left_leg = _mesh_capsule(0.115, 0.72, trousers)
	_left_leg.position = Vector3(-0.14, 0.48, 0.0)
	_visual_root.add_child(_left_leg)
	_right_leg = _mesh_capsule(0.115, 0.72, trousers)
	_right_leg.position = Vector3(0.14, 0.48, 0.0)
	_visual_root.add_child(_right_leg)

	_left_arm = _mesh_capsule(0.09, 0.66, skin)
	_left_arm.position = Vector3(-0.40, 1.20, 0.0)
	_left_arm.rotation.z = deg_to_rad(-9.0)
	_visual_root.add_child(_left_arm)
	_right_arm = _mesh_capsule(0.09, 0.66, skin)
	_right_arm.position = Vector3(0.40, 1.20, 0.0)
	_right_arm.rotation.z = deg_to_rad(9.0)
	_visual_root.add_child(_right_arm)

	var shoe_l := _mesh_box(Vector3(0.20, 0.12, 0.34), shoes)
	shoe_l.position = Vector3(-0.14, 0.12, 0.055)
	_visual_root.add_child(shoe_l)
	var shoe_r := _mesh_box(Vector3(0.20, 0.12, 0.34), shoes)
	shoe_r.position = Vector3(0.14, 0.12, 0.055)
	_visual_root.add_child(shoe_r)

func _physics_process(delta: float) -> void:
	var input_vec := move_input.limit_length(1.0)
	var forward := Vector3(sin(camera_yaw), 0.0, cos(camera_yaw))
	var right := Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw))
	var direction := (right * input_vec.x - forward * input_vec.y).normalized()
	var target_speed := sprint_speed if sprinting else walk_speed
	var target_velocity := direction * target_speed
	velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)

	if not is_on_floor():
		velocity.y -= float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * delta
	elif velocity.y < 0.0:
		velocity.y = -0.15

	if jump_requested and is_on_floor():
		velocity.y = jump_velocity
	jump_requested = false

	if direction.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), minf(1.0, delta * 12.0))

	move_and_slide()
	_animate_movement(delta, input_vec.length())

func _animate_movement(delta: float, amount: float) -> void:
	_anim_clock += delta * (9.0 if amount > 0.1 else 2.0)
	var swing := sin(_anim_clock) * 0.48 * clampf(amount, 0.0, 1.0)
	_left_leg.rotation.x = swing
	_right_leg.rotation.x = -swing
	_left_arm.rotation.x = -swing * 0.72
	_right_arm.rotation.x = swing * 0.72
	_visual_root.position.y = absf(sin(_anim_clock * 2.0)) * 0.035 * amount

func _mesh_capsule(radius: float, height: float, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.material = material
	node.mesh = mesh
	return node

func _mesh_box(size: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	node.mesh = mesh
	return node

func _mat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	material.metallic = 0.0
	return material
