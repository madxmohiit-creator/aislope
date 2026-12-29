class_name PBRTextureGenerator
extends RefCounted

## Generates seamless tileable PBR texture sets (Albedo, Height, Tangent-Space Normal,
## Packed Ambient Occlusion + Roughness) plus a world-space Terrain Height/AO/Moisture/Slope map.

static func _tile_fbm(u: float, v: float, freq: float, octaves: int, seed_v: int) -> float:
	# Seamless 2D periodic sampling using 4-corner bilinear torus mapping via FastNoiseLite
	var sum := 0.0
	var amp := 0.5
	var norm := 0.0
	var f := freq
	for o in range(octaves):
		var a := ProceduralNoise.value2(u * f, v * f, seed_v + o * 73)
		var b := ProceduralNoise.value2((u - 1.0) * f, v * f, seed_v + o * 73)
		var c := ProceduralNoise.value2(u * f, (v - 1.0) * f, seed_v + o * 73)
		var d := ProceduralNoise.value2((u - 1.0) * f, (v - 1.0) * f, seed_v + o * 73)
		var wu := u * u * (3.0 - 2.0 * u)
		var wv := v * v * (3.0 - 2.0 * v)
		var n := lerpf(lerpf(a, b, wu), lerpf(c, d, wu), wv)
		sum += n * amp
		norm += amp
		amp *= 0.5
		f *= 2.0
	return clampf((sum / maxf(0.0001, norm)) * 0.5 + 0.5, 0.0, 1.0)

static func _tile_cellular(u: float, v: float, cells: int, seed_v: int) -> float:
	var gx := u * float(cells)
	var gz := v * float(cells)
	var ix := int(floor(gx))
	var iz := int(floor(gz))
	var fx := gx - float(ix)
	var fz := gz - float(iz)
	var min_d2 := 8.0
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var cx := (ix + dx + cells) % cells
			var cz := (iz + dz + cells) % cells
			var rnd := ProceduralNoise.hash2_vec(cx, cz, seed_v)
			var px := float(dx) + rnd.x - fx
			var pz := float(dz) + rnd.y - fz
			var d2 := px * px + pz * pz
			if d2 < min_d2:
				min_d2 = d2
	return clampf(sqrt(min_d2), 0.0, 1.0)

static func _build_normal_and_orm(heights: PackedFloat32Array, res: int, strength: float, base_rough: float, rough_span: float, ao_strength: float) -> Dictionary:
	var n_img := Image.create(res, res, false, Image.FORMAT_RGB8)
	var orm_img := Image.create(res, res, false, Image.FORMAT_RGB8)

	for y in range(res):
		var ym := (y - 1 + res) % res
		var yp := (y + 1) % res
		var ym2 := (y - 3 + res) % res
		var yp2 := (y + 3) % res
		for x in range(res):
			var xm := (x - 1 + res) % res
			var xp := (x + 1) % res
			var xm2 := (x - 3 + res) % res
			var xp2 := (x + 3) % res

			var h_c := heights[y * res + x]
			var h_l := heights[y * res + xm]
			var h_r := heights[y * res + xp]
			var h_u := heights[ym * res + x]
			var h_d := heights[yp * res + x]

			# Sobel-style normal from heightfield
			var dx := (h_l - h_r) * strength
			var dy := (h_u - h_d) * strength
			var n := Vector3(dx, dy, 1.0).normalized()
			n_img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))

			# Cavity ambient occlusion from local vs wider neighborhood average
			var avg := (
				heights[y * res + xm2] + heights[y * res + xp2] +
				heights[ym2 * res + x] + heights[yp2 * res + x] +
				heights[ym * res + xm] + heights[yp * res + xp]
			) / 6.0
			var cavity := clampf(1.0 - maxf(0.0, avg - h_c) * ao_strength, 0.30, 1.0)
			# Crevices slightly rougher, raised polished crests slightly smoother
			var rough := clampf(base_rough + (0.5 - h_c) * rough_span, 0.14, 0.98)
			orm_img.set_pixel(x, y, Color(cavity, rough, h_c, 1.0))

	return {
		"normal": ImageTexture.create_from_image(n_img),
		"orm": ImageTexture.create_from_image(orm_img),
	}

