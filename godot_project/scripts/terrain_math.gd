class_name TerrainMath
extends RefCounted

const WORLD_HALF_SIZE: float = 280.0
const WATER_LEVEL: float = 12.0
const LAKE_CENTER_X: float = -18.0
const LAKE_CENTER_Z: float = -18.0
const LAKE_RADIUS: float = 38.0
const WATERFALL_Z: float = -62.0
const WATERFALL_TOP_Y: float = 44.0
const CAVE_CENTER_X: float = -62.0
const CAVE_CENTER_Z: float = -84.0
const CAVE_FLOOR_Y: float = 17.5

static func river_center_x(z: float) -> float:
	return sin(z * 0.017) * 26.0 + cos(z * 0.039 + 0.8) * 11.0 + ((z + 18.0) * -0.45 if z < -18.0 else (z + 18.0) * 0.18)

static func river_half_width(z: float) -> float:
	var t := clampf((z + 140.0) / 280.0, 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	return 5.5 + t * 6.5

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
		freq *= 2.04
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
	return Vector2((x - LAKE_CENTER_X) / 1.15, (z - LAKE_CENTER_Z) / 0.92).length()

static func sample_height(x: float, z: float) -> float:
	var broad := fbm(x * 0.0042, z * 0.0042, 4, 101)
	var medium := fbm(x * 0.012, z * 0.012, 4, 223)
	var fine := fbm(x * 0.036, z * 0.036, 3, 577)

	var north := _smoothstep(30.0, -230.0, z)
	var ring := _smoothstep(105.0, 285.0, Vector2(x * 0.95, z - 12.0).length())
	var ridged := ridged_fbm(x * 0.0072, z * 0.0072, 5, 811)
	var crag := ridged_fbm(x * 0.019, z * 0.019, 3, 947)

	var h := 16.5 + broad * 14.0 + medium * 5.2 + fine * 1.25
	h += pow(north, 1.45) * (28.0 + ridged * 82.0 + crag * 18.0)
	h += pow(ring, 1.3) * (22.0 + ridged * 58.0 + crag * 12.0)

	h += exp(-((x - 74.0) * (x - 74.0) + (z + 188.0) * (z + 188.0)) / 5600.0) * 84.0
	h += exp(-((x + 92.0) * (x + 92.0) + (z + 198.0) * (z + 198.0)) / 6200.0) * 92.0
	h += exp(-((x - CAVE_CENTER_X) * (x - CAVE_CENTER_X) + (z - (CAVE_CENTER_Z - 26.0)) * (z - (CAVE_CENTER_Z - 26.0))) / 1550.0) * 44.0

	var wf_x := river_center_x(WATERFALL_Z)
	var near_wf := exp(-((x - wf_x) * (x - wf_x)) / 2800.0)
	var above_wf := _smoothstep(-WATERFALL_Z - 6.0, -WATERFALL_Z + 18.0, -z)
	if z < WATERFALL_Z + 14.0:
		var target := WATERFALL_TOP_Y + 4.0 + medium * 4.0 + fine * 1.2
		h = maxf(h, target * near_wf * above_wf + h * (1.0 - near_wf * above_wf))

	var r_dist := absf(x - river_center_x(z))
	var r_w := river_half_width(z)
	var canyon := _smoothstep(r_w * 3.8, r_w * 0.4, r_dist)
	var core := _smoothstep(r_w * 1.15, 0.0, r_dist)
	var bed := (WATERFALL_TOP_Y - 1.2) if z < WATERFALL_Z else (WATER_LEVEL - 3.0)
	var r_str := 0.55 if z < WATERFALL_Z else 1.0
	h = h * (1.0 - canyon * 0.58 * r_str) + (bed + 7.2) * (canyon * 0.58 * r_str)
	h = h * (1.0 - core * 0.85 * r_str) + bed * (core * 0.85 * r_str)

	var l_carve := _smoothstep(LAKE_RADIUS * 1.55, LAKE_RADIUS * 0.45, distance_to_lake(x, z))
	h = h * (1.0 - l_carve) + (WATER_LEVEL - 4.4) * l_carve

	var spawn_flat := _smoothstep(18.0, 4.0, Vector2(x - 10.0, z - 44.0).length())
	h = h * (1.0 - spawn_flat) + 18.2 * spawn_flat

	var cave_flat := _smoothstep(18.0, 7.0, Vector2(x - CAVE_CENTER_X, z - (CAVE_CENTER_Z + 9.0)).length())
	h = h * (1.0 - cave_flat * 0.85) + CAVE_FLOOR_Y * (cave_flat * 0.85)

	return maxf(WATER_LEVEL - 5.2, h)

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
	if Vector2(x - CAVE_CENTER_X, z - CAVE_CENTER_Z).length() < 12.0:
		return "Cliff Cavern Mouth"
	if h < WATER_LEVEL + 0.9 and distance_to_lake(x, z) < LAKE_RADIUS * 1.15:
		return "Alpine Lake Shore"
	if absf(x - river_center_x(z)) < river_half_width(z) * 1.45 and h < WATER_LEVEL + 4.0:
		return "Eroded Riverbed"
	var s := slope_deg(x, z)
	if h >= 90.0 or (h >= 70.0 and s < 64.0):
		return "Glacial Snow Peak"
	if h >= 54.0 or s >= 38.0:
		return "Granite Crags"
	if h >= 34.0:
		return "Subalpine Timberline"
	if h >= 21.5:
		return "Dense Conifer Forest"
	return "Valley Meadow"
