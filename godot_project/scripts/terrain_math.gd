class_name TerrainMath
extends RefCounted

## Remade open-world heightfield: Emerald Basin & Twin Fangs (680m x 680m playable core).
## Features a deep swimmable Azure Lagoon, braided canyon river, wide Cascade Falls,
## East Mossy Cavern terrace, West Birch/Maple plateau, and twin snow-capped peaks.

const WORLD_HALF_SIZE: float = 340.0
const WATER_LEVEL: float = 14.0
const LAKE_CENTER_X: float = 24.0
const LAKE_CENTER_Z: float = 12.0
const LAKE_RADIUS: float = 52.0
const WATERFALL_Z: float = -78.0
const WATERFALL_TOP_Y: float = 52.0
const CAVE_CENTER_X: float = 106.0
const CAVE_CENTER_Z: float = -86.0
const CAVE_FLOOR_Y: float = 20.5
const SPAWN_X: float = -32.0
const SPAWN_Z: float = 66.0

static func river_center_x(z: float) -> float:
	# Enters from NW glacier valley, feeds the Azure Lagoon at (24, 12), winds south
	if z < 12.0:
		return 24.0 + (z - 12.0) * 0.42 + sin(z * 0.022) * 18.0 + cos(z * 0.048) * 7.0
	return 24.0 - (z - 12.0) * 0.24 + sin((z - 12.0) * 0.025) * 24.0 + cos(z * 0.05) * 6.0

