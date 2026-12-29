class_name PlayerController
extends CharacterBody3D

## Human-like articulated female explorer (1.72m) for Windows (.exe) & Android (.apk).
## Features full procedural animations: Idle, Walk, Sprint, Crouch, Crouch-Walk,
## Jump/Fall/Land, Water Tread, and Freestyle Swimming — plus unlocked sky look (-75 to +75 deg).

const WALK_SPEED: float = 5.2
const SPRINT_SPEED: float = 9.4
const CROUCH_SPEED: float = 2.6
const SWIM_SPEED: float = 4.4
const SWIM_SPRINT_SPEED: float = 6.2
const JUMP_VELOCITY: float = 7.0
const MAX_CLIMB_SLOPE_DEG: float = 38.0
const SWIM_ENTER_DEPTH: float = 0.78

@export var mouse_sensitivity: float = 0.0032

var touch_move: Vector2 = Vector2.ZERO
var touch_sprint: bool = false
var touch_crouch: bool = false

var _jump_queued: bool = false
var _crouch_toggled: bool = false
var _is_crouching: bool = false
var _is_swimming: bool = false
var _was_on_floor: bool = true
var _land_absorb: float = 0.0
var _anim_state: String = "Idle"

var _cam_pitch: float = -0.05
var _cam_yaw: float = -0.68 # Face northeast toward Azure Lagoon, waterfall & twin peaks
var _gait_phase: float = 0.0
var _idle_time: float = 0.0
var _dragging_look: bool = false
var _body_yaw: float = -0.68

var _col_shape: CollisionShape3D
var _cap_shape: CapsuleShape3D
var _camera_pivot: Node3D
var _spring_arm: SpringArm3D
var _ripple_ring: MeshInstance3D

# Articulated female rig pivots
var _hips_pivot: Node3D
var _torso_pivot: Node3D
var _neck_pivot: Node3D
var _head_pivot: Node3D
var _ponytail_pivot: Node3D
var _l_shoulder: Node3D
var _l_elbow: Node3D
var _r_shoulder: Node3D
var _r_elbow: Node3D
var _l_hip: Node3D
var _l_knee: Node3D
var _r_hip: Node3D
var _r_knee: Node3D

func _ready() -> void:
	floor_max_angle = deg_to_rad(MAX_CLIMB_SLOPE_DEG)
	floor_snap_length = 0.35
	_build_capsule_collider()
	_build_female_explorer_rig()
	_build_swim_ripple()
	_build_spring_camera()
	var spawn_y := TerrainMath.sample_height(TerrainMath.SPAWN_X, TerrainMath.SPAWN_Z)
	global_position = Vector3(TerrainMath.SPAWN_X, spawn_y + 0.5, TerrainMath.SPAWN_Z)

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
	cm.radius = r
	cm.height = h
	cm.radial_segments = 14
	cm.rings = 6
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	return mi

