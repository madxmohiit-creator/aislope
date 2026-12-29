class_name ErosionEngine
extends RefCounted

var inertia: float = 0.08
var sediment_capacity_factor: float = 4.0
var min_sediment_capacity: float = 0.01
var erode_speed: float = 0.30
var deposit_speed: float = 0.25
var evaporate_speed: float = 0.015
var gravity: float = 9.81
var max_steps: int = 56

func erode(heightmap: PackedFloat32Array, map_size: int, iterations: int, seed_value: int = 1337) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var flow_mask := PackedFloat32Array()
	flow_mask.resize(map_size * map_size)

	for _i in range(iterations):
		var pos_x: float = rng.randf_range(1.0, float(map_size - 2))
		var pos_y: float = rng.randf_range(1.0, float(map_size - 2))
		var dir_x: float = 0.0
		var dir_y: float = 0.0
		var speed: float = 1.0
		var water: float = 1.0
		var sediment: float = 0.0

		for _step in range(max_steps):
			var node_x: int = int(pos_x)
			var node_y: int = int(pos_y)
			if node_x < 1 or node_x >= map_size - 2 or node_y < 1 or node_y >= map_size - 2:
				break

			var ox: float = pos_x - float(node_x)
			var oy: float = pos_y - float(node_y)
			var idx: int = node_y * map_size + node_x

			var h_nw: float = heightmap[idx]
			var h_ne: float = heightmap[idx + 1]
			var h_sw: float = heightmap[idx + map_size]
			var h_se: float = heightmap[idx + map_size + 1]

			var gx: float = (h_ne - h_nw) * (1.0 - oy) + (h_se - h_sw) * oy
			var gy: float = (h_sw - h_nw) * (1.0 - ox) + (h_se - h_ne) * ox
			var h_old: float = lerp(lerp(h_nw, h_ne, ox), lerp(h_sw, h_se, ox), oy)

			dir_x = dir_x * inertia - gx * (1.0 - inertia)
			dir_y = dir_y * inertia - gy * (1.0 - inertia)
			var length: float = sqrt(dir_x * dir_x + dir_y * dir_y)
			if length < 0.0001:
				break
			dir_x /= length
			dir_y /= length

			pos_x += dir_x
			pos_y += dir_y
			var nx: int = int(pos_x)
			var ny: int = int(pos_y)
			if nx < 1 or nx >= map_size - 2 or ny < 1 or ny >= map_size - 2:
				break

			var nox: float = pos_x - float(nx)
			var noy: float = pos_y - float(ny)
			var nidx: int = ny * map_size + nx
			var h_new: float = lerp(
				lerp(heightmap[nidx], heightmap[nidx + 1], nox),
				lerp(heightmap[nidx + map_size], heightmap[nidx + map_size + 1], nox),
				noy
			)
			var delta_h: float = h_new - h_old
			var capacity: float = max(-delta_h * speed * water * sediment_capacity_factor, min_sediment_capacity)

			if sediment > capacity or delta_h > 0.0:
				var deposit: float = min(delta_h, sediment) if delta_h > 0.0 else (sediment - capacity) * deposit_speed
				sediment -= deposit
				heightmap[idx] += deposit * (1.0 - ox) * (1.0 - oy)
				heightmap[idx + 1] += deposit * ox * (1.0 - oy)
				heightmap[idx + map_size] += deposit * (1.0 - ox) * oy
				heightmap[idx + map_size + 1] += deposit * ox * oy
			else:
				var erode_amt: float = min((capacity - sediment) * erode_speed, -delta_h)
				heightmap[idx] -= erode_amt
				sediment += erode_amt
				flow_mask[idx] = clamp(flow_mask[idx] + water * 0.02, 0.0, 1.0)

			speed = sqrt(max(0.01, speed * speed + delta_h * gravity))
			water *= (1.0 - evaporate_speed)

	return flow_mask
