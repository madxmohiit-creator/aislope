class_name WorldBuilder
extends Node3D

## Builds the Emerald Basin & Twin Fangs open world incrementally so the vector-art
## loading screen animates smoothly. Adds real collision to EVERY hard object (terrain,
## cave pillars & lintel, every tree trunk, every stone, every hard micro-detail) plus
## dynamic RigidBody3D river pebbles, pinecones, and buoyant floating driftwood logs.

signal build_progress(pct: float, stage_text: String)
signal build_complete()

@export var minimap_path: NodePath
@export var registry_path: NodePath
@export var loading_screen_path: NodePath
@export var model_library_path: NodePath
@export var grass_instancer_path: NodePath

var minimap_ref: Control = null
var registry_ref: BiomeRegistry = null
var loading_ref: Node = null
var model_lib_ref: ModelLibrary = null
var grass_ref: GrassInstancer = null

var _tree_col_body: StaticBody3D
var _stone_col_body: StaticBody3D
var _detail_col_body: StaticBody3D

func _ready() -> void:
	if not minimap_path.is_empty():
		minimap_ref = get_node_or_null(minimap_path) as Control
	if not registry_path.is_empty():
		registry_ref = get_node_or_null(registry_path) as BiomeRegistry
	if registry_ref == null:
		registry_ref = get_parent().get_node_or_null("BiomeRegistry") as BiomeRegistry
	if not loading_screen_path.is_empty():
		loading_ref = get_node_or_null(loading_screen_path)
	if loading_ref == null:
		loading_ref = get_parent().get_node_or_null("LoadingScreen")
	if not model_library_path.is_empty():
		model_lib_ref = get_node_or_null(model_library_path) as ModelLibrary
	if model_lib_ref == null:
		model_lib_ref = get_parent().get_node_or_null("ModelLibrary") as ModelLibrary
	if not grass_instancer_path.is_empty():
		grass_ref = get_node_or_null(grass_instancer_path) as GrassInstancer
	if grass_ref == null:
		grass_ref = get_parent().get_node_or_null("GrassInstancer") as GrassInstancer
	if grass_ref:
		grass_ref.clear_obstacles()

	if loading_ref and loading_ref.has_method("set_progress"):
		build_progress.connect(func(pct: float, txt: String) -> void:
			loading_ref.call("set_progress", pct, txt)
		)
	if loading_ref and loading_ref.has_method("mark_complete"):
		build_complete.connect(func() -> void:
			loading_ref.call("mark_complete")
		)

	_tree_col_body = StaticBody3D.new(); _tree_col_body.name = "TreeColliders"; add_child(_tree_col_body)
	_stone_col_body = StaticBody3D.new(); _stone_col_body.name = "StoneColliders"; add_child(_stone_col_body)
	_detail_col_body = StaticBody3D.new(); _detail_col_body.name = "DetailColliders"; add_child(_detail_col_body)

	if registry_ref:
		registry_ref.load_now()

	_build_async()

func _report(pct: float, stage: String) -> void:
	emit_signal("build_progress", pct, stage)

func _build_async() -> void:
	_report(0.08, "Sculpting Emerald Basin & Twin Fangs terrain...")
	await get_tree().process_frame
	_build_terrain()

	_report(0.24, "Filling Azure Lagoon, river & Cascade Falls...")
	await get_tree().process_frame
	_build_water_and_waterfall()

	_report(0.34, "Carving East Mossy Cavern arch & colliders...")
	await get_tree().process_frame
	_build_cave_arch()

	_report(0.42, "Growing 50 unique tree species with trunk colliders...")
	await get_tree().process_frame
	await _populate_trees()

	_report(0.68, "Sculpting 50 stone archetypes with fitted physics shapes...")
	await get_tree().process_frame
	await _populate_stones()

	_report(0.76, "Placing 50 environmental details & interactive flora...")
	await get_tree().process_frame
	await _populate_details()

	_report(0.84, "Instancing smart GPU grass field around rocks & trees...")
	await get_tree().process_frame
	var grass_count := 0
	if grass_ref:
		grass_count = await grass_ref.populate_smart_grass(model_lib_ref, func(frac: float, placed: int) -> void:
			_report(0.84 + frac * 0.11, "Instancing smart grass (%d clumps)..." % placed)
		)

	_report(0.96, "Dropping dynamic pebbles, pinecones & floating driftwood...")
	await get_tree().process_frame
	_spawn_dynamic_physics_props()

	_report(1.0, "Ready to explore Emerald Basin")
	await get_tree().process_frame
	emit_signal("build_complete")
	var real_counts := model_lib_ref.count_real_models() if model_lib_ref else {}
	print("Highvale World Ready: 50 trees, 50 stones, 50 details, %d smart grass clumps, real models=%s" % [grass_count, str(real_counts)])