static func river_half_width(z: float) -> float:
	var t := clampf((z + 180.0) / 360.0, 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	return 6.8 + t * 8.2

static func _smoothstep(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func _hash2(ix: int, iz: int, seed_v: int) -> float:
	var h: int = (ix * 374761393 + iz * 668265263 + seed_v * 1442695041) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = (h ^ (h >> 16)) & 0xFFFFFFFF
	return float(h & 0xFFFFFF) / float(0xFFFFFF)

static func _value_noise(x: float, z: float, seed_v: int) -> float:
	var ix := int(floor(x))
	var iz := int(floor(z))
	var fx := x - float(ix)
	var fz := z - float(iz)
	var ux := fx * fx * fx * (fx * (fx * 6.0 - 15.0) + 10.0)
	var uz := fz * fz * fz * (fz * (fz * 6.0 - 15.0) + 10.0)
	var a := _hash2(ix, iz, seed_v)
	var b := _hash2(ix + 1, iz, seed_v)
	var c := _hash2(ix, iz + 1, seed_v)
	var d := _hash2(ix + 1, iz + 1, seed_v)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uz) * 2.0 - 1.0

static func fbm(x: float, z: float, octaves: int, seed_v: int) -> float:
	var sum := 0.0
	var amp := 0.5
	var freq := 1.0
	var norm := 0.0
	for i in range(octaves):
		sum += _value_noise(x * freq, z * freq, seed_v + i * 97) * amp
		norm += amp
		amp *= 0.5
		freq *= 2.03
	return sum / norm

static func ridged_fbm(x: float, z: float, octaves: int, seed_v: int) -> float:
	var sum := 0.0
	var amp := 0.55
	var freq := 1.0
	var weight := 1.0
	var norm := 0.0
	for i in range(octaves):
		var n := 1.0 - absf(_value_noise(x * freq, z * freq, seed_v + i * 131))
		n = n * n * weight
		weight = clampf(n * 1.65, 0.15, 1.0)
		sum += n * amp
		norm += amp
		amp *= 0.5
		freq *= 2.12
	return sum / norm

static func distance_to_lake(x: float, z: float) -> float:
	return Vector2((x - LAKE_CENTER_X) / 1.18, (z - LAKE_CENTER_Z) / 0.90).length()

static func sample_height(x: float, z: float) -> float:
	var broad := fbm(x * 0.0038, z * 0.0038, 4, 307)
	var medium := fbm(x * 0.011, z * 0.011, 4, 619)
	var fine := fbm(x * 0.032, z * 0.032, 3, 911)

	var north := _smoothstep(45.0, -255.0, z)
	var ring := _smoothstep(135.0, 345.0, Vector2(x * 0.96, z - 8.0).length())
	var ridged := ridged_fbm(x * 0.0068, z * 0.0068, 5, 1217)
	var crag := ridged_fbm(x * 0.018, z * 0.018, 3, 1543)

	var h := 19.2 + broad * 15.0 + medium * 5.8 + fine * 1.35
	h += pow(north, 1.38) * (30.0 + ridged * 86.0 + crag * 18.0)
	h += pow(ring, 1.28) * (26.0 + ridged * 64.0 + crag * 14.0)

	# Mount Valen (NE glacier peak) & Mount Solis (NW glacier peak)
	h += exp(-((x - 132.0) * (x - 132.0) + (z + 218.0) * (z + 218.0)) / 6800.0) * 96.0
	h += exp(-((x + 138.0) * (x + 138.0) + (z + 212.0) * (z + 212.0)) / 6400.0) * 88.0

	# Western sunlit birch & maple plateau
	var west_plat := exp(-((x + 112.0) * (x + 112.0) + (z - 18.0) * (z - 18.0)) / 4200.0)
	h = h * (1.0 - west_plat * 0.65) + (28.5 + medium * 2.5) * (west_plat * 0.65)

	# Eastern cliff headland behind cavern
	h += exp(-((x - (CAVE_CENTER_X + 26.0)) * (x - (CAVE_CENTER_X + 26.0)) + (z - CAVE_CENTER_Z) * (z - CAVE_CENTER_Z)) / 1850.0) * 52.0

	# Upper plateau feeding Cascade Falls
	var wf_x := river_center_x(WATERFALL_Z)
	var near_wf := exp(-((x - wf_x) * (x - wf_x)) / 3200.0)
	var above_wf := _smoothstep(-WATERFALL_Z - 6.0, -WATERFALL_Z + 18.0, -z)
	if z < WATERFALL_Z + 14.0:
		var target := WATERFALL_TOP_Y + 4.5 + medium * 4.2 + fine * 1.1
		h = maxf(h, target * near_wf * above_wf + h * (1.0 - near_wf * above_wf))

	# Eroded river canyon & swimmable lower channel
	var r_dist := absf(x - river_center_x(z))
	var r_w := river_half_width(z)
	var canyon := _smoothstep(r_w * 3.8, r_w * 0.45, r_dist)
	var core := _smoothstep(r_w * 1.25, 0.0, r_dist)
	var bed := (WATERFALL_TOP_Y - 1.4) if z < WATERFALL_Z else (WATER_LEVEL - 4.2)
	var r_str := 0.55 if z < WATERFALL_Z else 1.0
	h = h * (1.0 - canyon * 0.56 * r_str) + (bed + 7.4) * (canyon * 0.56 * r_str)
	h = h * (1.0 - core * 0.88 * r_str) + bed * (core * 0.88 * r_str)

	# Deep swimmable Azure Lagoon with gently sloped sandy beach
	var lake_d := distance_to_lake(x, z)
	var beach := _smoothstep(LAKE_RADIUS * 1.55, LAKE_RADIUS * 0.85, lake_d)
	var basin := _smoothstep(LAKE_RADIUS * 1.02, LAKE_RADIUS * 0.25, lake_d)
	h = h * (1.0 - beach * 0.65) + (WATER_LEVEL + 1.4) * (beach * 0.65)
	h = h * (1.0 - basin) + (WATER_LEVEL - 7.2) * basin

	# Gently leveled spawn overlook with slope leading down to beach
	var spawn_flat := _smoothstep(22.0, 6.0, Vector2(x - SPAWN_X, z - SPAWN_Z).length())
	h = h * (1.0 - spawn_flat) + 18.8 * spawn_flat

	# Eastern Mossy Cavern entry terrace
	var cave_flat := _smoothstep(20.0, 8.0, Vector2(x - CAVE_CENTER_X, z - (CAVE_CENTER_Z + 10.0)).length())
	h = h * (1.0 - cave_flat * 0.88) + CAVE_FLOOR_Y * (cave_flat * 0.88)

	return maxf(WATER_LEVEL - 7.8, h)

static func water_depth_at(x: float, z: float) -> float:
	var h := sample_height(x, z)
	if z < WATERFALL_Z and absf(x - river_center_x(z)) < river_half_width(z) * 1.1:
		return maxf(0.0, (WATERFALL_TOP_Y - 0.3) - h)
	var in_lake := distance_to_lake(x, z) < LAKE_RADIUS * 1.14
	var in_river := z >= WATERFALL_Z - 4.0 and absf(x - river_center_x(z)) < river_half_width(z) * 1.28
	if in_lake or in_river:
		return maxf(0.0, WATER_LEVEL - h)
	return 0.0

static func water_surface_y_at(x: float, z: float) -> float:
	if z < WATERFALL_Z and absf(x - river_center_x(z)) < river_half_width(z) * 1.1:
		return WATERFALL_TOP_Y - 0.3
	return WATER_LEVEL

static func sample_normal(x: float, z: float, step_m: float = 1.6) -> Vector3:
	var h_l := sample_height(x - step_m, z)
	var h_r := sample_height(x + step_m, z)
	var h_d := sample_height(x, z - step_m)
	var h_u := sample_height(x, z + step_m)
	return Vector3(h_l - h_r, 2.0 * step_m, h_d - h_u).normalized()

static func slope_deg(x: float, z: float) -> float:
	var n := sample_normal(x, z)
	return rad_to_deg(acos(clampf(n.y, -1.0, 1.0)))

static func classify_biome(x: float, z: float, h: float) -> String:
	if water_depth_at(x, z) >= 0.78:
		return "Azure Lagoon (Swimming)" if distance_to_lake(x, z) < LAKE_RADIUS * 1.14 else "River Channel (Swimming)"
	if Vector2(x - CAVE_CENTER_X, z - CAVE_CENTER_Z).length() < 15.0:
		return "East Mossy Cavern"
	if h < WATER_LEVEL + 1.6 and distance_to_lake(x, z) < LAKE_RADIUS * 1.25:
		return "Lagoon Beach"
	if absf(x - river_center_x(z)) < river_half_width(z) * 1.55 and h < WATER_LEVEL + 4.5:
		return "Eroded Riverbed"
	var s := slope_deg(x, z)
	if h >= 98.0 or (h >= 74.0 and s < 64.0):
		return "Glacial Snow Peak"
	if h >= 58.0 or s >= 38.0:
		return "Granite Crags"
	if h >= 40.0:
		return "Subalpine Timberline"
	if x < -52.0 and z > -60.0 and z < 90.0:
		return "Birch & Maple Terrace"
	if h >= 23.0:
		return "Dense Conifer Forest"
	return "Emerald Meadow"
