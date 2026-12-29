class_name PlayerController
extends CharacterBody3D

## Human-proportioned (1.8m) cross-platform controller for Windows (.exe) & Android (.apk).
## Includes articulated explorer mesh, 36-deg slope limit, and unlocked 360-deg sky look (-75 to +75 deg).

const WALK_SPEED: float = 5.0
const SPRINT_SPEED: float = 9.5
const JUMP_VELOCITY: float = 6.8
const MAX_CLIMB_SLOPE_DEG: float = 36.0

@export var mouse_sensitivity: float = 0.0032

var touch_move: Vector2 = Vector2.ZERO
var touch_sprint: bool = false
var _jump_queued: bool = false
var _cam_pitch: float = -0.04
var _cam_yaw: float = 0.0
var _gait_phase: float = 0.0
var _dragging_look: bool = false

var _camera_pivot: Node3D
var _body_pivot: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _left_arm: Node3D
var _right_arm: Node3D

func _ready() -> void:
	floor_max_angle = deg_to_rad(MAX_CLIMB_SLOPE_DEG)
	floor_snap_length = 0.35
	_build_capsule_collider()
	_build_explorer_rig()
	_build_spring_camera()
	var spawn_y := TerrainMath.sample_height(10.0, 44.0)
	global_position = Vector3(10.0, spawn_y + 0.5, 44.0)

func _build_capsule_collider() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	col.shape = cap
	col.position = Vector3(0.0, 0.9, 0.0)
	add_child(col)

func _build_explorer_rig() -> void:
	_body_pivot = Node3D.new()
	add_child(_body_pivot)

	var jacket := StandardMaterial3D.new()
	jacket.albedo_color = Color(0.56, 0.27, 0.18)
	var pants := StandardMaterial3D.new()
	pants.albedo_color = Color(0.17, 0.20, 0.24)
	var pack_m := StandardMaterial3D.new()
	pack_m.albedo_color = Color(0.36, 0.33, 0.22)
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.85, 0.70, 0.58)
	var hat_m := StandardMaterial3D.new()
	hat_m.albedo_color = Color(0.20, 0.14, 0.10)

	var torso := _part_box(Vector3(0.46, 0.56, 0.26), Vector3(0.0, 1.15, 0.0), jacket)
	_body_pivot.add_child(torso)
	_body_pivot.add_child(_part_box(Vector3(0.36, 0.48, 0.22), Vector3(0.0, 1.21, 0.22), pack_m))

	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	head.mesh = sm
	head.material_override = skin
	head.position = Vector3(0.0, 1.62, 0.0)
	_body_pivot.add_child(head)

	var brim := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.25
	bm.bottom_radius = 0.25
	bm.height = 0.03
	brim.mesh = bm
	brim.material_override = hat_m
	brim.position = Vector3(0.0, 1.72, 0.0)
	_body_pivot.add_child(brim)

	_left_leg = _limb(Vector3(-0.125, 0.86, 0.0), Vector3(0.15, 0.82, 0.16), pants)
	_right_leg = _limb(Vector3(0.125, 0.86, 0.0), Vector3(0.15, 0.82, 0.16), pants)
	_left_arm = _limb(Vector3(-0.29, 1.38, 0.0), Vector3(0.12, 0.58, 0.12), jacket)
	_right_arm = _limb(Vector3(0.29, 1.38, 0.0), Vector3(0.12, 0.58, 0.12), jacket)
	_body_pivot.add_child(_left_leg)
	_body_pivot.add_child(_right_leg)
	_body_pivot.add_child(_left_arm)
	_body_pivot.add_child(_right_arm)

func _part_box(sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi

func _limb(pivot_pos: Vector3, sz: Vector3, mat: Material) -> Node3D:
	var p := Node3D.new()
	p.position = pivot_pos
	p.add_child(_part_box(sz, Vector3(0.0, -sz.y * 0.5, 0.0), mat))
	return p

func _build_spring_camera() -> void:
	_camera_pivot = Node3D.new()
	_camera_pivot.position = Vector3(0.0, 1.65, 0.0)
	_camera_pivot.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)
	add_child(_camera_pivot)

	var arm := SpringArm3D.new()
	arm.spring_length = 6.8
	arm.margin = 0.35
	_camera_pivot.add_child(arm)

	var cam := Camera3D.new()
	cam.current = true
	cam.fov = 60.0
	cam.far = 1200.0
	arm.add_child(cam)

func trigger_jump() -> void:
	_jump_queued = true

func teleport_to(x: float, z: float) -> void:
	global_position = Vector3(x, TerrainMath.sample_height(x, z) + 0.6, z)
	velocity = Vector3.ZERO

func get_yaw() -> float:
	return _cam_yaw

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			_dragging_look = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			_dragging_look = event.pressed
	elif event is InputEventMouseMotion and _dragging_look:
		_cam_yaw -= event.relative.x * mouse_sensitivity
		_cam_pitch = clampf(_cam_pitch - event.relative.y * mouse_sensitivity, deg_to_rad(-75.0), deg_to_rad(75.0))
		_camera_pivot.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)
	elif event is InputEventScreenDrag:
		_cam_yaw -= event.relative.x * mouse_sensitivity * 1.35
		_cam_pitch = clampf(_cam_pitch - event.relative.y * mouse_sensitivity * 1.35, deg_to_rad(-75.0), deg_to_rad(75.0))
		_camera_pivot.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 18.0 * delta

	if (Input.is_action_just_pressed("jump") or _jump_queued) and is_on_floor():
		velocity.y = JUMP_VELOCITY
	_jump_queued = false

	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if touch_move.length() > 0.08:
		input_vec = touch_move.limit_length(1.0)

	var cam_basis := Basis(Vector3.UP, _cam_yaw)
	var forward := -cam_basis.z
	var right := cam_basis.x
	var wish_dir := (right * input_vec.x - forward * input_vec.y)
	if wish_dir.length() > 0.01:
		wish_dir = wish_dir.normalized()

	var sprinting := Input.is_action_pressed("sprint") or touch_sprint
	var target_speed := SPRINT_SPEED if sprinting else WALK_SPEED

	if wish_dir.length() > 0.01:
		velocity.x = lerpf(velocity.x, wish_dir.x * target_speed, delta * 9.0)
		velocity.z = lerpf(velocity.z, wish_dir.z * target_speed, delta * 9.0)
		_body_pivot.rotation.y = lerp_angle(_body_pivot.rotation.y, atan2(wish_dir.x, wish_dir.z) + PI, delta * 10.0)
		_gait_phase += Vector2(velocity.x, velocity.z).length() * delta * 2.1
		var swing := sin(_gait_phase) * 0.6
		_left_leg.rotation.x = swing
		_right_leg.rotation.x = -swing
		_left_arm.rotation.x = -swing * 0.75
		_right_arm.rotation.x = swing * 0.75
	else:
		velocity.x = move_toward(velocity.x, 0.0, delta * 16.0)
		velocity.z = move_toward(velocity.z, 0.0, delta * 16.0)
		_left_leg.rotation.x = lerpf(_left_leg.rotation.x, 0.0, delta * 10.0)
		_right_leg.rotation.x = lerpf(_right_leg.rotation.x, 0.0, delta * 10.0)
		_left_arm.rotation.x = lerpf(_left_arm.rotation.x, 0.0, delta * 10.0)
		_right_arm.rotation.x = lerpf(_right_arm.rotation.x, 0.0, delta * 10.0)

	move_and_slide()