func _build_terrain() -> void:
	_report(0.12, "Generating PBR height, normal, roughness & AO maps...")
	var grass_pbr := PBRTextureGenerator.build_material_set("grass", 128)
	var rock_pbr := PBRTextureGenerator.build_material_set("rock", 128)
	var snow_pbr := PBRTextureGenerator.build_material_set("snow", 128)
	var sand_pbr := PBRTextureGenerator.build_material_set("sand", 128)
	var world_ao_tex := PBRTextureGenerator.bake_world_ao_and_height_map(192)

	var segs: int = 216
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
		var v0 := float(gz) / float(segs)
		var v1 := float(gz + 1) / float(segs)
		for gx in range(segs):
			var u0 := float(gx) / float(segs)
			var u1 := float(gx + 1) / float(segs)
			var i00 := gz * (segs + 1) + gx
			var i10 := i00 + 1
			var i01 := i00 + (segs + 1)
			var i11 := i01 + 1

			var x0 := u0 * span - TerrainMath.WORLD_HALF_SIZE
			var x1 := u1 * span - TerrainMath.WORLD_HALF_SIZE
			var z0 := v0 * span - TerrainMath.WORLD_HALF_SIZE
			var z1 := v1 * span - TerrainMath.WORLD_HALF_SIZE

			_emit_vertex(st, x0, heights[i00], z0, u0 * 24.0, v0 * 24.0)
			_emit_vertex(st, x1, heights[i10], z0, u1 * 24.0, v0 * 24.0)
			_emit_vertex(st, x0, heights[i01], z1, u0 * 24.0, v1 * 24.0)

			_emit_vertex(st, x1, heights[i10], z0, u1 * 24.0, v0 * 24.0)
			_emit_vertex(st, x1, heights[i11], z1, u1 * 24.0, v1 * 24.0)
			_emit_vertex(st, x0, heights[i01], z1, u0 * 24.0, v1 * 24.0)

	st.generate_normals()
	st.generate_tangents()
	var arr_mesh := st.commit()

	var terrain_mat := ShaderMaterial.new()
	terrain_mat.shader = preload("res://shaders/terrain_triplanar.gdshader")
	terrain_mat.set_shader_parameter("snow_line_y", 74.0)
	terrain_mat.set_shader_parameter("water_level_y", TerrainMath.WATER_LEVEL)
	terrain_mat.set_shader_parameter("world_half_size", TerrainMath.WORLD_HALF_SIZE)
	terrain_mat.set_shader_parameter("tex_scale", 0.14)
	terrain_mat.set_shader_parameter("normal_strength", 1.15)
	terrain_mat.set_shader_parameter("grass_albedo", grass_pbr["albedo"])
	terrain_mat.set_shader_parameter("grass_normal", grass_pbr["normal"])
	terrain_mat.set_shader_parameter("grass_orm", grass_pbr["orm"])
	terrain_mat.set_shader_parameter("rock_albedo", rock_pbr["albedo"])
	terrain_mat.set_shader_parameter("rock_normal", rock_pbr["normal"])
	terrain_mat.set_shader_parameter("rock_orm", rock_pbr["orm"])
	terrain_mat.set_shader_parameter("snow_albedo", snow_pbr["albedo"])
	terrain_mat.set_shader_parameter("snow_normal", snow_pbr["normal"])
	terrain_mat.set_shader_parameter("snow_orm", snow_pbr["orm"])
	terrain_mat.set_shader_parameter("sand_albedo", sand_pbr["albedo"])
	terrain_mat.set_shader_parameter("sand_normal", sand_pbr["normal"])
	terrain_mat.set_shader_parameter("sand_orm", sand_pbr["orm"])
	terrain_mat.set_shader_parameter("world_ao_map", world_ao_tex)

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "EmeraldBasinTerrain"
	mesh_inst.mesh = arr_mesh
	mesh_inst.material_override = terrain_mat
	add_child(mesh_inst)

	var body := StaticBody3D.new()
	body.name = "TerrainCollider"
	var pmat := PhysicsMaterial.new()
	pmat.friction = 0.92
	body.physics_material_override = pmat
	var col := CollisionShape3D.new()
	col.shape = arr_mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)

