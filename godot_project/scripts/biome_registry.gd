class_name BiomeRegistry
extends Node

var flora: Array = []
var stones: Array = []
var micro_details: Array = []

func _ready() -> void:
	var file := FileAccess.open("res://data/registries.json", FileAccess.READ)
	if file == null:
		push_warning("res://data/registries.json not found.")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		flora = parsed.get("flora", [])
		stones = parsed.get("stones", [])
		micro_details = parsed.get("microDetails", [])
	print("Highvale Registry: %d flora, %d stones, %d micro-details" % [flora.size(), stones.size(), micro_details.size()])
