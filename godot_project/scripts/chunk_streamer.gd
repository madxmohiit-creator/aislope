class_name WorldBuilder
extends Node3D

## Builds the remade Emerald Basin & Twin Fangs open world:
## - 160x160 terrain mesh with exact trimesh collision
## - Deep swimmable Azure Lagoon, flowing river ribbon, Cascade Falls, East Mossy Cavern
## - All 50 distinct tree species, 50 stone archetypes, and 50 small details via MultiMeshInstance3D

@export var minimap_path: NodePath
@export var registry_path: NodePath

var minimap_ref: Control = null
var registry_ref: BiomeRegistry = null

func _ready() -> void:
	if not minimap_path.is_empty():
		minimap_ref = get_node_or_null(minimap_path) as Control
	if not registry_path.is_empty():
		registry_ref = get_node_or_null(registry_path) as BiomeRegistry
	if registry_ref == null:
		registry_ref = get_parent().get_node_or_null("BiomeRegistry") as BiomeRegistry
	if registry_ref:
		registry_ref.load_now()

	_build_terrain()
	_build_water_and_waterfall()
	_build_cave_arch()
	_populate_150_asset_types()

func _build_terrain() -> void:
	var segs: int = 160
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
	terrain_mat.set_shader_parameter("snow_line_y", 74.0)
	terrain_mat.set_shader_parameter("water_level_y", TerrainMath.WATER_LEVEL)

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "EmeraldBasinTerrain"
	mesh_inst.mesh = arr_mesh
	mesh_inst.material_override = terrain_mat
	add_child(mesh_inst)

	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = arr_mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)

func _emit_vertex(st: SurfaceTool, x: float, y: float, z: float) -> void:
	var n := TerrainMath.sample_normal(x, z, 2.2)
	var slope := rad_to_deg(acos(clampf(n.y, -1.0, 1.0)))
	var col := Color(0.28, 0.45, 0.21) # emerald meadow

	# Western sunlit birch/maple plateau tint
	if x < -50.0 and z > -60.0 and z < 90.0:
		col = col.lerp(Color(0.36, 0.44, 0.20), 0.65)
	if y >= 24.0 and y < 58.0:
		col = col.lerp(Color(0.16, 0.29, 0.16), clampf((y - 24.0) / 14.0, 0.0, 1.0))

	# Sandy beach & lagoon floor
	var lake_d := TerrainMath.distance_to_lake(x, z)
	if lake_d < TerrainMath.LAKE_RADIUS * 1.28 and y < TerrainMath.WATER_LEVEL + 2.4:
		var sand_col := Color(0.68, 0.60, 0.46) if y > TerrainMath.WATER_LEVEL - 1.2 else Color(0.34, 0.38, 0.36)
		col = col.lerp(sand_col, 0.88)

	if absf(x - TerrainMath.river_center_x(z)) < TerrainMath.river_half_width(z) * 1.85 and y < TerrainMath.WATER_LEVEL + 4.5:
		col = col.lerp(Color(0.45, 0.41, 0.34), 0.82)

	if slope > 27.0:
		col = col.lerp(Color(0.37, 0.39, 0.43), clampf((slope - 27.0) / 18.0, 0.0, 1.0))
	if y >= 72.0 and slope < 64.0:
		col = col.lerp(Color(0.88, 0.92, 0.96), clampf((y - 72.0) / 18.0, 0.0, 1.0))
	st.set_color(col)
	st.add_vertex(Vector3(x, y, z))

