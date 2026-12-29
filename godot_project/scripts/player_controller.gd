class_name PlayerController
extends CharacterBody3D

## Soft, realistic human-like articulated female explorer (1.72m).
## Features:
## - Blinking eyelids, cheek blush, swaying 2-segment spring ponytail, skirt/tunic hem flair
## - Exertion breathing, idle weight-shift contrapposto, smooth camera-tracked head gaze
## - Slope-aware lean, corner banking, heel-to-toe ankles, wrists/hands, footstep dust/splashes
## - Full movement suite: Idle, Walk, Jog, Sprint, Crouch, Crouch-Walk, Jump/Fall/Land,
##   Dodge Roll (E), Shallow Wading, Treading Water, Freestyle Swim, Fast Swim & Dive (C in water)
## - Real RigidBody3D pushing + global player_world_pos shader broadcast for soft foliage parting

const WALK_SPEED: float = 5.0
const SPRINT_SPEED: float = 9.4
const CROUCH_SPEED: float = 2.6
const WADE_SPEED: float = 3.5
const SWIM_SPEED: float = 4.3
const SWIM_SPRINT_SPEED: float = 6.0
const DODGE_SPEED: float = 11.2
const DODGE_DURATION: float = 0.58
const JUMP_VELOCITY: float = 7.0
const MAX_CLIMB_SLOPE_DEG: float = 38.0
const SWIM_ENTER_DEPTH: float = 0.78
const WADE_ENTER_DEPTH: float = 0.18

@export var mouse_sensitivity: float = 0.0032
@export var model_library_path: NodePath

var _external_model_root: Node3D = null
var _external_anim: AnimationPlayer = null

var touch_move: Vector2 = Vector2.ZERO
var touch_sprint: bool = false
var touch_crouch: bool = false

var _jump_queued: bool = false
var _dodge_queued: bool = false
var _crouch_toggled: bool = false
var _is_crouching: bool = false
var _is_wading: bool = false
var _is_swimming: bool = false
var _dodge_timer: float = 0.0
var _dodge_cooldown: float = 0.0
var _dodge_dir: Vector3 = Vector3.FORWARD

var _was_on_floor: bool = true
var _prev_vel_y: float = 0.0
var _land_absorb: float = 0.0
var _exertion: float = 0.0
var _blink_timer: float = 3.2
var _blink_amt: float = 0.0
var _anim_state: String = "Idle"

var _cam_pitch: float = -0.05
var _cam_yaw: float = -0.68
var _gait_phase: float = 0.0
var _prev_step_sign: float = 1.0
var _idle_time: float = 0.0
var _dragging_look: bool = false
var _body_yaw: float = -0.68
var _prev_body_yaw: float = -0.68
var _turn_bank: float = 0.0

# Soft secondary spring motion for 2-segment ponytail
var _pony_vel: float = 0.0
var _pony_angle: float = 0.14
var _pony_lower_angle: float = 0.10

var _col_shape: CollisionShape3D
var _cap_shape: CapsuleShape3D
var _camera_pivot: Node3D
var _spring_arm: SpringArm3D
var _ripple_ring: MeshInstance3D
var _step_fx: CPUParticles3D
var _splash_fx: CPUParticles3D

# Articulated female rig pivots
var _hips_pivot: Node3D
var _hem_pivot: Node3D
var _torso_pivot: Node3D
var _neck_pivot: Node3D
var _head_pivot: Node3D
var _l_lid: MeshInstance3D
var _r_lid: MeshInstance3D
var _pony_upper: Node3D
var _pony_lower: Node3D
var _l_shoulder: Node3D
var _l_elbow: Node3D
var _l_wrist: Node3D
var _r_shoulder: Node3D
var _r_elbow: Node3D
var _r_wrist: Node3D
var _l_hip: Node3D
var _l_knee: Node3D
var _l_ankle: Node3D
var _r_hip: Node3D
var _r_knee: Node3D
var _r_ankle: Node3D

func _ready() -> void:
	floor_max_angle = deg_to_rad(MAX_CLIMB_SLOPE_DEG)
	floor_snap_length = 0.35
	_build_capsule_collider()
	_build_female_explorer_rig()
	_try_mount_real_character_model()
	_build_fx()
	_build_spring_camera()
	var spawn_y := TerrainMath.sample_height(TerrainMath.SPAWN_X, TerrainMath.SPAWN_Z)
	global_position = Vector3(TerrainMath.SPAWN_X, spawn_y + 0.5, TerrainMath.SPAWN_Z)

func _try_mount_real_character_model() -> void:
	var lib: ModelLibrary = null
	if not model_library_path.is_empty():
		lib = get_node_or_null(model_library_path) as ModelLibrary
	if lib == null:
		lib = get_parent().get_node_or_null("ModelLibrary") as ModelLibrary
	if lib == null:
		return
	var scene := lib.load_character_scene("explorer")
	if scene == null:
		return
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return
	_external_model_root = inst
	add_child(_external_model_root)
	_external_anim = _find_anim_player(inst)
	# Hide procedural fallback mesh when a real rigged GLB character is installed
	_hips_pivot.visible = false

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found:
			return found
	return null

func _build_capsule_collider() -> void:
	_col_shape = CollisionShape3D.new()
	_cap_shape = CapsuleShape3D.new()
	_cap_shape.radius = 0.30
	_cap_shape.height = 1.72
	_col_shape.shape = _cap_shape
	_col_shape.position = Vector3(0.0, 0.86, 0.0)
	add_child(_col_shape)

