extends Node

var _dict: Dictionary = {}


func _ready() -> void:
	load_language("en")


func load_language(lang_code: String) -> void:
	var path: String = "res://data/strings_%s.json" % lang_code
	if not FileAccess.file_exists(path):
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var raw: String = file.get_as_text()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_dict = parsed


func t(key: String) -> String:
	if _dict.has(key):
		return str(_dict[key])
	return key


func tf(key: String, args: Array) -> String:
	var template: String = t(key)
	if args.is_empty():
		return template
	return template % args