static func build_material_set(kind: String, res: int = 128) -> Dictionary:
	## Returns { "albedo": ImageTexture, "normal": ImageTexture, "orm": ImageTexture }
	## ORM packing: R = Ambient Occlusion, G = Roughness, B = Height Map.
	var alb_img := Image.create(res, res, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(res * res)

	var c_dark := Color(0.18, 0.28, 0.12)
	var c_mid := Color(0.28, 0.44, 0.19)
	var c_light := Color(0.42, 0.58, 0.24)
	var norm_strength := 3.4
	var base_rough := 0.86
	var rough_span := 0.18
	var ao_str := 3.2
	var seed_v := 101

	if kind == "rock":
		c_dark = Color(0.24, 0.25, 0.27)
		c_mid = Color(0.42, 0.43, 0.45)
		c_light = Color(0.62, 0.60, 0.56)
		norm_strength = 6.2
		base_rough = 0.82
		rough_span = 0.24
		ao_str = 4.2
		seed_v = 409
	elif kind == "snow":
		c_dark = Color(0.76, 0.83, 0.90)
		c_mid = Color(0.88, 0.92, 0.96)
		c_light = Color(0.97, 0.98, 1.0)
		norm_strength = 2.6
		base_rough = 0.62
		rough_span = 0.28
		ao_str = 2.4
		seed_v = 733
	elif kind == "sand":
		c_dark = Color(0.50, 0.42, 0.30)
		c_mid = Color(0.68, 0.59, 0.44)
		c_light = Color(0.80, 0.72, 0.56)
		norm_strength = 2.8
		base_rough = 0.80
		rough_span = 0.20
		ao_str = 2.6
		seed_v = 919

	for y in range(res):
		var v := float(y) / float(res)
		for x in range(res):
			var u := float(x) / float(res)
			var h := 0.5
			if kind == "rock":
				var f1 := _tile_fbm(u, v, 4.0, 4, seed_v)
				var cell := 1.0 - _tile_cellular(u, v, 6, seed_v + 19)
				var strata := sin((v + f1 * 0.25) * TAU * 3.0) * 0.5 + 0.5
				h = clampf(f1 * 0.46 + cell * 0.34 + strata * 0.20, 0.0, 1.0)
			elif kind == "grass":
				var macro := _tile_fbm(u, v, 4.0, 3, seed_v)
				var fine := _tile_fbm(u, v, 14.0, 3, seed_v + 41)
				var blades := _tile_cellular(u, v, 16, seed_v + 83)
				h = clampf(macro * 0.34 + fine * 0.36 + (1.0 - blades) * 0.30, 0.0, 1.0)
			elif kind == "snow":
				var drift := _tile_fbm(u, v, 3.0, 3, seed_v)
				var grain := _tile_fbm(u, v, 18.0, 2, seed_v + 55)
				h = clampf(drift * 0.72 + grain * 0.28, 0.0, 1.0)
			else:
				var ripple := sin((v + _tile_fbm(u, v, 3.0, 2, seed_v) * 0.18) * TAU * 5.0) * 0.5 + 0.5
				var speck := _tile_fbm(u, v, 16.0, 3, seed_v + 67)
				h = clampf(ripple * 0.42 + speck * 0.58, 0.0, 1.0)

			heights[y * res + x] = h
			var col := c_dark.lerp(c_mid, smoothstep(0.18, 0.56, h))
			col = col.lerp(c_light, smoothstep(0.56, 0.90, h))
			alb_img.set_pixel(x, y, col)

	var packed := _build_normal_and_orm(heights, res, norm_strength, base_rough, rough_span, ao_str)
	return {
		"albedo": ImageTexture.create_from_image(alb_img),
		"normal": packed["normal"],
		"orm": packed["orm"],
	}

static func bake_world_ao_and_height_map(res: int = 192) -> ImageTexture:
	## Bakes world-space terrain diagnostics across [-WORLD_HALF_SIZE, WORLD_HALF_SIZE]:
	## R = normalized height [0..1]
	## G = horizon/valley ambient occlusion [0.28..1.0] (darkens canyons, coves, cliff bases)
	## B = moisture/water proximity [0..1]
	## A = slope factor [0..1]
	var img := Image.create(res, res, false, Image.FORMAT_RGBA8)
	var span := TerrainMath.WORLD_HALF_SIZE * 2.0
	var hgrid := PackedFloat32Array()
	hgrid.resize(res * res)

	for py in range(res):
		var wz := (float(py) / float(res - 1)) * span - TerrainMath.WORLD_HALF_SIZE
		for px in range(res):
			var wx := (float(px) / float(res - 1)) * span - TerrainMath.WORLD_HALF_SIZE
			hgrid[py * res + px] = TerrainMath.sample_height(wx, wz)

	for py in range(res):
		var wz := (float(py) / float(res - 1)) * span - TerrainMath.WORLD_HALF_SIZE
		for px in range(res):
			var wx := (float(px) / float(res - 1)) * span - TerrainMath.WORLD_HALF_SIZE
			var h := hgrid[py * res + px]
			var h_norm := clampf(h / 180.0, 0.0, 1.0)

			# 8-direction horizon Ambient Occlusion scan
			var occ := 0.0
			for d in range(8):
				var ang := (float(d) / 8.0) * TAU
				var dx := cos(ang)
				var dz := sin(ang)
				var max_elev := 0.0
				for step_i in range(1, 5):
					var sx := clampi(px + int(round(dx * float(step_i * 3))), 0, res - 1)
					var sz := clampi(py + int(round(dz * float(step_i * 3))), 0, res - 1)
					var dh := hgrid[sz * res + sx] - h
					var dist_m := float(step_i * 3) * (span / float(res - 1))
					max_elev = maxf(max_elev, atan2(maxf(0.0, dh), dist_m))
				occ += sin(max_elev)
			var ao := clampf(1.0 - (occ / 8.0) * 1.15, 0.28, 1.0)

			var lake_d := TerrainMath.distance_to_lake(wx, wz)
			var r_dist := absf(wx - TerrainMath.river_center_x(wz))
			var moist := 0.0
			if lake_d < TerrainMath.LAKE_RADIUS * 1.38:
				moist = maxf(moist, clampf(1.0 - (lake_d - TerrainMath.LAKE_RADIUS * 0.9) / (TerrainMath.LAKE_RADIUS * 0.48), 0.0, 1.0))
			var rw := TerrainMath.river_half_width(wz)
			if r_dist < rw * 2.2:
				moist = maxf(moist, clampf(1.0 - r_dist / (rw * 2.2), 0.0, 1.0))

			var s := clampf(TerrainMath.slope_deg(wx, wz) / 70.0, 0.0, 1.0)
			img.set_pixel(px, py, Color(h_norm, ao, moist, s))

	return ImageTexture.create_from_image(img)
