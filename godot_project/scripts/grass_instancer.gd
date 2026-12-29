class_name GrassInstancer
extends Node3D

## Spatial-chunked GPU geometry instancer for dense, smartly placed open-world grass.
## Uses a fast 2D spatial hash of placed trees, stones, and hard props so grass never
## clips through solid objects, beaches, water, cliffs, or snow peaks.
## Automatically loads real grass_01.glb..grass_04.glb from ModelLibrary if present.

const CHUNKS_PER_SIDE: int = 6
const FIELD_HALF_SIZE: float = 228.0
const OBSTACLE_CELL: float = 6.0
const VISIBILITY_END_M: float = 165.0
const VISIBILITY_MARGIN_M: float = 28.0

var _obstacles: Dictionary = {}
var _grass_meshes: Array[Mesh] = []
var _grass_mats: Array[Material] = []

func clear_obstacles() -> void:
	_obstacles.clear()

func register_obstacle(x: float, z: float, radius: float) -> void:
	var r := maxf(0.35, radius)
	var min_cx := int(floor((x - r) / OBSTACLE_CELL))
	var max_cx := int(floor((x + r) / OBSTACLE_CELL))
	var min_cz := int(floor((z - r) / OBSTACLE_CELL))
	var max_cz := int(floor((z + r) / OBSTACLE_CELL))
	var rec := Vector3(x, z, r)
	for cz in range(min_cz, max_cz + 1):
		for cx in range(min_cx, max_cx + 1):
			var key := Vector2i(cx, cz)
			if not _obstacles.has(key):
				_obstacles[key] = []
			(_obstacles[key] as Array).append(rec)

func _is_blocked_by_obstacle(x: float, z: float, pad: float = 0.25) -> bool:
	var key := Vector2i(int(floor(x / OBSTACLE_CELL)), int(floor(z / OBSTACLE_CELL)))
	if not _obstacles.has(key):
		return false
	for rec in (_obstacles[key] as Array):
		var v: Vector3 = rec
		var dx := x - v.x
		var dz := z - v.y
		var rr := v.z + pad
		if dx * dx + dz * dz < rr * rr:
			return true
	return false

func _prepare_grass_meshes(model_lib: ModelLibrary) -> void:
	_grass_meshes.clear()
	_grass_mats.clear()

	var wind_mat := ShaderMaterial.new()
	wind_mat.shader = preload("res://shaders/foliage_wind.gdshader")

	var defs := [
		{ "id": "grass_01", "height": 0.68, "blades": 11, "spread": 0.32, "width": 0.12, "c_bot": Color(0.16, 0.30, 0.12), "c_top": Color(0.48, 0.72, 0.28) },
		{ "id": "grass_02", "height": 0.86, "blades": 10, "spread": 0.30, "width": 0.10, "c_bot": Color(0.32, 0.30, 0.12), "c_top": Color(0.80, 0.72, 0.32) },
		{ "id": "grass_03", "height": 0.62, "blades": 12, "spread": 0.36, "width": 0.14, "c_bot": Color(0.10, 0.24, 0.13), "c_top": Color(0.30, 0.56, 0.26) },
		{ "id": "grass_04", "height": 0.44, "blades": 10, "spread": 0.24, "width": 0.095, "c_bot": Color(0.30, 0.36, 0.26), "c_top": Color(0.68, 0.75, 0.56) },
	]

	for i in range(defs.size()):
		var d: Dictionary = defs[i]
		var real_entry := model_lib.load_mesh_from_model("grass", str(d["id"])) if model_lib else {}
		if not real_entry.is_empty():
			_grass_meshes.append(real_entry["mesh"] as Mesh)
			var real_mat: Material = real_entry["material"] as Material
			_grass_mats.append(real_mat if real_mat else wind_mat)
		else:
			_grass_meshes.append(_build_curved_clump_mesh(int(d["blades"]), float(d["height"]), float(d["spread"]), float(d["width"]), d["c_bot"], d["c_top"], 300 + i * 53))
			_grass_mats.append(wind_mat)