func _build_water_and_waterfall() -> void:
	var water_mat := ShaderMaterial.new()
	water_mat.shader = preload("res://shaders/water_river.gdshader")
	water_mat.set_shader_parameter("is_waterfall", 0.0)
	water_mat.set_shader_parameter("shallow_color", Vector3(0.14, 0.50, 0.58))
	water_mat.set_shader_parameter("deep_color", Vector3(0.05, 0.22, 0.34))

	# Azure Lagoon surface
	var lake_mesh := CylinderMesh.new()
	lake_mesh.top_radius = TerrainMath.LAKE_RADIUS * 1.22
	lake_mesh.bottom_radius = TerrainMath.LAKE_RADIUS * 1.22
	lake_mesh.height = 0.14
	lake_mesh.radial_segments = 48
	var lake := MeshInstance3D.new()
	lake.name = "AzureLagoonWater"
	lake.mesh = lake_mesh
	lake.material_override = water_mat
	lake.position = Vector3(TerrainMath.LAKE_CENTER_X, TerrainMath.WATER_LEVEL - 0.04, TerrainMath.LAKE_CENTER_Z)
	add_child(lake)

	# Flowing lower river ribbon
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z_start := TerrainMath.WATERFALL_Z
	var z_end := TerrainMath.WORLD_HALF_SIZE - 8.0
	var steps := 56
	for i in range(steps):
		var z0 := lerpf(z_start, z_end, float(i) / float(steps))
		var z1 := lerpf(z_start, z_end, float(i + 1) / float(steps))
		var cx0 := TerrainMath.river_center_x(z0)
		var cx1 := TerrainMath.river_center_x(z1)
		var w0 := TerrainMath.river_half_width(z0) * 1.26
		var w1 := TerrainMath.river_half_width(z1) * 1.26
		var wy := TerrainMath.WATER_LEVEL - 0.03
		var v00 := Vector3(cx0 - w0, wy, z0)
		var v01 := Vector3(cx0 + w0, wy, z0)
		var v10 := Vector3(cx1 - w1, wy, z1)
		var v11 := Vector3(cx1 + w1, wy, z1)
		var u0 := float(i) * 0.25
		var u1 := float(i + 1) * 0.25
		st.set_uv(Vector2(0.0, u0)); st.add_vertex(v00)
		st.set_uv(Vector2(1.0, u0)); st.add_vertex(v01)
		st.set_uv(Vector2(0.0, u1)); st.add_vertex(v10)
		st.set_uv(Vector2(1.0, u0)); st.add_vertex(v01)
		st.set_uv(Vector2(1.0, u1)); st.add_vertex(v11)
		st.set_uv(Vector2(0.0, u1)); st.add_vertex(v10)
	st.generate_normals()
	var river := MeshInstance3D.new()
	river.name = "LowerRiverWater"
	river.mesh = st.commit()
	river.material_override = water_mat
	add_child(river)

	# Cascade Falls (wide double sheet)
	var wf_mat := ShaderMaterial.new()
	wf_mat.shader = preload("res://shaders/water_river.gdshader")
	wf_mat.set_shader_parameter("is_waterfall", 1.0)
	wf_mat.set_shader_parameter("flow_speed", 2.6)
	var wf_h: float = TerrainMath.WATERFALL_TOP_Y - TerrainMath.WATER_LEVEL
	var wf_plane := PlaneMesh.new()
	wf_plane.size = Vector2(18.0, wf_h + 2.0)
	var wf := MeshInstance3D.new()
	wf.name = "CascadeFalls"
	wf.mesh = wf_plane
	wf.material_override = wf_mat
	wf.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	wf.position = Vector3(TerrainMath.river_center_x(TerrainMath.WATERFALL_Z), TerrainMath.WATER_LEVEL + wf_h * 0.5 - 1.0, TerrainMath.WATERFALL_Z + 1.5)
	add_child(wf)

func _build_cave_arch() -> void:
	var cave_node := Node3D.new()
	cave_node.name = "EastMossyCavern"
	cave_node.position = Vector3(TerrainMath.CAVE_CENTER_X, TerrainMath.CAVE_FLOOR_Y, TerrainMath.CAVE_CENTER_Z)
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.28, 0.32, 0.30)
	rock_mat.roughness = 0.90

	for side in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 2.6
		cyl.bottom_radius = 3.4
		cyl.height = 14.0
		pillar.mesh = cyl
		pillar.material_override = rock_mat
		pillar.position = Vector3(side * 8.2, 5.5, 2.0)
		cave_node.add_child(pillar)

	var lintel := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(20.0, 4.6, 9.0)
	lintel.mesh = box
	lintel.material_override = rock_mat
	lintel.position = Vector3(0.0, 11.2, 2.0)
	cave_node.add_child(lintel)

	var lantern := OmniLight3D.new()
	lantern.light_color = Color(0.94, 0.68, 0.34)
	lantern.light_energy = 3.0
	lantern.omni_range = 22.0
	lantern.position = Vector3(0.0, 3.8, 1.2)
	cave_node.add_child(lantern)
	add_child(cave_node)