func _emit_vertex(st: SurfaceTool, x: float, y: float, z: float, u: float, v: float) -> void:
	var n := TerrainMath.sample_normal(x, z, 2.2)
	var slope := rad_to_deg(acos(clampf(n.y, -1.0, 1.0)))
	var col := Color(0.28, 0.45, 0.21)
	if x < -50.0 and z > -60.0 and z < 90.0:
		col = col.lerp(Color(0.36, 0.44, 0.20), 0.65)
	if y >= 24.0 and y < 58.0:
		col = col.lerp(Color(0.16, 0.29, 0.16), clampf((y - 24.0) / 14.0, 0.0, 1.0))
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
	st.set_uv(Vector2(u, v))
	st.set_color(col)
	st.add_vertex(Vector3(x, y, z))

func _build_water_and_waterfall() -> void:
	var water_mat := ShaderMaterial.new()
	water_mat.shader = preload("res://shaders/water_river.gdshader")
	water_mat.set_shader_parameter("is_waterfall", 0.0)
	water_mat.set_shader_parameter("flow_speed", 0.08)
	water_mat.set_shader_parameter("shallow_color", Vector3(0.14, 0.50, 0.58))
	water_mat.set_shader_parameter("deep_color", Vector3(0.05, 0.22, 0.34))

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
		var u0 := float(i) * 0.25
		var u1 := float(i + 1) * 0.25
		st.set_uv(Vector2(0.0, u0)); st.add_vertex(Vector3(cx0 - w0, wy, z0))
		st.set_uv(Vector2(1.0, u0)); st.add_vertex(Vector3(cx0 + w0, wy, z0))
		st.set_uv(Vector2(0.0, u1)); st.add_vertex(Vector3(cx1 - w1, wy, z1))
		st.set_uv(Vector2(1.0, u0)); st.add_vertex(Vector3(cx0 + w0, wy, z0))
		st.set_uv(Vector2(1.0, u1)); st.add_vertex(Vector3(cx1 + w1, wy, z1))
		st.set_uv(Vector2(0.0, u1)); st.add_vertex(Vector3(cx1 - w1, wy, z1))
	st.generate_normals()
	var river := MeshInstance3D.new()
	river.name = "LowerRiverWater"
	river.mesh = st.commit()
	river.material_override = water_mat
	add_child(river)

	var wf_mat := ShaderMaterial.new()
	wf_mat.shader = preload("res://shaders/water_river.gdshader")
	wf_mat.set_shader_parameter("is_waterfall", 1.0)
	wf_mat.set_shader_parameter("flow_speed", 0.42)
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
	var cave_node := StaticBody3D.new()
	cave_node.name = "EastMossyCavern"
	cave_node.position = Vector3(TerrainMath.CAVE_CENTER_X, TerrainMath.CAVE_FLOOR_Y, TerrainMath.CAVE_CENTER_Z)
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.28, 0.32, 0.30)
	rock_mat.roughness = 0.90

	for side in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 2.6; cyl.bottom_radius = 3.4; cyl.height = 14.0
		pillar.mesh = cyl; pillar.material_override = rock_mat
		pillar.position = Vector3(side * 8.2, 5.5, 2.0)
		cave_node.add_child(pillar)

		var pcol := CollisionShape3D.new()
		var pshape := CylinderShape3D.new()
		pshape.radius = 3.0; pshape.height = 14.0
		pcol.shape = pshape; pcol.position = pillar.position
		cave_node.add_child(pcol)

	var lintel := MeshInstance3D.new()
	var box := BoxMesh.new(); box.size = Vector3(20.0, 4.6, 9.0)
	lintel.mesh = box; lintel.material_override = rock_mat
	lintel.position = Vector3(0.0, 11.2, 2.0)
	cave_node.add_child(lintel)

	var lcol := CollisionShape3D.new()
	var lshape := BoxShape3D.new(); lshape.size = box.size
	lcol.shape = lshape; lcol.position = lintel.position
	cave_node.add_child(lcol)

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