func _build_curved_clump_mesh(blades: int, h: float, spread: float, width: float, c_bot: Color, c_top: Color, seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for bi in range(blades):
		var yaw := (float(bi) / float(blades)) * TAU + rng.randf_range(-0.32, 0.32)
		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-sin(yaw), 0.0, cos(yaw))
		var ring_t := float(bi % 3) / 2.0
		var base := dir * (spread * lerpf(0.20, 1.0, ring_t))
		var bh := h * lerpf(0.62, 1.24, 1.0 - ring_t * 0.35) * rng.randf_range(0.84, 1.16)
		var bw := width * rng.randf_range(0.85, 1.20)
		var lean := rng.randf_range(0.14, 0.42) * lerpf(0.55, 1.15, ring_t)

		# V-folded spine offset creates a realistic central crease catching sunlight differently
		var crease := dir * (bw * 0.22)
		var p0 := base
		var p1 := base + Vector3(0.0, bh * 0.34, 0.0) + dir * (lean * 0.14)
		var p2 := base + Vector3(0.0, bh * 0.68, 0.0) + dir * (lean * 0.50)
		var tip := base + Vector3(0.0, bh, 0.0) + dir * lean

		var s0 := side * (bw * 0.50)
		var s1 := side * (bw * 0.38)
		var s2 := side * (bw * 0.20)
		var c1 := c_bot.lerp(c_top, 0.40)
		var c2 := c_bot.lerp(c_top, 0.78)
		var n_l := (Vector3(0.0, 0.62, 0.0) + dir * 0.62 - side * 0.42).normalized()
		var n_r := (Vector3(0.0, 0.62, 0.0) + dir * 0.62 + side * 0.42).normalized()

		# Left V-facet (0->1->2->tip)
		st.set_normal(n_l); st.set_color(c_bot); st.add_vertex(p0 - s0)
		st.set_normal(n_l); st.set_color(c_bot); st.add_vertex(p0 + crease)
		st.set_normal(n_l); st.set_color(c1); st.add_vertex(p1 + crease * 0.8)
		st.set_normal(n_l); st.set_color(c_bot); st.add_vertex(p0 - s0)
		st.set_normal(n_l); st.set_color(c1); st.add_vertex(p1 + crease * 0.8)
		st.set_normal(n_l); st.set_color(c1); st.add_vertex(p1 - s1)

		st.set_normal(n_l); st.set_color(c1); st.add_vertex(p1 - s1)
		st.set_normal(n_l); st.set_color(c1); st.add_vertex(p1 + crease * 0.8)
		st.set_normal(n_l); st.set_color(c2); st.add_vertex(p2 + crease * 0.45)
		st.set_normal(n_l); st.set_color(c1); st.add_vertex(p1 - s1)
		st.set_normal(n_l); st.set_color(c2); st.add_vertex(p2 + crease * 0.45)
		st.set_normal(n_l); st.set_color(c2); st.add_vertex(p2 - s2)

		st.set_normal(n_l); st.set_color(c2); st.add_vertex(p2 - s2)
		st.set_normal(n_l); st.set_color(c2); st.add_vertex(p2 + crease * 0.45)
		st.set_normal(n_l); st.set_color(c_top); st.add_vertex(tip)

		# Right V-facet (0->1->2->tip)
		st.set_normal(n_r); st.set_color(c_bot); st.add_vertex(p0 + crease)
		st.set_normal(n_r); st.set_color(c_bot); st.add_vertex(p0 + s0)
		st.set_normal(n_r); st.set_color(c1); st.add_vertex(p1 + s1)
		st.set_normal(n_r); st.set_color(c_bot); st.add_vertex(p0 + crease)
		st.set_normal(n_r); st.set_color(c1); st.add_vertex(p1 + s1)
		st.set_normal(n_r); st.set_color(c1); st.add_vertex(p1 + crease * 0.8)

		st.set_normal(n_r); st.set_color(c1); st.add_vertex(p1 + crease * 0.8)
		st.set_normal(n_r); st.set_color(c1); st.add_vertex(p1 + s1)
		st.set_normal(n_r); st.set_color(c2); st.add_vertex(p2 + s2)
		st.set_normal(n_r); st.set_color(c1); st.add_vertex(p1 + crease * 0.8)
		st.set_normal(n_r); st.set_color(c2); st.add_vertex(p2 + s2)
		st.set_normal(n_r); st.set_color(c2); st.add_vertex(p2 + crease * 0.45)

		st.set_normal(n_r); st.set_color(c2); st.add_vertex(p2 + crease * 0.45)
		st.set_normal(n_r); st.set_color(c2); st.add_vertex(p2 + s2)
		st.set_normal(n_r); st.set_color(c_top); st.add_vertex(tip)

	return st.commit()

