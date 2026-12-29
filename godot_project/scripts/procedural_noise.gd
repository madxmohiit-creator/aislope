class_name ProceduralNoise
extends RefCounted

## Comprehensive deterministic procedural noise suite for Highvale (Godot 4.4).
## Provides Value/Gradient 2D, fBm, Ridged Multifractal, Billow, Domain-Warped fBm,
## Cellular/Voronoi noise, and GPU FastNoiseLite seamless NoiseTexture2D helpers.

static func hash2i(ix: int, iz: int, seed_v: int) -> float:
	var h: int = (ix * 374761393 + iz * 668265263 + seed_v * 1442695041) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = (h ^ (h >> 16)) & 0xFFFFFFFF
	return float(h & 0xFFFFFF) / float(0xFFFFFF)

static func hash2_vec(ix: int, iz: int, seed_v: int) -> Vector2:
	var a := hash2i(ix, iz, seed_v)
	var b := hash2i(ix + 31, iz - 17, seed_v + 59)
	return Vector2(a, b)

static func value2(x: float, z: float, seed_v: int) -> float:
	var ix := int(floor(x))
	var iz := int(floor(z))
	var fx := x - float(ix)
	var fz := z - float(iz)
	var ux := fx * fx * fx * (fx * (fx * 6.0 - 15.0) + 10.0)
	var uz := fz * fz * fz * (fz * (fz * 6.0 - 15.0) + 10.0)
	var a := hash2i(ix, iz, seed_v)
	var b := hash2i(ix + 1, iz, seed_v)
	var c := hash2i(ix, iz + 1, seed_v)
	var d := hash2i(ix + 1, iz + 1, seed_v)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uz) * 2.0 - 1.0

static func fbm2(x: float, z: float, octaves: int = 4, seed_v: int = 101, lacunarity: float = 2.03, gain: float = 0.5) -> float:
	var sum := 0.0
	var amp := 0.5
	var freq := 1.0
	var norm := 0.0
	for i in range(octaves):
		sum += value2(x * freq, z * freq, seed_v + i * 97) * amp
		norm += amp
		amp *= gain
		freq *= lacunarity
	return sum / maxf(0.0001, norm)

static func billow2(x: float, z: float, octaves: int = 4, seed_v: int = 211) -> float:
	var sum := 0.0
	var amp := 0.5
	var freq := 1.0
	var norm := 0.0
	for i in range(octaves):
		var n := absf(value2(x * freq, z * freq, seed_v + i * 103)) * 2.0 - 1.0
		sum += n * amp
		norm += amp
		amp *= 0.5
		freq *= 2.04
	return sum / maxf(0.0001, norm)

static func ridged2(x: float, z: float, octaves: int = 5, seed_v: int = 811) -> float:
	var sum := 0.0
	var amp := 0.55
	var freq := 1.0
	var weight := 1.0
	var norm := 0.0
	for i in range(octaves):
		var n := 1.0 - absf(value2(x * freq, z * freq, seed_v + i * 131))
		n = n * n * weight
		weight = clampf(n * 1.65, 0.15, 1.0)
		sum += n * amp
		norm += amp
		amp *= 0.5
		freq *= 2.12
	return sum / maxf(0.0001, norm)

static func warped_fbm2(x: float, z: float, warp_strength: float = 0.65, octaves: int = 4, seed_v: int = 409) -> float:
	# Organic domain warping eliminates grid-aligned hills and produces sinuous landforms
	var qx := fbm2(x + 1.7, z + 9.2, 2, seed_v + 17)
	var qz := fbm2(x + 8.3, z + 2.8, 2, seed_v + 43)
	return fbm2(x + qx * warp_strength, z + qz * warp_strength, octaves, seed_v)

static func cellular2(x: float, z: float, seed_v: int = 613) -> float:
	# Returns normalized distance [0..1] to nearest feature point (Voronoi cells)
	var ix := int(floor(x))
	var iz := int(floor(z))
	var fx := x - float(ix)
	var fz := z - float(iz)
	var min_d2 := 8.0
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var rnd := hash2_vec(ix + dx, iz + dz, seed_v)
			var px := float(dx) + rnd.x - fx
			var pz := float(dz) + rnd.y - fz
			var d2 := px * px + pz * pz
			if d2 < min_d2:
				min_d2 = d2
	return clampf(sqrt(min_d2), 0.0, 1.0)

static func make_seamless_noise_tex(res: int = 256, seed_v: int = 1337, freq: float = 0.025, octaves: int = 4, cellular: bool = false) -> NoiseTexture2D:
	var fnl := FastNoiseLite.new()
	fnl.seed = seed_v
	fnl.frequency = freq
	fnl.noise_type = FastNoiseLite.TYPE_CELLULAR if cellular else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fnl.fractal_type = FastNoiseLite.FRACTAL_NONE if cellular else FastNoiseLite.FRACTAL_FBM
	fnl.fractal_octaves = octaves
	var nt := NoiseTexture2D.new()
	nt.width = res
	nt.height = res
	nt.seamless = true
	nt.noise = fnl
	return nt