func _biome_ok(tx: float, tz: float, target_biome: String) -> bool:
	if target_biome == "river_bank":
		return TerrainMath.distance_to_lake(tx, tz) < TerrainMath.LAKE_RADIUS * 1.48 or absf(tx - TerrainMath.river_center_x(tz)) < TerrainMath.river_half_width(tz) * 2.8
	if target_biome == "broadleaf_grove":
		return tx < 80.0 and tz > -90.0
	if target_biome == "snow_peak":
		return tz < -85.0 or Vector2(tx, tz).length() > 165.0
	return true

func _populate_150_asset_types() -> void:
	if registry_ref == null:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261230

	var bark_mat := StandardMaterial3D.new()
	bark_mat.vertex_color_use_as_albedo = true
	bark_mat.roughness = 0.92

	var leaf_mat := ShaderMaterial.new()
	leaf_mat.shader = preload("res://shaders/foliage_wind.gdshader")

	var detail_mat := StandardMaterial3D.new()
	detail_mat.vertex_color_use_as_albedo = true
	detail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	detail_mat.roughness = 0.85

	var tree_root := Node3D.new()
	tree_root.name = "Trees_50Species"
	add_child(tree_root)

	# 1. Place all 50 distinct tree species
	for ti in range(registry_ref.trees.size()):
		var def: Dictionary = registry_ref.trees[ti]
		var target_count := int(def.get("count", 14))
		var min_alt := float(def.get("minAlt", 15.0))
		var max_alt := float(def.get("maxAlt", 70.0))
		var max_slope := float(def.get("maxSlope", 32.0))
		var biome := str(def.get("biome", "conifer_forest"))
		var transforms: Array[Transform3D] = []

		for _try in range(target_count * 26):
			if transforms.size() >= target_count:
				break
			var tx := rng.randf_range(-290.0, 290.0)
			var tz := rng.randf_range(-290.0, 290.0)
			# Keep spawn overlook & sightline to lagoon/peaks clear
			if Vector2(tx - TerrainMath.SPAWN_X, tz - TerrainMath.SPAWN_Z).length() < 15.0:
				continue
			if tx > -40.0 and tx < 25.0 and tz > 22.0 and tz < 68.0:
				continue
			if not _biome_ok(tx, tz, biome):
				continue
			var ty := TerrainMath.sample_height(tx, tz)
			if ty < min_alt or ty > max_alt:
				continue
			if TerrainMath.water_depth_at(tx, tz) > 0.15:
				continue
			if TerrainMath.slope_deg(tx, tz) > max_slope:
				continue
			var sc := rng.randf_range(0.84, 1.38)
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.04, 0.04), rng.randf_range(0.0, TAU), rng.randf_range(-0.04, 0.04))).scaled(Vector3.ONE * sc)
			transforms.append(Transform3D(basis, Vector3(tx, ty - 0.18, tz)))

		if transforms.is_empty():
			continue
		var trunk_mesh := ProceduralAssetFactory.build_tree_trunk(def, 1000 + ti * 31)
		var canopy_mesh := ProceduralAssetFactory.build_tree_canopy(def, 1000 + ti * 31)
		_spawn_mm(tree_root, "Trunk_" + str(def.get("id", ti)), trunk_mesh, bark_mat, transforms)
		var c_mm := _spawn_mm(tree_root, "Canopy_" + str(def.get("id", ti)), canopy_mesh, leaf_mat, transforms)
		if minimap_ref and minimap_ref.has_method("register_multimesh_instances"):
			minimap_ref.call("register_multimesh_instances", c_mm, Color.html(str(def.get("leafColor", "#2c5f34"))), 2.1)

	var stone_root := Node3D.new()
	stone_root.name = "Stones_50Types"
	add_child(stone_root)

	# 2. Place all 50 distinct stone types
	for si in range(registry_ref.stones.size()):
		var def: Dictionary = registry_ref.stones[si]
		var target_count := int(def.get("count", 14))
		var min_alt := float(def.get("minAlt", 10.0))
		var max_alt := float(def.get("maxAlt", 145.0))
		var max_slope := float(def.get("maxSlope", 42.0))
		var sink := float(def.get("sinkRatio", 0.40))
		var biome := str(def.get("biome", "valley_meadow"))
		var transforms: Array[Transform3D] = []

		for _try in range(target_count * 26):
			if transforms.size() >= target_count:
				break
			var rx := rng.randf_range(-285.0, 285.0)
			var rz := rng.randf_range(-285.0, 285.0)
			if Vector2(rx - TerrainMath.SPAWN_X, rz - TerrainMath.SPAWN_Z).length() < 10.0:
				continue
			if not _biome_ok(rx, rz, biome):
				continue
			var ry := TerrainMath.sample_height(rx, rz)
			if ry < min_alt or ry > max_alt:
				continue
			if TerrainMath.slope_deg(rx, rz) > max_slope:
				continue
			var sc := rng.randf_range(0.75, 1.32)
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.14, 0.14), rng.randf_range(0.0, TAU), rng.randf_range(-0.14, 0.14))).scaled(Vector3.ONE * sc)
			transforms.append(Transform3D(basis, Vector3(rx, ry - sink * sc, rz)))

		if transforms.is_empty():
			continue
		var stone_mesh := ProceduralAssetFactory.build_stone_mesh(def, 5000 + si * 37)
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.roughness = float(def.get("roughness", 0.84))
		sm.metallic = float(def.get("metallic", 0.04))
		var s_mm := _spawn_mm(stone_root, str(def.get("id", si)), stone_mesh, sm, transforms)
		if minimap_ref and minimap_ref.has_method("register_multimesh_instances"):
			minimap_ref.call("register_multimesh_instances", s_mm, Color.html(str(def.get("baseColor", "#80868e"))), 1.3)

	var detail_root := Node3D.new()
	detail_root.name = "Details_50Types"
	add_child(detail_root)

	# 3. Place all 50 distinct small environmental details
	for di in range(registry_ref.details.size()):
		var def: Dictionary = registry_ref.details[di]
		var target_count := int(def.get("count", 20))
		var min_alt := float(def.get("minAlt", 13.0))
		var max_alt := float(def.get("maxAlt", 90.0))
		var max_slope := float(def.get("maxSlope", 32.0))
		var near_water := bool(def.get("nearWater", false))
		var shape := str(def.get("shape", "grass_tuft"))
		var transforms: Array[Transform3D] = []

		for _try in range(target_count * 26):
			if transforms.size() >= target_count:
				break
			var dx := rng.randf_range(-210.0, 210.0)
			var dz := rng.randf_range(-210.0, 210.0)
			if near_water:
				var ang := rng.randf_range(0.0, TAU)
				var rad := TerrainMath.LAKE_RADIUS * rng.randf_range(0.55, 1.24)
				dx = TerrainMath.LAKE_CENTER_X + cos(ang) * rad * 1.15
				dz = TerrainMath.LAKE_CENTER_Z + sin(ang) * rad * 0.88
			var dy := TerrainMath.sample_height(dx, dz)
			if shape == "lily_pad":
				if TerrainMath.water_depth_at(dx, dz) < 0.4:
					continue
				dy = TerrainMath.WATER_LEVEL + 0.02
			else:
				if dy < min_alt or dy > max_alt:
					continue
				if not near_water and TerrainMath.water_depth_at(dx, dz) > 0.1:
					continue
				if TerrainMath.slope_deg(dx, dz) > max_slope:
					continue
			var sc := rng.randf_range(0.82, 1.35)
			var basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3.ONE * sc)
			transforms.append(Transform3D(basis, Vector3(dx, dy, dz)))

		if transforms.is_empty():
			continue
		var det_mesh := ProceduralAssetFactory.build_detail_mesh(def, 9000 + di * 41)
		var mat_to_use: Material = leaf_mat if shape in ["grass_tuft", "fern_rosette", "reed_stalk"] else detail_mat
		_spawn_mm(detail_root, str(def.get("id", di)), det_mesh, mat_to_use, transforms)

	print("Highvale World Ready: 50 trees, 50 stones, 50 small details populated.")

func _spawn_mm(parent_node: Node3D, node_name: String, mesh: Mesh, mat: Material, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.material_override = mat
	parent_node.add_child(inst)
	return inst