func _populate_trees() -> void:
	if registry_ref == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261230

	var bark_mat := StandardMaterial3D.new()
	bark_mat.vertex_color_use_as_albedo = true
	bark_mat.roughness = 0.92
	var leaf_mat := ShaderMaterial.new()
	leaf_mat.shader = preload("res://shaders/foliage_wind.gdshader")

	var tree_root := Node3D.new(); tree_root.name = "Trees_50Species"; add_child(tree_root)
	var total := max(1, registry_ref.trees.size())

	for ti in range(registry_ref.trees.size()):
		var def: Dictionary = registry_ref.trees[ti]
		var target_count := int(def.get("count", 14))
		var min_alt := float(def.get("minAlt", 15.0))
		var max_alt := float(def.get("maxAlt", 70.0))
		var max_slope := float(def.get("maxSlope", 32.0))
		var biome := str(def.get("biome", "conifer_forest"))
		var tr := float(def.get("trunkRadius", 0.35))
		var th := float(def.get("trunkHeight", 9.0))
		var transforms: Array[Transform3D] = []

		for _try in range(target_count * 26):
			if transforms.size() >= target_count:
				break
			var tx := rng.randf_range(-290.0, 290.0)
			var tz := rng.randf_range(-290.0, 290.0)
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
			var xf := Transform3D(basis, Vector3(tx, ty - 0.18, tz))
			transforms.append(xf)

			# Exact trunk collision shape for every single tree
			var col := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = maxf(0.18, tr * sc * 0.92)
			cyl.height = maxf(2.0, th * sc * 0.85)
			col.shape = cyl
			col.position = Vector3(tx, ty + cyl.height * 0.45, tz)
			_tree_col_body.add_child(col)
			if grass_ref:
				grass_ref.register_obstacle(tx, tz, cyl.radius + 0.65)

		if transforms.is_empty():
			continue
		var asset_id := str(def.get("id", ti))
		var real_tree := model_lib_ref.load_mesh_from_model("trees", asset_id) if model_lib_ref else {}
		var c_mm: MultiMeshInstance3D = null
		if not real_tree.is_empty():
			var rm_mat: Material = real_tree["material"] as Material
			c_mm = _spawn_mm(tree_root, "Real_" + asset_id, real_tree["mesh"] as Mesh, rm_mat if rm_mat else leaf_mat, transforms, 260.0)
		else:
			var trunk_mesh := ProceduralAssetFactory.build_tree_trunk(def, 1000 + ti * 31)
			var canopy_mesh := ProceduralAssetFactory.build_tree_canopy(def, 1000 + ti * 31)
			_spawn_mm(tree_root, "Trunk_" + asset_id, trunk_mesh, bark_mat, transforms, 260.0)
			c_mm = _spawn_mm(tree_root, "Canopy_" + asset_id, canopy_mesh, leaf_mat, transforms, 260.0)
		if minimap_ref and minimap_ref.has_method("register_multimesh_instances"):
			minimap_ref.call("register_multimesh_instances", c_mm, Color.html(str(def.get("leafColor", "#2c5f34"))), 2.1)

		if ti % 10 == 9:
			_report(0.42 + (float(ti) / float(total)) * 0.20, "Growing trees & colliders (%d/50 species)..." % (ti + 1))
			await get_tree().process_frame