func _sphere(scale_v: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 16
	sm.rings = 10
	mi.mesh = sm
	mi.material_override = mat
	mi.scale = scale_v
	mi.position = pos
	mi.rotation_degrees = rot_deg
	return mi

func _taper(r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	return mi

func _build_female_explorer_rig() -> void:
	var skin := _mat(Color(0.89, 0.73, 0.62), 0.58)
	var hair := _mat(Color(0.24, 0.14, 0.09), 0.62)
	var hair_band := _mat(Color(0.86, 0.66, 0.24), 0.42, 0.35)
	var tunic := _mat(Color(0.18, 0.45, 0.44), 0.76)     # teal-sage fitted explorer jacket
	var tunic_trim := _mat(Color(0.82, 0.76, 0.64), 0.80)
	var pants := _mat(Color(0.17, 0.19, 0.24), 0.82)     # fitted trekking trousers
	var leather := _mat(Color(0.36, 0.21, 0.13), 0.66)
	var brass := _mat(Color(0.80, 0.64, 0.28), 0.32, 0.72)
	var eye_white := _mat(Color(0.96, 0.96, 0.95), 0.30)
	var eye_iris := _mat(Color(0.16, 0.26, 0.20), 0.25)
	var lips := _mat(Color(0.74, 0.40, 0.38), 0.48)

	# Hips root (y = 0.88 standing; lowers during crouch, tilts during swim)
	_hips_pivot = Node3D.new()
	_hips_pivot.name = "Hips"
	_hips_pivot.position = Vector3(0.0, 0.88, 0.0)
	add_child(_hips_pivot)

	# Sculpted pelvis / contoured hips
	_hips_pivot.add_child(_sphere(Vector3(0.30, 0.17, 0.22), Vector3(0.0, 0.0, 0.0), pants))
	# Explorer belt & buckle
	_hips_pivot.add_child(_taper(0.132, 0.145, 0.055, Vector3(0.0, 0.09, 0.0), leather))
	var buckle := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.055, 0.045, 0.025)
	buckle.mesh = bm; buckle.material_override = brass; buckle.position = Vector3(0.0, 0.09, -0.14)
	_hips_pivot.add_child(buckle)
	# Hip pouch
	var pouch := MeshInstance3D.new()
	var pm := BoxMesh.new(); pm.size = Vector3(0.08, 0.10, 0.065)
	pouch.mesh = pm; pouch.material_override = leather; pouch.position = Vector3(0.155, 0.04, 0.03)
	_hips_pivot.add_child(pouch)

	# Torso pivot (slender waist -> sculpted ribcage & bust -> sloped shoulders)
	_torso_pivot = Node3D.new()
	_torso_pivot.position = Vector3(0.0, 0.10, 0.0)
	_hips_pivot.add_child(_torso_pivot)

	# Waist
	_torso_pivot.add_child(_taper(0.118, 0.130, 0.16, Vector3(0.0, 0.08, 0.0), tunic))
	# Ribcage / upper torso
	_torso_pivot.add_child(_sphere(Vector3(0.28, 0.24, 0.20), Vector3(0.0, 0.24, 0.0), tunic))
	# Subtle female bust contour (facing -Z)
	_torso_pivot.add_child(_sphere(Vector3(0.13, 0.12, 0.13), Vector3(-0.062, 0.245, -0.055), tunic))
	_torso_pivot.add_child(_sphere(Vector3(0.13, 0.12, 0.13), Vector3(0.062, 0.245, -0.055), tunic))
	# Soft sloped shoulders
	_torso_pivot.add_child(_sphere(Vector3(0.36, 0.11, 0.16), Vector3(0.0, 0.35, 0.0), tunic))
	# Jacket collar trim
	_torso_pivot.add_child(_taper(0.068, 0.095, 0.055, Vector3(0.0, 0.395, 0.0), tunic_trim))

	# Compact leather daypack on back (+Z)
	_torso_pivot.add_child(_sphere(Vector3(0.24, 0.30, 0.13), Vector3(0.0, 0.24, 0.135), leather))
	# Rolled bedroll on top of pack
	_torso_pivot.add_child(_capsule(0.042, 0.22, Vector3(0.0, 0.40, 0.135), tunic_trim, Vector3(0.0, 0.0, 90.0)))

	# Neck & Sculpted Female Head (facing -Z)
	_neck_pivot = Node3D.new()
	_neck_pivot.position = Vector3(0.0, 0.40, 0.0)
	_torso_pivot.add_child(_neck_pivot)
	_neck_pivot.add_child(_taper(0.046, 0.054, 0.10, Vector3(0.0, 0.045, 0.0), skin))

	_head_pivot = Node3D.new()
	_head_pivot.position = Vector3(0.0, 0.09, 0.0)
	_neck_pivot.add_child(_head_pivot)
	# Cranium & tapered jawline
	_head_pivot.add_child(_sphere(Vector3(0.185, 0.22, 0.205), Vector3(0.0, 0.105, -0.005), skin))
	_head_pivot.add_child(_sphere(Vector3(0.135, 0.10, 0.14), Vector3(0.0, 0.045, -0.025), skin))
	# Nose
	_head_pivot.add_child(_sphere(Vector3(0.028, 0.042, 0.04), Vector3(0.0, 0.088, -0.105), skin))
	# Lips
	_head_pivot.add_child(_sphere(Vector3(0.048, 0.018, 0.022), Vector3(0.0, 0.048, -0.094), lips))
	# Eyes & brows
	for sx in [-1.0, 1.0]:
		_head_pivot.add_child(_sphere(Vector3(0.032, 0.024, 0.020), Vector3(sx * 0.038, 0.112, -0.093), eye_white))
		_head_pivot.add_child(_sphere(Vector3(0.018, 0.020, 0.016), Vector3(sx * 0.038, 0.112, -0.100), eye_iris))
		_head_pivot.add_child(_capsule(0.006, 0.038, Vector3(sx * 0.038, 0.134, -0.095), hair, Vector3(0.0, 0.0, 90.0 - sx * 8.0)))

	# Hair crown + soft side-swept bangs
	_head_pivot.add_child(_sphere(Vector3(0.204, 0.195, 0.215), Vector3(0.0, 0.132, 0.012), hair))
	_head_pivot.add_child(_sphere(Vector3(0.085, 0.12, 0.095), Vector3(-0.078, 0.105, -0.052), hair, Vector3(0.0, 0.0, 18.0)))
	_head_pivot.add_child(_sphere(Vector3(0.085, 0.12, 0.095), Vector3(0.078, 0.105, -0.052), hair, Vector3(0.0, 0.0, -18.0)))

	# Animated flowing ponytail (behind head at +Z)
	_ponytail_pivot = Node3D.new()
	_ponytail_pivot.position = Vector3(0.0, 0.135, 0.108)
	_head_pivot.add_child(_ponytail_pivot)
	_ponytail_pivot.add_child(_sphere(Vector3(0.062, 0.052, 0.052), Vector3(0.0, 0.0, 0.0), hair_band))
	_ponytail_pivot.add_child(_capsule(0.044, 0.24, Vector3(0.0, -0.10, 0.058), hair, Vector3(24.0, 0.0, 0.0)))
	_ponytail_pivot.add_child(_capsule(0.030, 0.20, Vector3(0.0, -0.24, 0.095), hair, Vector3(12.0, 0.0, 0.0)))

	# Arms: Shoulders -> Upper Arm -> Elbow -> Forearm -> Hand
	_l_shoulder = _build_arm(-0.175, tunic, skin)
	_r_shoulder = _build_arm(0.175, tunic, skin)
	_l_elbow = _l_shoulder.get_node("Elbow") as Node3D
	_r_elbow = _r_shoulder.get_node("Elbow") as Node3D
	_torso_pivot.add_child(_l_shoulder)
	_torso_pivot.add_child(_r_shoulder)

	# Legs: Hips -> Thigh -> Knee -> Shin -> Ankle Boot
	_l_hip = _build_leg(-0.088, pants, leather)
	_r_hip = _build_leg(0.088, pants, leather)
	_l_knee = _l_hip.get_node("Knee") as Node3D
	_r_knee = _r_hip.get_node("Knee") as Node3D
	_hips_pivot.add_child(_l_hip)
	_hips_pivot.add_child(_r_hip)

func _build_arm(x_off: float, sleeve_mat: Material, skin_mat: Material) -> Node3D:
	var sh := Node3D.new()
	sh.position = Vector3(x_off, 0.34, 0.0)
	sh.add_child(_sphere(Vector3(0.088, 0.088, 0.088), Vector3.ZERO, sleeve_mat))
	sh.add_child(_capsule(0.038, 0.26, Vector3(0.0, -0.13, 0.0), sleeve_mat))

	var elbow := Node3D.new()
	elbow.name = "Elbow"
	elbow.position = Vector3(0.0, -0.25, 0.0)
	sh.add_child(elbow)
	elbow.add_child(_capsule(0.031, 0.23, Vector3(0.0, -0.11, 0.0), skin_mat))
	elbow.add_child(_sphere(Vector3(0.056, 0.082, 0.044), Vector3(0.0, -0.24, 0.0), skin_mat))
	return sh

func _build_leg(x_off: float, pants_mat: Material, boot_mat: Material) -> Node3D:
	var hip := Node3D.new()
	hip.position = Vector3(x_off, -0.02, 0.0)
	# Contoured thigh
	hip.add_child(_capsule(0.068, 0.42, Vector3(0.0, -0.21, 0.0), pants_mat))

	var knee := Node3D.new()
	knee.name = "Knee"
	knee.position = Vector3(0.0, -0.42, 0.0)
	hip.add_child(knee)
	knee.add_child(_sphere(Vector3(0.11, 0.11, 0.11), Vector3.ZERO, pants_mat))
	# Tapered calf
	knee.add_child(_capsule(0.052, 0.39, Vector3(0.0, -0.195, 0.0), pants_mat))
	# Hiking boot facing -Z
	knee.add_child(_taper(0.052, 0.058, 0.12, Vector3(0.0, -0.37, 0.0), boot_mat))
	knee.add_child(_sphere(Vector3(0.102, 0.085, 0.22), Vector3(0.0, -0.425, -0.052), boot_mat))
	return hip

func _build_swim_ripple() -> void:
	_ripple_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.72
	torus.rings = 24
	torus.ring_segments = 10
	_ripple_ring.mesh = torus
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.86, 0.95, 1.0, 0.42)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ripple_ring.material_override = rm
	_ripple_ring.visible = false
	_ripple_ring.top_level = true
	add_child(_ripple_ring)

