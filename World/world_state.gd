class_name WorldState
extends RefCounted


signal collected_changed(key: String)

const SAVE_PATH := "user://world_save.json"

var world_seed := 7
var noise := {}
var collected := {}
var inventory: Inventory
var player_x := 0.0
var player_y := 0.0
var player_z := 0.0
var player_yaw := 0.0


func _init(seed_value := 7, slot_count := 8) -> void:
	world_seed = seed_value
	inventory = Inventory.new(slot_count)


static func item_key(seed_value: int, cx: int, cz: int, index: int) -> String:
	return "%d:%d:%d:%d" % [seed_value, cx, cz, index]


func is_collected(key: String) -> bool:
	return collected.has(key)


func mark_collected(key: String) -> void:
	if collected.has(key):
		return
	collected[key] = true
	collected_changed.emit(key)


func to_dict() -> Dictionary:
	var keys := collected.keys()
	keys.sort()
	return {
		"seed": world_seed,
		"noise": noise,
		"collected": keys,
		"inventory": inventory.to_array(),
		"player": {"x": player_x, "y": player_y, "z": player_z, "yaw": player_yaw},
	}


func from_dict(data: Dictionary) -> void:
	world_seed = int(data.get("seed", world_seed))
	var params: Variant = data.get("noise", {})
	noise = params if typeof(params) == TYPE_DICTIONARY else {}
	collected.clear()
	for key in data.get("collected", []):
		collected[String(key)] = true
	inventory.from_array(data.get("inventory", []))
	var at: Dictionary = data.get("player", {})
	player_x = float(at.get("x", 0.0))
	player_y = float(at.get("y", 0.0))
	player_z = float(at.get("z", 0.0))
	player_yaw = float(at.get("yaw", 0.0))


func save(path := SAVE_PATH) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(to_dict(), "\t"))
	return OK


static func read(path := SAVE_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}