func _populate_stones() -> void:
	if registry_ref == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261231

	var stone_root := Node3D.new(); stone_root.name = "Stones_50Types"; add_child(stone_root)
	var total := max(1, registry_ref.stones.size())

	for si in range(registry_ref.stones.size()):
		var def: Dictionary = registry_ref.stones[si]
		var target_count := int(def.get("count", 14))
		var min_alt := float(def.get("minAlt", 10.0))
		var max_alt := float(def.get("maxAlt", 145.0))
		var max_slope := float(def.get("maxSlope", 42.0))
		var sink := float(def.get("sinkRatio", 0.40))
		var biome := str(def.get("biome", "valley_meadow"))
		var shape := str(def.get("shape", "boulder"))
		var sx := float(def.get("scaleX", 1.8))
		var sy := float(def.get("scaleY", 1.2))
		var sz := float(def.get("scaleZ", 1.6))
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
			var rot_y := rng.randf_range(0.0, TAU)
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.14, 0.14), rot_y, rng.randf_range(-0.14, 0.14))).scaled(Vector3.ONE * sc)
			var origin := Vector3(rx, ry - sink * sc, rz)
			transforms.append(Transform3D(basis, origin))

			# Fitted collision shape per stone archetype
			var col := CollisionShape3D.new()
			if shape in ["monolith", "basalt_hex"]:
				var cs := CylinderShape3D.new()
				cs.radius = maxf(sx, sz) * 0.46 * sc
				cs.height = maxf(0.6, sy * sc)
				col.shape = cs
				col.position = origin + Vector3(0.0, cs.height * 0.42, 0.0)
			elif shape in ["slab", "layered_shale", "arch_cluster"]:
				var bs := BoxShape3D.new()
				bs.size = Vector3(sx * 0.92 * sc, maxf(0.35, sy * 0.72 * sc), sz * 0.88 * sc)
				col.shape = bs
				col.rotation.y = rot_y
				col.position = origin + Vector3(0.0, bs.size.y * 0.35, 0.0)
			else:
				var ss := SphereShape3D.new()
				ss.radius = maxf(0.28, (sx + sy + sz) / 6.2 * sc)
				col.shape = ss
				col.position = origin + Vector3(0.0, ss.radius * 0.25, 0.0)
			_stone_col_body.add_child(col)
			if grass_ref:
				grass_ref.register_obstacle(rx, rz, maxf(sx, sz) * 0.56 * sc)

		if transforms.is_empty():
			continue
		var s_id := str(def.get("id", si))
		var real_stone := model_lib_ref.load_mesh_from_model("stones", s_id) if model_lib_ref else {}
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		sm.roughness = float(def.get("roughness", 0.84))
		sm.metallic = float(def.get("metallic", 0.04))
		var s_mm: MultiMeshInstance3D = null
		if not real_stone.is_empty():
			var rm_s: Material = real_stone["material"] as Material
			s_mm = _spawn_mm(stone_root, "Real_" + s_id, real_stone["mesh"] as Mesh, rm_s if rm_s else sm, transforms, 240.0)
		else:
			var stone_mesh := ProceduralAssetFactory.build_stone_mesh(def, 5000 + si * 37)
			s_mm = _spawn_mm(stone_root, s_id, stone_mesh, sm, transforms, 240.0)
		if minimap_ref and minimap_ref.has_method("register_multimesh_instances"):
			minimap_ref.call("register_multimesh_instances", s_mm, Color.html(str(def.get("baseColor", "#80868e"))), 1.3)

		if si % 12 == 11:
			_report(0.62 + (float(si) / float(total)) * 0.13, "Placing stone colliders (%d/50 types)..." % (si + 1))
			await get_tree().process_frame

