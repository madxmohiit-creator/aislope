extends SceneTree

## Headless CI script invoked by .github/workflows/godot-build.yml
## Pre-bakes hydraulic droplet erosion heightmap & river flow mask.

func _initialize() -> void:
	print("=== Highvale Headless World Baker ===")
	var engine := preload("res://scripts/erosion_engine.gd").new()
	var map_size: int = 128
	var hmap := PackedFloat32Array()
	hmap.resize(map_size * map_size)

	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 4
	noise.frequency = 0.008

	for z in range(map_size):
		for x in range(map_size):
			var n: float = (noise.get_noise_2d(float(x), float(z)) + 1.0) * 0.5
			hmap[z * map_size + x] = 12.0 + pow(n, 1.55) * 120.0

	var flow: PackedFloat32Array = engine.erode(hmap, map_size, 8000, 4242)
	var img := Image.create(map_size, map_size, false, Image.FORMAT_RGF)
	for z in range(map_size):
		for x in range(map_size):
			var idx: int = z * map_size + x
			img.set_pixel(x, z, Color(hmap[idx] / 150.0, flow[idx], 0.0, 1.0))

	var dir := DirAccess.open("res://")
	if dir and not dir.dir_exists("baked_chunks"):
		dir.make_dir("baked_chunks")
	var err := img.save_exr("res://baked_chunks/valley_height_flow.exr")
	if err == OK:
		print("Saved res://baked_chunks/valley_height_flow.exr")
	else:
		push_warning("Could not save EXR (code %d); runtime procedural terrain will still work." % err)
	quit(0)
