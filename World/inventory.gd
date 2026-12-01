class_name Inventory
extends RefCounted


signal changed

const ITEMS := {
	"rifle_mag": {"name": "Rifle magazine", "stack": 6, "colour": Color(0.86, 0.72, 0.36),
		"model": "res://Models/Ammo/rifle_mag.obj"},
	"pistol_mag": {"name": "Pistol magazine", "stack": 6, "colour": Color(0.72, 0.78, 0.84),
		"model": "res://Models/Ammo/pistol_mp_1_mag_loaded.glb"},
	"shells": {"name": "Shotgun shells", "stack": 4, "colour": Color(0.86, 0.36, 0.28),
		"model": "res://Models/Ammo/shotgun_ammo_2.glb"},
	"frag": {"name": "Frag grenade", "stack": 3, "colour": Color(0.45, 0.62, 0.36), "model": ""},
	"crystal": {"name": "Cave crystal", "stack": 10, "colour": Color(0.45, 0.85, 1.0), "model": ""},
}

var capacity := 8
var slots: Array[Dictionary] = []


func _init(slot_count := 8) -> void:
	capacity = slot_count


static func title_of(id: String) -> String:
	return String(ITEMS.get(id, {}).get("name", id))


static func stack_of(id: String) -> int:
	return int(ITEMS.get(id, {}).get("stack", 1))


func room_for(id: String) -> int:
	var room := 0
	for slot in slots:
		if slot["id"] == id:
			room += stack_of(id) - int(slot["qty"])
	room += (capacity - slots.size()) * stack_of(id)
	return room


func add(id: String, qty := 1) -> int:
	var left := qty
	for slot in slots:
		if left <= 0:
			break
		if slot["id"] == id and int(slot["qty"]) < stack_of(id):
			var put := mini(left, stack_of(id) - int(slot["qty"]))
			slot["qty"] = int(slot["qty"]) + put
			left -= put
	while left > 0 and slots.size() < capacity:
		var put := mini(left, stack_of(id))
		slots.append({"id": id, "qty": put})
		left -= put
	if left < qty:
		changed.emit()
	return left


func remove(id: String, qty := 1) -> int:
	var taken := 0
	for i in range(slots.size() - 1, -1, -1):
		if taken >= qty:
			break
		if slots[i]["id"] != id:
			continue
		var out := mini(qty - taken, int(slots[i]["qty"]))
		slots[i]["qty"] = int(slots[i]["qty"]) - out
		taken += out
		if int(slots[i]["qty"]) <= 0:
			slots.remove_at(i)
	if taken > 0:
		changed.emit()
	return taken


func count(id: String) -> int:
	var sum := 0
	for slot in slots:
		if slot["id"] == id:
			sum += int(slot["qty"])
	return sum


func total() -> int:
	var sum := 0
	for slot in slots:
		sum += int(slot["qty"])
	return sum


func is_full() -> bool:
	return slots.size() >= capacity


func to_array() -> Array:
	var out := []
	for slot in slots:
		out.append({"id": slot["id"], "qty": int(slot["qty"])})
	return out


func from_array(data: Array) -> void:
	slots.clear()
	for row in data:
		if typeof(row) != TYPE_DICTIONARY or slots.size() >= capacity:
			continue
		var id := String(row.get("id", ""))
		var qty := clampi(int(row.get("qty", 0)), 0, stack_of(id))
		if id != "" and qty > 0:
			slots.append({"id": id, "qty": qty})
	changed.emit()
