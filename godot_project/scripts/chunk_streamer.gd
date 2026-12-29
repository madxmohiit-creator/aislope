class_name WorldBuilder
extends Node3D

## Builds the full playable 3D alpine terrain with real collision, lake, eroded river,
## cascading waterfall with mist, cliff cavern arch, and MultiMeshInstance3D vegetation/stones.

@export var minimap_path: NodePath

var minimap_ref: Control = null

func _ready() -> void:
	if not minimap_path.is_empty():
		minimap_ref = get_node_or_null(minimap_path) as Control
	_build_terrain()
	_build_water_and_waterfall()
	_build_cave_arch()
	_populate_instanced_world()

func _build_terrain() -> void:
	var segs: int = 128
	var span: float = TerrainMath.WORLD_HALF_SIZE * 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var heights := PackedFloat32Array()
	heights.resize((segs + 1) * (segs + 1))

	for gz in range(segs + 1):
		var vz := float(gz) / float(segs) * span - TerrainMath.WORLD_HALF_SIZE
		for gx in range(segs + 1):
			var vx := float(gx) / float(segs) * span - TerrainMath.WORLD_HALF_SIZE
			heights[gz * (segs + 1) + gx] = TerrainMath.sample_height(vx, vz)

	for gz in range(segs):
		for gx in range(segs):
			var i00 := gz * (segs + 1) + gx
			var i10 := i00 + 1
			var i01 := i00 + (segs + 1)
			var i11 := i01 + 1

			var x0 := float(gx) / float(segs) * span - TerrainMath.WORLD_HALF_SIZE
			var x1 := float(gx + 1) / float(segs) * span - TerrainMath.WORLD_HALF_SIZE
			var z0 := float(gz) / float(segs) * span - TerrainMath.WORLD_HALF_SIZE
			var z1 := float(gz + 1) / float(segs) * span - TerrainMath.WORLD_HALF_SIZE

			_emit_vertex(st, x0, heights[i00], z0)
			_emit_vertex(st, x1, heights[i10], z0)
			_emit_vertex(st, x0, heights[i01], z1)

			_emit_vertex(st, x1, heights[i10], z0)
			_emit_vertex(st, x1, heights[i11], z1)
			_emit_vertex(st, x0, heights[i01], z1)

	st.generate_normals()
	var arr_mesh := st.commit()

	var terrain_mat := ShaderMaterial.new()
	terrain_mat.shader = preload("res://shaders/terrain_triplanar.gdshader")

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "AlpineTerrain"
	mesh_inst.mesh = arr_mesh
	mesh_inst.material_override = terrain_mat
	add_child(mesh_inst)

	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = arr_mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)

func _emit_vertex(st: SurfaceTool, x: float, y: float, z: float) -> void:
	var n := TerrainMath.sample_normal(x, z, 2.0)
	var slope := rad_to_deg(acos(clampf(n.y, -1.0, 1.0)))
	var col := Color(0.30, 0.43, 0.22) # meadow
	if y >= 21.0 and y < 54.0:
		col = col.lerp(Color(0.18, 0.29, 0.16), clampf((y - 21.0) / 14.0, 0.0, 1.0))
	if absf(x - TerrainMath.river_center_x(z)) < TerrainMath.river_half_width(z) * 1.8 and y < TerrainMath.WATER_LEVEL + 4.0:
		col = col.lerp(Color(0.42, 0.39, 0.35), 0.85)
	if slope > 26.0:
		col = col.lerp(Color(0.36, 0.38, 0.41), clampf((slope - 26.0) / 18.0, 0.0, 1.0))
	if y >= 66.0 and slope < 66.0:
		col = col.lerp(Color(0.86, 0.90, 0.95), clampf((y - 66.0) / 18.0, 0.0, 1.0))
	st.set_color(col)
	st.add_vertex(Vector3(x, y, z))

func _build_water_and_waterfall() -> void:
	var water_mat := ShaderMaterial.new()
	water_mat.shader = preload("res://shaders/water_river.gdshader")
	water_mat.set_shader_parameter("is_waterfall", 0.0)

	var lake_mesh := CylinderMesh.new()
	lake_mesh.top_radius = TerrainMath.LAKE_RADIUS * 1.18
	lake_mesh.bottom_radius = TerrainMath.LAKE_RADIUS * 1.18
	lake_mesh.height = 0.2
	var lake := MeshInstance3D.new()
	lake.mesh = lake_mesh
	lake.material_override = water_mat
	lake.position = Vector3(TerrainMath.LAKE_CENTER_X, TerrainMath.WATER_LEVEL - 0.05, TerrainMath.LAKE_CENTER_Z)
	add_child(lake)

	var wf_mat := ShaderMaterial.new()
	wf_mat.shader = preload("res://shaders/water_river.gdshader")
	wf_mat.set_shader_parameter("is_waterfall", 1.0)
	wf_mat.set_shader_parameter("flow_speed", 2.4)

	var wf_h: float = TerrainMath.WATERFALL_TOP_Y - TerrainMath.WATER_LEVEL
	var wf_plane := PlaneMesh.new()
	wf_plane.size = Vector2(13.0, wf_h)
	var wf := MeshInstance3D.new()
	wf.mesh = wf_plane
	wf.material_override = wf_mat
	wf.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	wf.position = Vector3(TerrainMath.river_center_x(TerrainMath.WATERFALL_Z), TerrainMath.WATER_LEVEL + wf_h * 0.5 - 1.5, TerrainMath.WATERFALL_Z + 1.0)
	add_child(wf)