func _mat(col: Color, rough: float = 0.72, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _capsule(r: float, h: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r; cm.height = h; cm.radial_segments = 14; cm.rings = 6
	mi.mesh = cm; mi.material_override = mat; mi.position = pos; mi.rotation_degrees = rot_deg
	return mi

func _sphere(scale_v: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5; sm.height = 1.0; sm.radial_segments = 16; sm.rings = 10
	mi.mesh = sm; mi.material_override = mat; mi.scale = scale_v; mi.position = pos; mi.rotation_degrees = rot_deg
	return mi

func _taper(r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top; cm.bottom_radius = r_bot; cm.height = h; cm.radial_segments = 16
	mi.mesh = cm; mi.material_override = mat; mi.position = pos
	return mi

func _build_female_explorer_rig() -> void:
	var skin := _mat(Color(0.90, 0.74, 0.63), 0.56)
	var blush := _mat(Color(0.88, 0.58, 0.54), 0.62)
	var hair := _mat(Color(0.24, 0.14, 0.09), 0.58)
	var hair_band := _mat(Color(0.88, 0.68, 0.24), 0.40, 0.40)
	var tunic := _mat(Color(0.18, 0.46, 0.45), 0.74)
	var tunic_trim := _mat(Color(0.84, 0.78, 0.66), 0.78)
	var pants := _mat(Color(0.17, 0.19, 0.24), 0.80)
	var leather := _mat(Color(0.36, 0.21, 0.13), 0.66)
	var brass := _mat(Color(0.82, 0.66, 0.30), 0.30, 0.74)
	var eye_white := _mat(Color(0.97, 0.97, 0.96), 0.28)
	var eye_iris := _mat(Color(0.16, 0.28, 0.22), 0.22)
	var lips := _mat(Color(0.76, 0.40, 0.38), 0.44)

	_hips_pivot = Node3D.new(); _hips_pivot.name = "Hips"; _hips_pivot.position = Vector3(0.0, 0.88, 0.0)
	add_child(_hips_pivot)

	# Contoured pelvis & belt
	_hips_pivot.add_child(_sphere(Vector3(0.31, 0.175, 0.225), Vector3.ZERO, pants))
	_hips_pivot.add_child(_taper(0.132, 0.148, 0.055, Vector3(0.0, 0.09, 0.0), leather))
	var buckle := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.055, 0.044, 0.025)
	buckle.mesh = bm; buckle.material_override = brass; buckle.position = Vector3(0.0, 0.09, -0.142)
	_hips_pivot.add_child(buckle)
	# Side leather pouch & canteen
	var pouch := MeshInstance3D.new()
	var pm := BoxMesh.new(); pm.size = Vector3(0.075, 0.095, 0.062)
	pouch.mesh = pm; pouch.material_override = leather; pouch.position = Vector3(0.158, 0.04, 0.03)
	_hips_pivot.add_child(pouch)
	_hips_pivot.add_child(_taper(0.034, 0.036, 0.11, Vector3(-0.16, 0.02, 0.04), brass))

	# Soft flowing tunic hem flair
	_hem_pivot = Node3D.new(); _hem_pivot.position = Vector3(0.0, 0.08, 0.0)
	_hips_pivot.add_child(_hem_pivot)
	_hem_pivot.add_child(_taper(0.134, 0.178, 0.18, Vector3(0.0, -0.075, 0.0), tunic))
	_hem_pivot.add_child(_taper(0.175, 0.180, 0.025, Vector3(0.0, -0.16, 0.0), tunic_trim))

	# Torso (waist -> ribcage/bust -> sloped shoulders)
	_torso_pivot = Node3D.new(); _torso_pivot.position = Vector3(0.0, 0.10, 0.0)
	_hips_pivot.add_child(_torso_pivot)
	_torso_pivot.add_child(_taper(0.118, 0.130, 0.16, Vector3(0.0, 0.08, 0.0), tunic))
	_torso_pivot.add_child(_sphere(Vector3(0.285, 0.24, 0.205), Vector3(0.0, 0.24, 0.0), tunic))
	_torso_pivot.add_child(_sphere(Vector3(0.132, 0.122, 0.132), Vector3(-0.062, 0.245, -0.056), tunic))
	_torso_pivot.add_child(_sphere(Vector3(0.132, 0.122, 0.132), Vector3(0.062, 0.245, -0.056), tunic))
	_torso_pivot.add_child(_sphere(Vector3(0.365, 0.112, 0.162), Vector3(0.0, 0.352, 0.0), tunic))
	_torso_pivot.add_child(_taper(0.068, 0.095, 0.055, Vector3(0.0, 0.398, 0.0), tunic_trim))

	# Compact leather daypack & rolled blanket
	_torso_pivot.add_child(_sphere(Vector3(0.24, 0.30, 0.13), Vector3(0.0, 0.24, 0.136), leather))
	_torso_pivot.add_child(_capsule(0.042, 0.22, Vector3(0.0, 0.40, 0.136), tunic_trim, Vector3(0.0, 0.0, 90.0)))

	# Neck & Sculpted Head (facing -Z)
	_neck_pivot = Node3D.new(); _neck_pivot.position = Vector3(0.0, 0.40, 0.0)
	_torso_pivot.add_child(_neck_pivot)
	_neck_pivot.add_child(_taper(0.046, 0.054, 0.10, Vector3(0.0, 0.045, 0.0), skin))

	_head_pivot = Node3D.new(); _head_pivot.position = Vector3(0.0, 0.09, 0.0)
	_neck_pivot.add_child(_head_pivot)
	_head_pivot.add_child(_sphere(Vector3(0.186, 0.222, 0.206), Vector3(0.0, 0.105, -0.005), skin))
	_head_pivot.add_child(_sphere(Vector3(0.136, 0.102, 0.142), Vector3(0.0, 0.045, -0.025), skin))
	_head_pivot.add_child(_sphere(Vector3(0.028, 0.042, 0.040), Vector3(0.0, 0.088, -0.105), skin))
	_head_pivot.add_child(_sphere(Vector3(0.048, 0.018, 0.022), Vector3(0.0, 0.048, -0.094), lips))

	# Eyes, brows, cheek blush, blinking eyelids
	for sx in [-1.0, 1.0]:
		_head_pivot.add_child(_sphere(Vector3(0.032, 0.024, 0.020), Vector3(sx * 0.038, 0.112, -0.093), eye_white))
		_head_pivot.add_child(_sphere(Vector3(0.018, 0.020, 0.016), Vector3(sx * 0.038, 0.112, -0.100), eye_iris))
		_head_pivot.add_child(_sphere(Vector3(0.036, 0.020, 0.014), Vector3(sx * 0.056, 0.078, -0.078), blush))
		_head_pivot.add_child(_capsule(0.006, 0.038, Vector3(sx * 0.038, 0.134, -0.095), hair, Vector3(0.0, 0.0, 90.0 - sx * 8.0)))
	_l_lid = _sphere(Vector3(0.035, 0.004, 0.024), Vector3(-0.038, 0.122, -0.096), skin)
	_r_lid = _sphere(Vector3(0.035, 0.004, 0.024), Vector3(0.038, 0.122, -0.096), skin)
	_head_pivot.add_child(_l_lid)
	_head_pivot.add_child(_r_lid)

	# Hair crown + soft cheek-framing strands
	_head_pivot.add_child(_sphere(Vector3(0.206, 0.196, 0.218), Vector3(0.0, 0.134, 0.012), hair))
	_head_pivot.add_child(_sphere(Vector3(0.088, 0.125, 0.096), Vector3(-0.080, 0.105, -0.052), hair, Vector3(0.0, 0.0, 18.0)))
	_head_pivot.add_child(_sphere(Vector3(0.088, 0.125, 0.096), Vector3(0.080, 0.105, -0.052), hair, Vector3(0.0, 0.0, -18.0)))

	# 2-segment spring-physics flowing ponytail
	_pony_upper = Node3D.new(); _pony_upper.position = Vector3(0.0, 0.135, 0.108)
	_head_pivot.add_child(_pony_upper)
	_pony_upper.add_child(_sphere(Vector3(0.064, 0.052, 0.052), Vector3.ZERO, hair_band))
	_pony_upper.add_child(_capsule(0.044, 0.22, Vector3(0.0, -0.095, 0.050), hair, Vector3(24.0, 0.0, 0.0)))

	_pony_lower = Node3D.new(); _pony_lower.position = Vector3(0.0, -0.18, 0.085)
	_pony_upper.add_child(_pony_lower)
	_pony_lower.add_child(_capsule(0.030, 0.22, Vector3(0.0, -0.09, 0.025), hair, Vector3(12.0, 0.0, 0.0)))

	# Arms: Shoulder -> Elbow -> Wrist -> Hand
	_l_shoulder = _build_arm(-0.178, tunic, skin)
	_r_shoulder = _build_arm(0.178, tunic, skin)
	_l_elbow = _l_shoulder.get_node("Elbow") as Node3D
	_r_elbow = _r_shoulder.get_node("Elbow") as Node3D
	_l_wrist = _l_elbow.get_node("Wrist") as Node3D
	_r_wrist = _r_elbow.get_node("Wrist") as Node3D
	_torso_pivot.add_child(_l_shoulder)
	_torso_pivot.add_child(_r_shoulder)

	# Legs: Hip -> Knee -> Ankle -> Boot
	_l_hip = _build_leg(-0.088, pants, leather)
	_r_hip = _build_leg(0.088, pants, leather)
	_l_knee = _l_hip.get_node("Knee") as Node3D
	_r_knee = _r_hip.get_node("Knee") as Node3D
	_l_ankle = _l_knee.get_node("Ankle") as Node3D
	_r_ankle = _r_knee.get_node("Ankle") as Node3D
	_hips_pivot.add_child(_l_hip)
	_hips_pivot.add_child(_r_hip)

func _build_arm(x_off: float, sleeve_mat: Material, skin_mat: Material) -> Node3D:
	var sh := Node3D.new(); sh.position = Vector3(x_off, 0.34, 0.0)
	sh.add_child(_sphere(Vector3(0.090, 0.090, 0.090), Vector3.ZERO, sleeve_mat))
	sh.add_child(_capsule(0.038, 0.26, Vector3(0.0, -0.13, 0.0), sleeve_mat))
	var elbow := Node3D.new(); elbow.name = "Elbow"; elbow.position = Vector3(0.0, -0.25, 0.0)
	sh.add_child(elbow)
	elbow.add_child(_capsule(0.031, 0.22, Vector3(0.0, -0.105, 0.0), skin_mat))
	var wrist := Node3D.new(); wrist.name = "Wrist"; wrist.position = Vector3(0.0, -0.21, 0.0)
	elbow.add_child(wrist)
	wrist.add_child(_sphere(Vector3(0.056, 0.082, 0.040), Vector3(0.0, -0.038, 0.0), skin_mat))
	return sh

func _build_leg(x_off: float, pants_mat: Material, boot_mat: Material) -> Node3D:
	var hip := Node3D.new(); hip.position = Vector3(x_off, -0.02, 0.0)
	hip.add_child(_capsule(0.068, 0.42, Vector3(0.0, -0.21, 0.0), pants_mat))
	var knee := Node3D.new(); knee.name = "Knee"; knee.position = Vector3(0.0, -0.42, 0.0)
	hip.add_child(knee)
	knee.add_child(_sphere(Vector3(0.11, 0.11, 0.11), Vector3.ZERO, pants_mat))
	knee.add_child(_capsule(0.052, 0.36, Vector3(0.0, -0.18, 0.0), pants_mat))
	var ankle := Node3D.new(); ankle.name = "Ankle"; ankle.position = Vector3(0.0, -0.37, 0.0)
	knee.add_child(ankle)
	ankle.add_child(_taper(0.050, 0.056, 0.11, Vector3(0.0, -0.015, 0.0), boot_mat))
	ankle.add_child(_sphere(Vector3(0.102, 0.084, 0.225), Vector3(0.0, -0.062, -0.054), boot_mat))
	return hip

func _build_fx() -> void:
	# Water surface ripple ring
	_ripple_ring = MeshInstance3D.new()
	var torus := TorusMesh.new(); torus.inner_radius = 0.55; torus.outer_radius = 0.72; torus.rings = 24; torus.ring_segments = 10
	_ripple_ring.mesh = torus
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.88, 0.96, 1.0, 0.38)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ripple_ring.material_override = rm
	_ripple_ring.visible = false; _ripple_ring.top_level = true
	add_child(_ripple_ring)

	# Footstep dust puffs
	_step_fx = CPUParticles3D.new()
	_step_fx.one_shot = true; _step_fx.emitting = false; _step_fx.amount = 8; _step_fx.lifetime = 0.55
	_step_fx.direction = Vector3(0.0, 1.0, 0.0); _step_fx.spread = 55.0
	_step_fx.initial_velocity_min = 0.6; _step_fx.initial_velocity_max = 1.6
	_step_fx.gravity = Vector3(0.0, -1.8, 0.0)
	var dmesh := SphereMesh.new(); dmesh.radius = 0.08; dmesh.height = 0.14
	var dm := StandardMaterial3D.new(); dm.albedo_color = Color(0.80, 0.76, 0.66, 0.45); dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmesh.material = dm; _step_fx.mesh = dmesh
	add_child(_step_fx)

	# Water splash droplets
	_splash_fx = CPUParticles3D.new()
	_splash_fx.one_shot = true; _splash_fx.emitting = false; _splash_fx.amount = 14; _splash_fx.lifetime = 0.65
	_splash_fx.direction = Vector3(0.0, 1.0, 0.0); _splash_fx.spread = 65.0
	_splash_fx.initial_velocity_min = 1.4; _splash_fx.initial_velocity_max = 3.2
	var smesh := SphereMesh.new(); smesh.radius = 0.05; smesh.height = 0.09
	var smat := StandardMaterial3D.new(); smat.albedo_color = Color(0.84, 0.95, 1.0, 0.72); smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smesh.material = smat; _splash_fx.mesh = smesh
	add_child(_splash_fx)

func _build_spring_camera() -> void:
	_camera_pivot = Node3D.new()
	_camera_pivot.position = Vector3(0.0, 1.56, 0.0)
	_camera_pivot.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)
	add_child(_camera_pivot)

	_spring_arm = SpringArm3D.new()
	_spring_arm.spring_length = 5.2
	_spring_arm.margin = 0.32
	_camera_pivot.add_child(_spring_arm)

	var cam := Camera3D.new()
	cam.current = true; cam.fov = 58.0; cam.far = 1400.0
	_spring_arm.add_child(cam)

func trigger_jump() -> void:
	_jump_queued = true

func toggle_crouch() -> void:
	_crouch_toggled = not _crouch_toggled

func trigger_dodge() -> void:
	_dodge_queued = true

func teleport_to(x: float, z: float) -> void:
	var ty := TerrainMath.sample_height(x, z)
	var surf := TerrainMath.water_surface_y_at(x, z)
	var target_y := maxf(ty + 0.5, surf - 1.05 if TerrainMath.water_depth_at(x, z) >= SWIM_ENTER_DEPTH else ty + 0.5)
	global_position = Vector3(x, target_y, z)
	velocity = Vector3.ZERO

func get_yaw() -> float:
	return _cam_yaw

func get_anim_state() -> String:
	return _anim_state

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
	_idle_time += delta
	_dodge_cooldown = maxf(0.0, _dodge_cooldown - delta)

	# Keep player safely above heightfield while async terrain loads
	var ground_y := TerrainMath.sample_height(global_position.x, global_position.z)
	if global_position.y < ground_y - 2.0:
		global_position.y = ground_y + 0.5
		velocity.y = 0.0

	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if touch_move.length() > 0.08:
		input_vec = touch_move.limit_length(1.0)

	var cam_basis := Basis(Vector3.UP, _cam_yaw)
	var wish_dir := (cam_basis.x * input_vec.x - (-cam_basis.z) * input_vec.y)
	var has_move := wish_dir.length() > 0.05
	if has_move:
		wish_dir = wish_dir.normalized()

	var sprinting := Input.is_action_pressed("sprint") or touch_sprint
	var wants_crouch := Input.is_action_pressed("crouch") or touch_crouch or _crouch_toggled
	var wants_dodge := Input.is_action_just_pressed("dodge") or _dodge_queued
	_dodge_queued = false

	var w_depth := TerrainMath.water_depth_at(global_position.x, global_position.z)
	var w_surf := TerrainMath.water_surface_y_at(global_position.x, global_position.z)
	_is_swimming = w_depth >= SWIM_ENTER_DEPTH
	_is_wading = not _is_swimming and w_depth >= WADE_ENTER_DEPTH

	# Dodge roll trigger on dry ground/wading
	if wants_dodge and not _is_swimming and is_on_floor() and _dodge_cooldown <= 0.0:
		_dodge_timer = DODGE_DURATION
		_dodge_cooldown = 0.95
		_dodge_dir = wish_dir if has_move else -Basis(Vector3.UP, _body_yaw).z
		_body_yaw = atan2(_dodge_dir.x, _dodge_dir.z) + PI
		_exertion = clampf(_exertion + 0.42, 0.0, 1.0)

	_prev_vel_y = velocity.y
	if _dodge_timer > 0.0:
		_dodge_timer = maxf(0.0, _dodge_timer - delta)
		velocity.x = _dodge_dir.x * DODGE_SPEED
		velocity.z = _dodge_dir.z * DODGE_SPEED
		velocity.y -= 18.5 * delta
	elif _is_swimming:
		_is_crouching = false
		_crouch_toggled = false
		var swim_speed := SWIM_SPRINT_SPEED if sprinting else SWIM_SPEED
		if has_move:
			velocity.x = lerpf(velocity.x, wish_dir.x * swim_speed, delta * 5.2)
			velocity.z = lerpf(velocity.z, wish_dir.z * swim_speed, delta * 5.2)
			_body_yaw = lerp_angle(_body_yaw, atan2(wish_dir.x, wish_dir.z) + PI, delta * 6.5)
			_exertion = clampf(_exertion + delta * (0.28 if sprinting else 0.12), 0.0, 1.0)
		else:
			velocity.x = move_toward(velocity.x, 0.0, delta * 8.0)
			velocity.z = move_toward(velocity.z, 0.0, delta * 8.0)

		var dive_offset := -0.95 if wants_crouch else 0.0
		var target_y := maxf(ground_y + 0.25, w_surf - 1.18 + dive_offset + sin(_idle_time * 2.1) * 0.05)
		velocity.y = (target_y - global_position.y) * 5.2
		if Input.is_action_just_pressed("jump") or _jump_queued:
			velocity.y = 3.4
		_jump_queued = false
	else:
		_is_crouching = wants_crouch
		if not is_on_floor():
			velocity.y -= 18.5 * delta
		elif not _was_on_floor:
			_land_absorb = clampf(absf(_prev_vel_y) / 14.0, 0.18, 0.42)
			if _step_fx:
				_step_fx.global_position = global_position + Vector3(0.0, 0.08, 0.0)
				_step_fx.restart()

		if (Input.is_action_just_pressed("jump") or _jump_queued) and is_on_floor():
			_is_crouching = false; _crouch_toggled = false
			velocity.y = JUMP_VELOCITY
			_exertion = clampf(_exertion + 0.18, 0.0, 1.0)
		_jump_queued = false

		var target_speed := CROUCH_SPEED if _is_crouching else (WADE_SPEED if _is_wading else (SPRINT_SPEED if sprinting else WALK_SPEED))
		if has_move:
			velocity.x = lerpf(velocity.x, wish_dir.x * target_speed, delta * 9.5)
			velocity.z = lerpf(velocity.z, wish_dir.z * target_speed, delta * 9.5)
			_body_yaw = lerp_angle(_body_yaw, atan2(wish_dir.x, wish_dir.z) + PI, delta * 10.5)
			if sprinting:
				_exertion = clampf(_exertion + delta * 0.22, 0.0, 1.0)
		else:
			velocity.x = move_toward(velocity.x, 0.0, delta * 16.0)
			velocity.z = move_toward(velocity.z, 0.0, delta * 16.0)

	if not sprinting and not (_is_swimming and has_move):
		_exertion = maxf(0.0, _exertion - delta * 0.16)

	_was_on_floor = is_on_floor()
	move_and_slide()

	# Push any RigidBody3D physics props (river stones, pinecones, floating driftwood)
	var h_vel := Vector3(velocity.x, 0.0, velocity.z)
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is RigidBody3D:
			var rb := collider as RigidBody3D
			var push_dir := -col.get_normal()
			push_dir.y = 0.08
			var push_strength := clampf(h_vel.length() * 1.1, 1.5, 8.5)
			rb.apply_central_impulse(push_dir.normalized() * push_strength)

	# Broadcast live player world position so soft grass/ferns/wildflowers bend away
	RenderingServer.global_shader_parameter_set("player_world_pos", global_position)

	# Smoothly adjust capsule collider & camera pivot height
	var cap_h := 1.04 if _dodge_timer > 0.0 else (1.12 if _is_crouching else 1.72)
	_cap_shape.height = lerpf(_cap_shape.height, cap_h, delta * 11.0)
	_col_shape.position.y = _cap_shape.height * 0.5
	var target_cam_y := 1.06 if _is_crouching else (1.42 if _is_swimming else 1.56)
	_camera_pivot.position.y = lerpf(_camera_pivot.position.y, target_cam_y, delta * 8.0)

	_land_absorb = maxf(0.0, _land_absorb - delta)
	_update_human_details_and_animations(delta, h_vel.length(), sprinting, w_surf, wants_crouch)

func _update_human_details_and_animations(delta: float, h_speed: float, sprinting: bool, water_y: float, wants_crouch: bool) -> void:
	# Corner banking lean from yaw rate
	var yaw_rate := wrapf(_body_yaw - _prev_body_yaw, -PI, PI) / maxf(0.001, delta)
	_prev_body_yaw = _body_yaw
	_turn_bank = lerpf(_turn_bank, clampf(yaw_rate * 0.032 * (h_speed / 8.0), -0.18, 0.18), delta * 7.5)

	# Slope-aware uphill/downhill lean
	var slope_lean := 0.0
	if is_on_floor() and h_speed > 0.5 and not _is_swimming:
		var gn := get_floor_normal()
		var fwd := -Basis(Vector3.UP, _body_yaw).z
		slope_lean = clampf(gn.dot(fwd) * 0.45, -0.22, 0.22)

	# Natural eyelid blinking
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(2.8, 5.4)
		_blink_amt = 1.0
	_blink_amt = maxf(0.0, _blink_amt - delta * 6.5)
	var lid_sy := lerpf(0.004, 0.028, sin(_blink_amt * PI))
	_l_lid.scale.y = lid_sy
	_r_lid.scale.y = lid_sy

	# Head look tracking toward camera gaze (natural anatomical limits)
	var gaze_yaw := clampf(wrapf(_cam_yaw - _body_yaw, -PI, PI), -0.88, 0.88)
	var gaze_pitch := clampf(_cam_pitch * 0.45, -0.45, 0.45)

	# Swim surface ripple ring
	if _ripple_ring:
		_ripple_ring.visible = _is_swimming or _is_wading
		if _ripple_ring.visible:
			var r_scale := 0.8 + fposmod(_idle_time * (1.05 if h_speed > 0.5 else 0.5), 1.0) * 1.45
			_ripple_ring.global_position = Vector3(global_position.x, water_y + 0.03, global_position.z)
			_ripple_ring.scale = Vector3(r_scale, 0.22, r_scale)

	var breath_freq := 1.85 + _exertion * 2.2
	var breath := sin(_idle_time * breath_freq)
	var breath_amp := 0.022 + _exertion * 0.048

	var spd_blend := delta * 10.5
	var hip_y := 0.88
	var hip_rx := 0.0
	var hip_rz := _turn_bank
	var torso_rx := slope_lean + breath * breath_amp
	var torso_ry := 0.0
	var head_rx := gaze_pitch
	var l_hip_rx := 0.0; var l_knee_rx := 0.0; var l_ank_rx := 0.0
	var r_hip_rx := 0.0; var r_knee_rx := 0.0; var r_ank_rx := 0.0
	var l_sh_rx := 0.0; var l_sh_rz := 0.09; var l_el_rx := 0.16; var l_wr_rx := 0.0
	var r_sh_rx := 0.0; var r_sh_rz := -0.09; var r_el_rx := 0.16; var r_wr_rx := 0.0
	var target_pony := 0.12 + h_speed * 0.045

	if _dodge_timer > 0.0:
		_anim_state = "Dodge Roll"
		var prog := 1.0 - (_dodge_timer / DODGE_DURATION)
		hip_y = 0.58 + sin(prog * PI) * 0.22
		hip_rx = -prog * TAU # full forward athletic tuck roll
		l_hip_rx = 1.1; l_knee_rx = -1.75
		r_hip_rx = 1.1; r_knee_rx = -1.75
		l_sh_rx = 0.9; l_el_rx = 1.25
		r_sh_rx = 0.9; r_el_rx = 1.25
		target_pony = 1.1
	elif _is_swimming:
		if wants_crouch:
			_anim_state = "Diving"
		elif h_speed > 0.55:
			_anim_state = "Fast Swim" if sprinting else "Swimming"
		else:
			_anim_state = "Treading Water"

		if h_speed > 0.55:
			_gait_phase += delta * (4.6 if sprinting else 3.4)
			hip_y = 0.96 + sin(_gait_phase * 2.0) * 0.05
			hip_rx = -1.36 if wants_crouch else -1.24
			torso_ry = sin(_gait_phase) * 0.24
			head_rx = 0.95 + (0.0 if wants_crouch else 0.05)
			l_sh_rx = _gait_phase
			r_sh_rx = _gait_phase + PI
			l_sh_rz = 0.22 + absf(sin(_gait_phase)) * 0.20
			r_sh_rz = -0.22 - absf(sin(_gait_phase + PI)) * 0.20
			l_el_rx = 0.35 + maxf(0.0, cos(_gait_phase)) * 0.65
			r_el_rx = 0.35 + maxf(0.0, cos(_gait_phase + PI)) * 0.65
			var kick := sin(_gait_phase * 3.0) * 0.36
			l_hip_rx = kick; r_hip_rx = -kick
			l_knee_rx = -0.18 - maxf(0.0, -kick) * 0.45
			r_knee_rx = -0.18 - maxf(0.0, kick) * 0.45
			l_ank_rx = -0.25; r_ank_rx = -0.25
			target_pony = 0.68 + sin(_gait_phase * 2.0) * 0.16
		else:
			_gait_phase += delta * 2.4
			hip_y = 0.94 + sin(_gait_phase) * 0.06
			hip_rx = -0.14; head_rx = 0.14
			l_sh_rz = 0.62 + sin(_gait_phase) * 0.28
			r_sh_rz = -0.62 - sin(_gait_phase) * 0.28
			l_sh_rx = 0.35 + cos(_gait_phase) * 0.22
			r_sh_rx = 0.35 - cos(_gait_phase) * 0.22
			l_el_rx = 0.55; r_el_rx = 0.55
			l_hip_rx = 0.35 + sin(_gait_phase) * 0.26
			r_hip_rx = 0.35 - sin(_gait_phase) * 0.26
			l_knee_rx = -0.52; r_knee_rx = -0.52
			target_pony = 0.24
	elif not is_on_floor():
		_anim_state = "Jumping" if velocity.y > 0.2 else "Falling"
		hip_y = 0.90
		torso_rx = -0.18 if velocity.y > 0.0 else -0.06
		l_hip_rx = 0.58 if velocity.y > 0.0 else 0.26
		l_knee_rx = -0.92 if velocity.y > 0.0 else -0.45
		r_hip_rx = -0.22 if velocity.y > 0.0 else -0.08
		r_knee_rx = -0.35
		l_sh_rx = 0.45 if velocity.y > 0.0 else 0.85
		r_sh_rx = 0.45 if velocity.y > 0.0 else 0.85
		l_sh_rz = 0.38; r_sh_rz = -0.38
		l_el_rx = 0.48; r_el_rx = 0.48
		target_pony = 0.62 if velocity.y > 0.0 else 1.05
	elif _is_crouching:
		if h_speed > 0.35:
			_anim_state = "Crouch Walk"
			_gait_phase += h_speed * delta * 3.1
			var s := sin(_gait_phase)
			hip_y = 0.54 + absf(cos(_gait_phase)) * 0.04
			hip_rz += s * 0.04
			torso_rx = -0.46; head_rx = 0.38 + gaze_pitch
			l_hip_rx = 0.72 + s * 0.42; r_hip_rx = 0.72 - s * 0.42
			l_knee_rx = -1.10 - maxf(0.0, s) * 0.35; r_knee_rx = -1.10 - maxf(0.0, -s) * 0.35
			l_ank_rx = 0.35; r_ank_rx = 0.35
			l_sh_rx = 0.28 - s * 0.28; r_sh_rx = 0.28 + s * 0.28
			l_el_rx = 0.72; r_el_rx = 0.72
			target_pony = 0.46 + absf(s) * 0.14
		else:
			_anim_state = "Crouching"
			hip_y = 0.52 + breath * 0.015
			torso_rx = -0.48 + breath * 0.02; head_rx = 0.42 + gaze_pitch
			l_hip_rx = 0.86; r_hip_rx = 0.72
			l_knee_rx = -1.32; r_knee_rx = -1.18
			l_ank_rx = 0.42; r_ank_rx = 0.38
			l_sh_rx = 0.36; r_sh_rx = 0.36
			l_el_rx = 0.78; r_el_rx = 0.78
			target_pony = 0.42
	elif h_speed > 0.40:
		_anim_state = "Wading" if _is_wading else ("Sprinting" if sprinting else ("Jogging" if h_speed > 5.8 else "Walking"))
		var step_mul := 1.85 if sprinting else (2.4 if _is_wading else 2.25)
		_gait_phase += h_speed * delta * step_mul
		var s := sin(_gait_phase)

		# Trigger subtle footstep dust or water splash right on foot plant
		if signf(s) != _prev_step_sign and absf(s) > 0.15:
			_prev_step_sign = signf(s)
			if _is_wading and _splash_fx:
				_splash_fx.global_position = global_position + Vector3(0.0, 0.18, 0.0)
				_splash_fx.restart()
			elif not _is_wading and _step_fx and sprinting:
				_step_fx.global_position = global_position + Vector3(0.0, 0.06, 0.0)
				_step_fx.restart()

		var amp := 0.74 if sprinting else (0.58 if _is_wading else 0.50)
		var knee_lift := 1.25 if _is_wading else (1.05 if sprinting else 0.78)
		var bob := absf(cos(_gait_phase)) * (0.055 if sprinting else 0.032)
		hip_y = (0.86 if sprinting else 0.88) + bob - _land_absorb * 0.55
		hip_rz += s * 0.058 # graceful feminine hip sway
		torso_rx += (-0.22 if sprinting else -0.06)
		torso_ry = -s * (0.14 if sprinting else 0.09)
		head_rx += (0.18 if sprinting else 0.04)
		l_hip_rx = s * amp; r_hip_rx = -s * amp
		l_knee_rx = -maxf(0.0, -s + 0.18) * knee_lift
		r_knee_rx = -maxf(0.0, s + 0.18) * knee_lift
		l_ank_rx = clampf(-s * 0.28, -0.35, 0.22)
		r_ank_rx = clampf(s * 0.28, -0.35, 0.22)
		l_sh_rx = -s * amp * 0.85; r_sh_rx = s * amp * 0.85
		l_el_rx = (0.95 if sprinting else 0.38) + maxf(0.0, l_sh_rx) * 0.35
		r_el_rx = (0.95 if sprinting else 0.38) + maxf(0.0, r_sh_rx) * 0.35
		l_wr_rx = sin(_gait_phase) * 0.12
		r_wr_rx = -sin(_gait_phase) * 0.12
		target_pony = (0.62 if sprinting else 0.26) + absf(s) * 0.20
	else:
		_anim_state = "Wading" if _is_wading else "Idle"
		# Soft feminine contrapposto weight shift
		var shift := sin(_idle_time * 0.72)
		hip_y = 0.88 + breath * 0.01 - _land_absorb * 0.55
		hip_rz += shift * 0.032
		torso_ry = -shift * 0.04
		l_knee_rx = -_land_absorb * 1.4 - maxf(0.0, shift) * 0.08
		r_knee_rx = -_land_absorb * 1.4 - maxf(0.0, -shift) * 0.08
		l_sh_rz = 0.09 + breath * 0.016
		r_sh_rz = -0.09 - breath * 0.016
		l_wr_rx = breath * 0.06; r_wr_rx = -breath * 0.06

	# Second-order damped spring for upper & lower ponytail sway
	var spring_k := 42.0
	var spring_d := 7.2
	_pony_vel += ((target_pony - _pony_angle) * spring_k - _pony_vel * spring_d) * delta
	_pony_angle += _pony_vel * delta
	_pony_lower_angle = lerpf(_pony_lower_angle, _pony_angle * 0.65 + sin(_idle_time * 2.8) * 0.08, delta * 7.0)

	# Blend all joints smoothly
	_hips_pivot.rotation.y = _body_yaw
	_hips_pivot.position.y = lerpf(_hips_pivot.position.y, hip_y, spd_blend)
	if _dodge_timer > 0.0:
		_hips_pivot.rotation.x = hip_rx
	else:
		_hips_pivot.rotation.x = lerp_angle(_hips_pivot.rotation.x, hip_rx, spd_blend)
	_hips_pivot.rotation.z = lerp_angle(_hips_pivot.rotation.z, hip_rz, spd_blend)
	_hem_pivot.rotation.x = lerp_angle(_hem_pivot.rotation.x, maxf(0.0, h_speed * 0.025) - slope_lean * 0.4, spd_blend)
	_hem_pivot.rotation.z = lerp_angle(_hem_pivot.rotation.z, -hip_rz * 0.85, spd_blend)

	_torso_pivot.rotation.x = lerp_angle(_torso_pivot.rotation.x, torso_rx, spd_blend)
	_torso_pivot.rotation.y = lerp_angle(_torso_pivot.rotation.y, torso_ry, spd_blend)
	_neck_pivot.rotation.y = lerp_angle(_neck_pivot.rotation.y, gaze_yaw * 0.42, delta * 6.0)
	_head_pivot.rotation.y = lerp_angle(_head_pivot.rotation.y, gaze_yaw * 0.58, delta * 7.0)
	_head_pivot.rotation.x = lerp_angle(_head_pivot.rotation.x, head_rx, spd_blend)
	_pony_upper.rotation.x = clampf(_pony_angle, 0.02, 1.35)
	_pony_upper.rotation.z = clampf(-yaw_rate * 0.09, -0.35, 0.35)
	_pony_lower.rotation.x = clampf(_pony_lower_angle, -0.1, 0.85)

	_l_hip.rotation.x = lerp_angle(_l_hip.rotation.x, l_hip_rx, spd_blend)
	_l_knee.rotation.x = lerp_angle(_l_knee.rotation.x, l_knee_rx, spd_blend)
	_l_ankle.rotation.x = lerp_angle(_l_ankle.rotation.x, l_ank_rx, spd_blend)
	_r_hip.rotation.x = lerp_angle(_r_hip.rotation.x, r_hip_rx, spd_blend)
	_r_knee.rotation.x = lerp_angle(_r_knee.rotation.x, r_knee_rx, spd_blend)
	_r_ankle.rotation.x = lerp_angle(_r_ankle.rotation.x, r_ank_rx, spd_blend)

	if _is_swimming and h_speed > 0.55:
		_l_shoulder.rotation.x = l_sh_rx
		_r_shoulder.rotation.x = r_sh_rx
	else:
		_l_shoulder.rotation.x = lerp_angle(_l_shoulder.rotation.x, l_sh_rx, spd_blend)
		_r_shoulder.rotation.x = lerp_angle(_r_shoulder.rotation.x, r_sh_rx, spd_blend)
	_l_shoulder.rotation.z = lerp_angle(_l_shoulder.rotation.z, l_sh_rz, spd_blend)
	_r_shoulder.rotation.z = lerp_angle(_r_shoulder.rotation.z, r_sh_rz, spd_blend)
	_l_elbow.rotation.x = lerp_angle(_l_elbow.rotation.x, l_el_rx, spd_blend)
	_r_elbow.rotation.x = lerp_angle(_r_elbow.rotation.x, r_el_rx, spd_blend)
	_l_wrist.rotation.x = lerp_angle(_l_wrist.rotation.x, l_wr_rx, spd_blend)
	_r_wrist.rotation.x = lerp_angle(_r_wrist.rotation.x, r_wr_rx, spd_blend)

	# Mirror facing & drive AnimationPlayer if a real GLB explorer model is loaded
	if _external_model_root:
		_external_model_root.rotation.y = _body_yaw
		if _external_anim:
			var clip := _match_external_clip(_anim_state)
			if not clip.is_empty() and _external_anim.current_animation != clip:
				_external_anim.play(clip, 0.22)

func _match_external_clip(state_name: String) -> String:
	var list := _external_anim.get_animation_list()
	var wanted := state_name.to_lower()
	for anim_name in list:
		var low := anim_name.to_lower()
		if wanted.contains("swim") and low.contains("swim"):
			return anim_name
		if wanted.contains("crouch") and (low.contains("crouch") or low.contains("sneak")):
			return anim_name
		if wanted.contains("jump") and low.contains("jump"):
			return anim_name
		if (wanted.contains("sprint") or wanted.contains("jog")) and (low.contains("run") or low.contains("sprint")):
			return anim_name
		if wanted.contains("walk") and low.contains("walk"):
			return anim_name
		if wanted == "idle" and low.contains("idle"):
			return anim_name
	return list[0] if not list.is_empty() else ""