func _populate_details() -> void:
	if registry_ref == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261232

	var leaf_mat := ShaderMaterial.new()
	leaf_mat.shader = preload("res://shaders/foliage_wind.gdshader")
	var detail_mat := StandardMaterial3D.new()
	detail_mat.vertex_color_use_as_albedo = true
	detail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	detail_mat.roughness = 0.85

	var hard_shapes := ["fallen_log", "driftwood", "tree_stump", "stone_cairn", "campfire_ring", "crystal_shard", "stepping_stone"]
	var soft_sway_shapes := ["grass_tuft", "fern_rosette", "reed_stalk", "wildflower_cluster"]

	var detail_root := Node3D.new(); detail_root.name = "Details_50Types"; add_child(detail_root)

	for di in range(registry_ref.details.size()):
		var def: Dictionary = registry_ref.details[di]
		var target_count := int(def.get("count", 20))
		var min_alt := float(def.get("minAlt", 13.0))
		var max_alt := float(def.get("maxAlt", 90.0))
		var max_slope := float(def.get("maxSlope", 32.0))
		var near_water := bool(def.get("nearWater", false))
		var shape := str(def.get("shape", "grass_tuft"))
		var dh := float(def.get("height", 0.5))
		var dr := float(def.get("radius", 0.5))
		var is_hard := shape in hard_shapes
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
			var rot_y := rng.randf_range(0.0, TAU)
			var basis := Basis.from_euler(Vector3(0.0, rot_y, 0.0)).scaled(Vector3.ONE * sc)
			transforms.append(Transform3D(basis, Vector3(dx, dy, dz)))

			# Solid collision for every hard environmental detail one by one
			if is_hard:
				var col := CollisionShape3D.new()
				if shape in ["fallen_log", "driftwood"]:
					var cap := CapsuleShape3D.new()
					cap.radius = maxf(0.16, dh * 0.42 * sc)
					cap.height = maxf(0.8, dr * 1.65 * sc)
					col.shape = cap
					col.rotation = Vector3(0.0, rot_y, PI * 0.5)
					col.position = Vector3(dx, dy + cap.radius * 0.8, dz)
				elif shape == "stepping_stone":
					var bs := BoxShape3D.new()
					bs.size = Vector3(dr * 1.8 * sc, maxf(0.14, dh * sc), dr * 1.8 * sc)
					col.shape = bs
					col.rotation.y = rot_y
					col.position = Vector3(dx, dy + bs.size.y * 0.4, dz)
				else:
					var cs := CylinderShape3D.new()
					cs.radius = maxf(0.22, dr * 0.78 * sc)
					cs.height = maxf(0.32, dh * 0.92 * sc)
					col.shape = cs
					col.position = Vector3(dx, dy + cs.height * 0.45, dz)
				_detail_col_body.add_child(col)
				if grass_ref:
					grass_ref.register_obstacle(dx, dz, maxf(0.45, dr * 1.15 * sc))

		if transforms.is_empty():
			continue
		var d_id := str(def.get("id", di))
		var real_det := model_lib_ref.load_mesh_from_model("details", d_id) if model_lib_ref else {}
		var mat_to_use: Material = leaf_mat if shape in soft_sway_shapes else detail_mat
		if not real_det.is_empty():
			var rm_d: Material = real_det["material"] as Material
			_spawn_mm(detail_root, "Real_" + d_id, real_det["mesh"] as Mesh, rm_d if rm_d else mat_to_use, transforms, 155.0)
		else:
			var det_mesh := ProceduralAssetFactory.build_detail_mesh(def, 9000 + di * 41)
			_spawn_mm(detail_root, d_id, det_mesh, mat_to_use, transforms, 155.0)

		if di % 15 == 14:
			await get_tree().process_frame