func _smart_grass_density(x: float, z: float, h: float, slope: float) -> float:
	if h < TerrainMath.WATER_LEVEL + 0.55 or h > 68.0:
		return 0.0
	if TerrainMath.water_depth_at(x, z) > 0.04:
		return 0.0
	if slope > 31.0:
		return 0.0

	# Clean sandy beach strip right around the Azure Lagoon shoreline
	var lake_d := TerrainMath.distance_to_lake(x, z)
	if lake_d < TerrainMath.LAKE_RADIUS * 1.12 and h < TerrainMath.WATER_LEVEL + 1.35:
		return 0.0

	# Subtle open dirt walking strip right down from Spawn Overlook toward the beach
	if x > TerrainMath.SPAWN_X - 4.0 and x < TerrainMath.SPAWN_X + 18.0 and z < TerrainMath.SPAWN_Z + 4.0 and z > TerrainMath.SPAWN_Z - 24.0:
		var path_d := absf((x - TerrainMath.SPAWN_X) + (z - TerrainMath.SPAWN_Z) * 0.55)
		if path_d < 2.6:
			return 0.0

	# Keep East Mossy Cavern floor stone clean inside arch
	if Vector2(x - TerrainMath.CAVE_CENTER_X, z - TerrainMath.CAVE_CENTER_Z).length() < 9.5:
		return 0.0

	var slope_fac := clampf(1.0 - maxf(0.0, slope - 17.0) / 14.0, 0.0, 1.0)
	var alt_fac := clampf(1.0 - maxf(0.0, h - 46.0) / 22.0, 0.0, 1.0)
	var patch_noise := ProceduralNoise.warped_fbm2(x * 0.042, z * 0.042, 0.55, 3, 4441)
	var clearing := ProceduralNoise.cellular2(x * 0.028, z * 0.028, 9901)
	var meadow_drift := clampf((patch_noise * 0.85 + 0.62) * smoothstep(0.12, 0.48, clearing), 0.0, 1.0)

	# Lush extra fringe just above lagoon & riverbanks
	var moisture := 1.0
	if lake_d < TerrainMath.LAKE_RADIUS * 1.45 or absf(x - TerrainMath.river_center_x(z)) < TerrainMath.river_half_width(z) * 2.4:
		moisture = 1.28

	return clampf(slope_fac * alt_fac * meadow_drift * moisture, 0.0, 1.0)

func _pick_grass_type(x: float, z: float, h: float) -> int:
	if h >= 44.0:
		return 3 # Alpine tundra tussock
	if h >= 25.0:
		return 2 # Forest shade sedge
	var dry_patch := ProceduralNoise.warped_fbm2(x * 0.025 + 17.0, z * 0.025 - 9.0, 0.4, 2, 7717)
	if dry_patch > 0.14:
		return 1 # Golden prairie tuft
	return 0 # Lush emerald meadow blade clump