func _build_spring_camera() -> void:
	_camera_pivot = Node3D.new()
	_camera_pivot.position = Vector3(0.0, 1.56, 0.0)
	_camera_pivot.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)
	add_child(_camera_pivot)

	_spring_arm = SpringArm3D.new()
	_spring_arm.spring_length = 5.4
	_spring_arm.margin = 0.32
	_camera_pivot.add_child(_spring_arm)

	var cam := Camera3D.new()
	cam.current = true
	cam.fov = 58.0
	cam.far = 1400.0
	_spring_arm.add_child(cam)

func trigger_jump() -> void:
	_jump_queued = true

func toggle_crouch() -> void:
	_crouch_toggled = not _crouch_toggled

func teleport_to(x: float, z: float) -> void:
	var ty := TerrainMath.sample_height(x, z)
	var surf := TerrainMath.water_surface_y_at(x, z)
	var target_y := maxf(ty + 0.5, surf - 0.95 if TerrainMath.water_depth_at(x, z) >= SWIM_ENTER_DEPTH else ty + 0.5)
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

	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if touch_move.length() > 0.08:
		input_vec = touch_move.limit_length(1.0)

	var cam_basis := Basis(Vector3.UP, _cam_yaw)
	var forward := -cam_basis.z
	var right := cam_basis.x
	var wish_dir := (right * input_vec.x - forward * input_vec.y)
	var has_move := wish_dir.length() > 0.05
	if has_move:
		wish_dir = wish_dir.normalized()

	var sprinting := Input.is_action_pressed("sprint") or touch_sprint
	var wants_crouch := Input.is_action_pressed("crouch") or touch_crouch or _crouch_toggled

	# Check water depth for automatic Swim vs Walk transition
	var w_depth := TerrainMath.water_depth_at(global_position.x, global_position.z)
	var w_surf := TerrainMath.water_surface_y_at(global_position.x, global_position.z)
	_is_swimming = w_depth >= SWIM_ENTER_DEPTH

	if _is_swimming:
		_is_crouching = false
		_crouch_toggled = false
		var swim_speed := SWIM_SPRINT_SPEED if sprinting else SWIM_SPEED
		if has_move:
			velocity.x = lerpf(velocity.x, wish_dir.x * swim_speed, delta * 5.2)
			velocity.z = lerpf(velocity.z, wish_dir.z * swim_speed, delta * 5.2)
			_body_yaw = lerp_angle(_body_yaw, atan2(wish_dir.x, wish_dir.z) + PI, delta * 6.5)
		else:
			velocity.x = move_toward(velocity.x, 0.0, delta * 8.0)
			velocity.z = move_toward(velocity.z, 0.0, delta * 8.0)

		# Buoyancy keeping shoulders near water surface
		var target_y := w_surf - 1.18 + sin(_idle_time * 2.3) * 0.06
		velocity.y = (target_y - global_position.y) * 5.2
		if Input.is_action_just_pressed("jump") or _jump_queued:
			velocity.y = 3.2
		_jump_queued = false
	else:
		_is_crouching = wants_crouch
		if not is_on_floor():
			velocity.y -= 18.5 * delta
		elif not _was_on_floor:
			_land_absorb = 0.24

		if (Input.is_action_just_pressed("jump") or _jump_queued) and is_on_floor():
			_is_crouching = false
			_crouch_toggled = false
			velocity.y = JUMP_VELOCITY
		_jump_queued = false

		var target_speed := CROUCH_SPEED if _is_crouching else (SPRINT_SPEED if sprinting else WALK_SPEED)
		if has_move:
			velocity.x = lerpf(velocity.x, wish_dir.x * target_speed, delta * 9.5)
			velocity.z = lerpf(velocity.z, wish_dir.z * target_speed, delta * 9.5)
			_body_yaw = lerp_angle(_body_yaw, atan2(wish_dir.x, wish_dir.z) + PI, delta * 10.5)
		else:
			velocity.x = move_toward(velocity.x, 0.0, delta * 16.0)
			velocity.z = move_toward(velocity.z, 0.0, delta * 16.0)

	_was_on_floor = is_on_floor()
	move_and_slide()

	# Smooth capsule height & eye pivot for crouching
	var cap_h := 1.12 if _is_crouching else 1.72
	_cap_shape.height = lerpf(_cap_shape.height, cap_h, delta * 11.0)
	_col_shape.position.y = _cap_shape.height * 0.5
	var target_cam_y := 1.06 if _is_crouching else (1.42 if _is_swimming else 1.56)
	_camera_pivot.position.y = lerpf(_camera_pivot.position.y, target_cam_y, delta * 8.0)

	_land_absorb = maxf(0.0, _land_absorb - delta)
	_update_animations(delta, Vector2(velocity.x, velocity.z).length(), sprinting, w_surf)