func _build_cave_arch() -> void:
	var cave_node := Node3D.new()
	cave_node.position = Vector3(TerrainMath.CAVE_CENTER_X, TerrainMath.CAVE_FLOOR_Y, TerrainMath.CAVE_CENTER_Z)
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.30, 0.32, 0.34)
	rock_mat.roughness = 0.90

	for side in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 2.2
		cyl.bottom_radius = 2.9
		cyl.height = 13.0
		pillar.mesh = cyl
		pillar.material_override = rock_mat
		pillar.position = Vector3(side * 7.2, 5.2, 2.0)
		cave_node.add_child(pillar)

	var lintel := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(18.0, 4.2, 8.0)
	lintel.mesh = box
	lintel.material_override = rock_mat
	lintel.position = Vector3(0.0, 10.5, 2.0)
	cave_node.add_child(lintel)

	var lantern := OmniLight3D.new()
	lantern.light_color = Color(0.89, 0.63, 0.31)
	lantern.light_energy = 2.5
	lantern.omni_range = 18.0
	lantern.position = Vector3(0.0, 3.5, 1.0)
	cave_node.add_child(lantern)
	add_child(cave_node)

func _populate_instanced_world() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229

	var tree_transforms: Array[Transform3D] = []
	var rock_transforms: Array[Transform3D] = []
	var grass_transforms: Array[Transform3D] = []

	for _i in range(1200):
		if tree_transforms.size() >= 220:
			break
		var tx := rng.randf_range(-220.0, 220.0)
		var tz := rng.randf_range(-220.0, 220.0)
		if Vector2(tx - 10.0, tz - 44.0).length() < 12.0:
			continue
		if absf(tx - 10.0) < 12.0 and tz < 44.0 and tz > -20.0:
			continue
		var ty := TerrainMath.sample_height(tx, tz)
		if ty < TerrainMath.WATER_LEVEL + 1.0 or ty > 62.0:
			continue
		if TerrainMath.slope_deg(tx, tz) > 32.0:
			continue
		if TerrainMath.distance_to_lake(tx, tz) < TerrainMath.LAKE_RADIUS * 1.05:
			continue
		var s := rng.randf_range(0.85, 1.65)
		var basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3.ONE * s)
		tree_transforms.append(Transform3D(basis, Vector3(tx, ty - 0.25, tz)))

	for _i in range(700):
		if rock_transforms.size() >= 140:
			break
		var rx := rng.randf_range(-190.0, 190.0)
		var rz := rng.randf_range(-190.0, 190.0)
		var ry := TerrainMath.sample_height(rx, rz)
		if ry < TerrainMath.WATER_LEVEL - 0.5 or ry > 58.0 or TerrainMath.slope_deg(rx, rz) > 25.0:
			continue
		var s := rng.randf_range(0.7, 2.8)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.0, TAU), rng.randf_range(-0.2, 0.2))).scaled(Vector3(s, s * 0.65, s))
		rock_transforms.append(Transform3D(basis, Vector3(rx, ry - s * 0.35, rz)))

	for _i in range(900):
		if grass_transforms.size() >= 280:
			break
		var gx := rng.randf_range(-120.0, 120.0)
		var gz := rng.randf_range(-120.0, 120.0)
		var gy := TerrainMath.sample_height(gx, gz)
		if gy < TerrainMath.WATER_LEVEL + 0.4 or gy > 40.0 or TerrainMath.slope_deg(gx, gz) > 24.0:
			continue
		var s := rng.randf_range(0.6, 1.3)
		var basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(s, s, s))
		grass_transforms.append(Transform3D(basis, Vector3(gx, gy, gz)))

	var bark_mat := StandardMaterial3D.new()
	bark_mat.albedo_color = Color(0.29, 0.22, 0.16)
	bark_mat.roughness = 0.92
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.18, 0.34, 0.21)
	leaf_mat.roughness = 0.84

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.25
	trunk_mesh.bottom_radius = 0.48
	trunk_mesh.height = 8.0
	_spawn_mm(trunk_mesh, bark_mat, tree_transforms, 4.0)

	var canopy_mesh := CylinderMesh.new()
	canopy_mesh.top_radius = 0.05
	canopy_mesh.bottom_radius = 4.2
	canopy_mesh.height = 11.0
	var tree_mm := _spawn_mm(canopy_mesh, leaf_mat, tree_transforms, 10.5)

	var rock_mesh := SphereMesh.new()
	rock_mesh.radial_segments = 8
	rock_mesh.rings = 5
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.45, 0.47, 0.49)
	rock_mat.roughness = 0.88
	var rock_mm := _spawn_mm(rock_mesh, rock_mat, rock_transforms, 0.0)

	var grass_mesh := BoxMesh.new()
	grass_mesh.size = Vector3(0.25, 0.75, 0.25)
	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_color = Color(0.32, 0.50, 0.23)
	grass_mat.roughness = 0.90
	_spawn_mm(grass_mesh, grass_mat, grass_transforms, 0.35)

	if minimap_ref and minimap_ref.has_method("register_multimesh_instances"):
		minimap_ref.call("register_multimesh_instances", tree_mm, Color(0.18, 0.42, 0.26, 0.9), 2.2)
		minimap_ref.call("register_multimesh_instances", rock_mm, Color(0.75, 0.78, 0.82, 0.75), 1.4)

func _spawn_mm(mesh: Mesh, mat: Material, transforms: Array[Transform3D], y_offset: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		var t := transforms[i]
		t.origin += Vector3(0.0, y_offset * t.basis.get_scale().y, 0.0)
		mm.set_instance_transform(i, t)
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = mat
	add_child(inst)
	return inst