func _spawn_dynamic_physics_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261233
	var props_root := Node3D.new(); props_root.name = "DynamicPhysicsProps"; add_child(props_root)

	var stone_phys := PhysicsMaterial.new()
	stone_phys.bounce = 0.25
	stone_phys.friction = 0.78

	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.56, 0.58, 0.60)
	stone_mat.roughness = 0.76

	# 36 kickable/rollable river stones & meadow pebbles around spawn & beach
	for i in range(36):
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(4.0, 32.0)
		var px := TerrainMath.SPAWN_X + cos(ang) * dist
		var pz := TerrainMath.SPAWN_Z + sin(ang) * dist
		if i >= 18:
			px = TerrainMath.LAKE_CENTER_X + cos(ang) * (TerrainMath.LAKE_RADIUS * rng.randf_range(0.95, 1.18))
			pz = TerrainMath.LAKE_CENTER_Z + sin(ang) * (TerrainMath.LAKE_RADIUS * rng.randf_range(0.75, 1.05))
		var py := TerrainMath.sample_height(px, pz)
		var r := rng.randf_range(0.16, 0.34)
		var rb := RigidBody3D.new()
		rb.mass = r * 14.0
		rb.physics_material_override = stone_phys
		rb.position = Vector3(px, py + r + 0.15, pz)
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = r; sm.height = r * 1.75; sm.radial_segments = 10; sm.rings = 6
		mi.mesh = sm; mi.material_override = stone_mat
		rb.add_child(mi)
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new(); sp.radius = r
		cs.shape = sp
		rb.add_child(cs)
		props_root.add_child(rb)

	# 14 buoyant floating driftwood logs in the Azure Lagoon
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.56, 0.44, 0.32)
	wood_mat.roughness = 0.88
	for i in range(14):
		var ang := (float(i) / 14.0) * TAU + rng.randf_range(-0.2, 0.2)
		var rad := TerrainMath.LAKE_RADIUS * rng.randf_range(0.28, 0.78)
		var lx := TerrainMath.LAKE_CENTER_X + cos(ang) * rad * 1.08
		var lz := TerrainMath.LAKE_CENTER_Z + sin(ang) * rad * 0.82
		var bp := BuoyantProp.new()
		bp.mass = 12.0
		bp.position = Vector3(lx, TerrainMath.WATER_LEVEL + 0.15, lz)
		bp.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), PI * 0.5)
		var mi := MeshInstance3D.new()
		var cm := CapsuleMesh.new(); cm.radius = 0.19; cm.height = rng.randf_range(1.6, 2.8)
		mi.mesh = cm; mi.material_override = wood_mat
		bp.add_child(mi)
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new(); cap.radius = cm.radius; cap.height = cm.height
		cs.shape = cap
		bp.add_child(cs)
		props_root.add_child(bp)

	# 18 rollable pinecones / forest pods near spawn overlook
	var cone_mat := StandardMaterial3D.new()
	cone_mat.albedo_color = Color(0.42, 0.26, 0.14)
	cone_mat.roughness = 0.90
	for i in range(18):
		var px := TerrainMath.SPAWN_X + rng.randf_range(-22.0, 22.0)
		var pz := TerrainMath.SPAWN_Z + rng.randf_range(-22.0, 22.0)
		var py := TerrainMath.sample_height(px, pz)
		var r := rng.randf_range(0.11, 0.16)
		var rb := RigidBody3D.new()
		rb.mass = 0.8
		rb.position = Vector3(px, py + r + 0.2, pz)
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = r; sm.height = r * 2.2; sm.radial_segments = 8; sm.rings = 5
		mi.mesh = sm; mi.material_override = cone_mat
		rb.add_child(mi)
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new(); sp.radius = r
		cs.shape = sp
		rb.add_child(cs)
		props_root.add_child(rb)

func _spawn_mm(parent_node: Node3D, node_name: String, mesh: Mesh, mat: Material, transforms: Array[Transform3D], vis_end: float = 0.0) -> MultiMeshInstance3D:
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
	if vis_end > 0.0:
		inst.visibility_range_end = vis_end
		inst.visibility_range_end_margin = 24.0
		inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent_node.add_child(inst)
	return inst
