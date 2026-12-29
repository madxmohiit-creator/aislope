class_name BiomeRegistry
extends Node

## Loads the 150 distinct procedural asset definitions (50 trees, 50 stones, 50 details).

var trees: Array = []
var stones: Array = []
var details: Array = []

func _ready() -> void:
	load_now()

func load_now() -> void:
	if not trees.is_empty():
		return
	var file := FileAccess.open("res://data/registries.json", FileAccess.READ)
	if file == null:
		push_warning("res://data/registries.json not found.")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		trees = parsed.get("trees", [])
		stones = parsed.get("stones", [])
		details = parsed.get("details", [])
	print("Highvale Registry: %d trees, %d stones, %d details" % [trees.size(), stones.size(), details.size()])
