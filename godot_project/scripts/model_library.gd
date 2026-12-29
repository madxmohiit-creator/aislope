class_name ModelLibrary
extends Node

## Loads real external 3D models (.glb, .gltf, .obj, .tscn) dropped into res://assets/models/
## for geometry instancing via MultiMeshInstance3D and optional character replacement.
## Falls back seamlessly to ProceduralAssetFactory meshes whenever a .glb file is absent.

const MODEL_ROOTS := {
	"trees": "res://assets/models/trees/",
	"stones": "res://assets/models/stones/",
	"grass": "res://assets/models/grass/",
	"details": "res://assets/models/details/",
	"character": "res://assets/models/character/",
}

const EXTS := [".glb", ".gltf", ".tscn", ".obj", ".res"]

var _cache: Dictionary = {}

func find_model_path(category: String, asset_id: String) -> String:
	var dir_path: String = str(MODEL_ROOTS.get(category, ""))
	if dir_path.is_empty():
		return ""
	for ext in EXTS:
		var candidate: String = dir_path + asset_id + ext
		if ResourceLoader.exists(candidate):
			return candidate
	return ""

func load_mesh_from_model(category: String, asset_id: String) -> Dictionary:
	## Returns { "mesh": Mesh, "material": Material, "is_real": bool } or empty Dictionary.
	var key := category + ":" + asset_id
	if _cache.has(key):
		return _cache[key]

	var path := find_model_path(category, asset_id)
	if path.is_empty():
		return {}

	var res := ResourceLoader.load(path)
	if res == null:
		return {}

	var extracted := {}
	if res is Mesh:
		extracted = { "mesh": res, "material": null, "is_real": true, "path": path }
	elif res is PackedScene:
		var inst := (res as PackedScene).instantiate()
		var mi := _find_first_mesh_instance(inst)
		if mi and mi.mesh:
			var mat: Material = mi.material_override if mi.material_override else mi.get_active_material(0)
			extracted = { "mesh": mi.mesh, "material": mat, "is_real": true, "path": path }
		inst.free()

	if not extracted.is_empty():
		_cache[key] = extracted
		print("ModelLibrary: loaded real model %s" % path)
	return extracted

func load_character_scene(asset_id: String = "explorer") -> PackedScene:
	var path := find_model_path("character", asset_id)
	if path.is_empty():
		return null
	var res := ResourceLoader.load(path)
	if res is PackedScene:
		print("ModelLibrary: loaded real character model %s" % path)
		return res as PackedScene
	return null

func _find_first_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_first_mesh_instance(child)
		if found:
			return found
	return null

func count_real_models() -> Dictionary:
	var counts := { "trees": 0, "stones": 0, "grass": 0, "details": 0, "character": 0 }
	for cat in MODEL_ROOTS.keys():
		var dir := DirAccess.open(str(MODEL_ROOTS[cat]))
		if dir == null:
			continue
		dir.list_dir_begin()
		var fname := dir.get_next()
		while not fname.is_empty():
			if not dir.current_is_dir():
				for ext in EXTS:
					if fname.to_lower().ends_with(ext):
						counts[cat] = int(counts[cat]) + 1
						break
			fname = dir.get_next()
		dir.list_dir_end()
	return counts