func _update_animations(delta: float, h_speed: float, sprinting: bool, water_y: float) -> void:
	_hips_pivot.rotation.y = _body_yaw
	var spd_blend := delta * 10.0

	# Swim surface ripple ring
	if _ripple_ring:
		_ripple_ring.visible = _is_swimming
		if _is_swimming:
			var r_scale := 0.85 + fposmod(_idle_time * (1.1 if h_speed > 0.5 else 0.55), 1.0) * 1.45
			_ripple_ring.global_position = Vector3(global_position.x, water_y + 0.03, global_position.z)
			_ripple_ring.scale = Vector3(r_scale, 0.25, r_scale)

	# Target joint poses
	var hip_y := 0.88
	var hip_rx := 0.0
	var hip_rz := 0.0
	var torso_rx := 0.0
	var torso_ry := 0.0
	var head_rx := 0.0
	var l_hip_rx := 0.0
	var l_knee_rx := 0.0
	var r_hip_rx := 0.0
	var r_knee_rx := 0.0
	var l_sh_rx := 0.0
	var l_sh_rz := 0.08
	var l_el_rx := 0.14
	var r_sh_rx := 0.0
	var r_sh_rz := -0.08
	var r_el_rx := 0.14
	var pony_rx := 0.10 + sin(_idle_time * 2.1) * 0.05

	if _is_swimming:
		if h_speed > 0.6:
			_anim_state = "Swimming"
			_gait_phase += delta * (4.8 if sprinting else 3.6)
			hip_y = 0.96 + sin(_gait_phase * 2.0) * 0.05
			hip_rx = -1.24 # horizontal freestyle pitch leaning forward (-Z)
			torso_ry = sin(_gait_phase) * 0.24
			head_rx = 0.95  # lift head forward above surface
			# Alternating freestyle arm strokes
			l_sh_rx = _gait_phase
			r_sh_rx = _gait_phase + PI
			l_sh_rz = 0.22 + absf(sin(_gait_phase)) * 0.20
			r_sh_rz = -0.22 - absf(sin(_gait_phase + PI)) * 0.20
			l_el_rx = 0.35 + maxf(0.0, cos(_gait_phase)) * 0.65
			r_el_rx = 0.35 + maxf(0.0, cos(_gait_phase + PI)) * 0.65
			# Flutter kick
			var kick := sin(_gait_phase * 3.0) * 0.36
			l_hip_rx = kick
			r_hip_rx = -kick
			l_knee_rx = -0.18 - maxf(0.0, -kick) * 0.45
			r_knee_rx = -0.18 - maxf(0.0, kick) * 0.45
			pony_rx = 0.68 + sin(_gait_phase * 2.0) * 0.16
		else:
			_anim_state = "Treading Water"
			_gait_phase += delta * 2.6
			hip_y = 0.94 + sin(_gait_phase) * 0.06
			hip_rx = -0.14
			head_rx = 0.14
			l_sh_rz = 0.62 + sin(_gait_phase) * 0.28
			r_sh_rz = -0.62 - sin(_gait_phase) * 0.28
			l_sh_rx = 0.35 + cos(_gait_phase) * 0.22
			r_sh_rx = 0.35 - cos(_gait_phase) * 0.22
			l_el_rx = 0.55
			r_el_rx = 0.55
			l_hip_rx = 0.35 + sin(_gait_phase) * 0.26
			r_hip_rx = 0.35 - sin(_gait_phase) * 0.26
			l_knee_rx = -0.52
			r_knee_rx = -0.52
			pony_rx = 0.24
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
		l_sh_rz = 0.38
		r_sh_rz = -0.38
		l_el_rx = 0.48
		r_el_rx = 0.48
		pony_rx = 0.62 if velocity.y > 0.0 else 1.05
	elif _is_crouching:
		if h_speed > 0.35:
			_anim_state = "Crouch Walk"
			_gait_phase += h_speed * delta * 3.1
			var s := sin(_gait_phase)
			hip_y = 0.54 + absf(cos(_gait_phase)) * 0.04
			hip_rz = s * 0.04
			torso_rx = -0.46
			head_rx = 0.38
			l_hip_rx = 0.72 + s * 0.42
			r_hip_rx = 0.72 - s * 0.42
			l_knee_rx = -1.10 - maxf(0.0, s) * 0.35
			r_knee_rx = -1.10 - maxf(0.0, -s) * 0.35
			l_sh_rx = 0.28 - s * 0.28
			r_sh_rx = 0.28 + s * 0.28
			l_el_rx = 0.72
			r_el_rx = 0.72
			pony_rx = 0.46 + absf(s) * 0.14
		else:
			_anim_state = "Crouching"
			hip_y = 0.52 + sin(_idle_time * 2.2) * 0.015
			torso_rx = -0.48
			head_rx = 0.42
			l_hip_rx = 0.86
			r_hip_rx = 0.72
			l_knee_rx = -1.32
			r_knee_rx = -1.18
			l_sh_rx = 0.36
			r_sh_rx = 0.36
			l_el_rx = 0.78
			r_el_rx = 0.78
			pony_rx = 0.44
	elif h_speed > 0.45:
		_anim_state = "Sprinting" if sprinting else "Walking"
		_gait_phase += h_speed * delta * (1.85 if sprinting else 2.25)
		var s := sin(_gait_phase)
		var amp := 0.72 if sprinting else 0.50
		var bob := absf(cos(_gait_phase)) * (0.055 if sprinting else 0.032)
		hip_y = (0.86 if sprinting else 0.88) + bob - _land_absorb * 0.55
		hip_rz = s * 0.055 # natural feminine hip sway
		torso_rx = -0.22 if sprinting else -0.06
		torso_ry = -s * (0.14 if sprinting else 0.08)
		head_rx = 0.18 if sprinting else 0.04
		l_hip_rx = s * amp
		r_hip_rx = -s * amp
		l_knee_rx = -maxf(0.0, s * -1.0 + 0.18) * (1.05 if sprinting else 0.78)
		r_knee_rx = -maxf(0.0, s + 0.18) * (1.05 if sprinting else 0.78)
		l_sh_rx = -s * amp * 0.85
		r_sh_rx = s * amp * 0.85
		l_el_rx = (0.95 if sprinting else 0.38) + maxf(0.0, l_sh_rx) * 0.35
		r_el_rx = (0.95 if sprinting else 0.38) + maxf(0.0, r_sh_rx) * 0.35
		pony_rx = (0.58 if sprinting else 0.24) + absf(s) * 0.18
	else:
		_anim_state = "Idle"
		var breath := sin(_idle_time * 1.9)
		hip_y = 0.88 + breath * 0.01 - _land_absorb * 0.55
		torso_rx = breath * 0.025
		hip_rz = sin(_idle_time * 0.85) * 0.018
		l_knee_rx = -_land_absorb * 1.4
		r_knee_rx = -_land_absorb * 1.4
		l_sh_rz = 0.09 + breath * 0.015
		r_sh_rz = -0.09 - breath * 0.015

	# Smoothly blend all joints (note: swim arm rotation wraps continuously)
	_hips_pivot.position.y = lerpf(_hips_pivot.position.y, hip_y, spd_blend)
	_hips_pivot.rotation.x = lerp_angle(_hips_pivot.rotation.x, hip_rx, spd_blend)
	_hips_pivot.rotation.z = lerp_angle(_hips_pivot.rotation.z, hip_rz, spd_blend)
	_torso_pivot.rotation.x = lerp_angle(_torso_pivot.rotation.x, torso_rx, spd_blend)
	_torso_pivot.rotation.y = lerp_angle(_torso_pivot.rotation.y, torso_ry, spd_blend)
	_head_pivot.rotation.x = lerp_angle(_head_pivot.rotation.x, head_rx, spd_blend)
	_ponytail_pivot.rotation.x = lerp_angle(_ponytail_pivot.rotation.x, pony_rx, spd_blend)

	_l_hip.rotation.x = lerp_angle(_l_hip.rotation.x, l_hip_rx, spd_blend)
	_l_knee.rotation.x = lerp_angle(_l_knee.rotation.x, l_knee_rx, spd_blend)
	_r_hip.rotation.x = lerp_angle(_r_hip.rotation.x, r_hip_rx, spd_blend)
	_r_knee.rotation.x = lerp_angle(_r_knee.rotation.x, r_knee_rx, spd_blend)

	if _is_swimming and h_speed > 0.6:
		_l_shoulder.rotation.x = l_sh_rx
		_r_shoulder.rotation.x = r_sh_rx
	else:
		_l_shoulder.rotation.x = lerp_angle(_l_shoulder.rotation.x, l_sh_rx, spd_blend)
		_r_shoulder.rotation.x = lerp_angle(_r_shoulder.rotation.x, r_sh_rx, spd_blend)
	_l_shoulder.rotation.z = lerp_angle(_l_shoulder.rotation.z, l_sh_rz, spd_blend)
	_r_shoulder.rotation.z = lerp_angle(_r_shoulder.rotation.z, r_sh_rz, spd_blend)
	_l_elbow.rotation.x = lerp_angle(_l_elbow.rotation.x, l_el_rx, spd_blend)
	_r_elbow.rotation.x = lerp_angle(_r_elbow.rotation.x, r_el_rx, spd_blend)