func populate_smart_grass(model_lib: ModelLibrary, on_progress: Callable = Callable()) -> int:
	_prepare_grass_meshes(model_lib)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261240

	var span := FIELD_HALF_SIZE * 2.0
	var chunk_sz := span / float(CHUNKS_PER_SIDE)
	var attempts_per_chunk := 820
	var total_chunks := CHUNKS_PER_SIDE * CHUNKS_PER_SIDE
	var total_placed := 0
	var chunk_idx := 0

	for cz in range(CHUNKS_PER_SIDE):
		for cx in range(CHUNKS_PER_SIDE):
			var min_x := -FIELD_HALF_SIZE + float(cx) * chunk_sz
			var min_z := -FIELD_HALF_SIZE + float(cz) * chunk_sz

			var buckets_xf: Array = [[], [], [], []]
			var buckets_col: Array = [[], [], [], []]

			for _i in range(attempts_per_chunk):
				var gx := rng.randf_range(min_x, min_x + chunk_sz)
				var gz := rng.randf_range(min_z, min_z + chunk_sz)
				var gh := TerrainMath.sample_height(gx, gz)
				var n := TerrainMath.sample_normal(gx, gz, 1.5)
				var slope := rad_to_deg(acos(clampf(n.y, -1.0, 1.0)))
				var density := _smart_grass_density(gx, gz, gh, slope)
				if density <= 0.08 or rng.randf() > density:
					continue
				if _is_blocked_by_obstacle(gx, gz, 0.25):
					continue

				var gtype := _pick_grass_type(gx, gz, gh)
				var up_vec := Vector3.UP.lerp(n, 0.36).normalized()
				var yaw := rng.randf_range(0.0, TAU)
				var ref_z := Vector3(sin(yaw), 0.0, cos(yaw))
				var right := up_vec.cross(ref_z).normalized()
				var fwd := right.cross(up_vec).normalized()
				var sc_xz := rng.randf_range(0.82, 1.38)
				var sc_y := rng.randf_range(0.74, 1.36) * lerpf(0.78, 1.15, density)
				var basis := Basis(right * sc_xz, up_vec * sc_y, fwd * sc_xz)
				buckets_xf[gtype].append(Transform3D(basis, Vector3(gx, gh - 0.03, gz)))

				var tint_v := rng.randf_range(0.84, 1.16)
				var warm := rng.randf_range(-0.04, 0.05)
				buckets_col[gtype].append(Color(
					clampf(tint_v + warm, 0.65, 1.25),
					clampf(tint_v + warm * 0.4, 0.65, 1.25),
					clampf(tint_v - warm * 0.5, 0.65, 1.25),
					1.0
				))

			var chunk_node := Node3D.new()
			chunk_node.name = "GrassChunk_%d_%d" % [cx, cz]
			chunk_node.position = Vector3(min_x + chunk_sz * 0.5, 0.0, min_z + chunk_sz * 0.5)
			var local_offset := chunk_node.position
			var has_any := false

			for gtype in range(4):
				var xfs: Array = buckets_xf[gtype]
				if xfs.is_empty():
					continue
				has_any = true
				var cols: Array = buckets_col[gtype]
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = true # must be set before instance_count!
				mm.mesh = _grass_meshes[gtype]
				mm.instance_count = xfs.size()
				for k in range(xfs.size()):
					var t: Transform3D = xfs[k]
					t.origin -= local_offset
					mm.set_instance_transform(k, t)
					mm.set_instance_color(k, cols[k])
				var inst := MultiMeshInstance3D.new()
				inst.name = "GrassType_%d" % gtype
				inst.multimesh = mm
				inst.material_override = _grass_mats[gtype]
				inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				inst.visibility_range_end = VISIBILITY_END_M
				inst.visibility_range_end_margin = VISIBILITY_MARGIN_M
				inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				chunk_node.add_child(inst)
				total_placed += xfs.size()

			if has_any:
				add_child(chunk_node)

			chunk_idx += 1
			if chunk_idx % 6 == 0:
				if on_progress.is_valid():
					on_progress.call(float(chunk_idx) / float(total_chunks), total_placed)
				await get_tree().process_frame

	print("GrassInstancer: placed %d smart instanced grass clumps across %d chunks." % [total_placed, total_chunks])
	return total_placed
