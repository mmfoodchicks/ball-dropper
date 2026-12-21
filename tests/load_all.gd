extends Node
## Loads every script once, so a parse or type error anywhere shows in a
## few seconds (gdlint sees style, not types):
##   godot --headless --path . tests/load_all.tscn


func _ready() -> void:
	var bad := 0
	var count := 0
	var dirs := ["res://src", "res://tools", "res://tests"]
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			dirs.append(dir + "/" + sub)
		for file in DirAccess.get_files_at(dir):
			if not file.ends_with(".gd"):
				continue
			count += 1
			var script = load(dir + "/" + file)
			if script == null or not script.can_instantiate():
				bad += 1
				print("BAD: %s/%s" % [dir, file])
	print("LOAD: %d scripts, %d failures" % [count, bad])
	get_tree().quit(1 if bad > 0 else 0)
