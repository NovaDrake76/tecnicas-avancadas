class_name WorldItem
extends Area3D


signal taken(item: WorldItem)

## turns per second while it waits on the ground.
@export var spin_speed := 0.9
## how far it rises and falls, in metres.
@export var bob_height := 0.05

var key := ""
var item_id := ""

var _model: Node3D
var _clock := 0.0
var _rest := 0.0


func setup(item_key: String, id: String) -> void:
	key = item_key
	item_id = id


func _ready() -> void:
	add_to_group("world_item")
	_model = $Model as Node3D
	var interactable := $Interactable as Interactable
	interactable.prompt = "Take %s" % Inventory.title_of(item_id)
	interactable.interacted.connect(func(_by: Node) -> void: taken.emit(self))
	_rest = _model.position.y
	_clock = float(absi(key.hash()) % 1000) * 0.01
	_build_look()


func _process(delta: float) -> void:
	_clock += delta
	_model.rotation.y += spin_speed * TAU * delta * 0.25
	_model.position.y = _rest + sin(_clock * 2.2) * bob_height


func _build_look() -> void:
	var row: Dictionary = Inventory.ITEMS.get(item_id, {})
	var path := String(row.get("model", ""))
	var colour: Color = row.get("colour", Color.WHITE)
	if path != "" and ResourceLoader.exists(path):
		var res := load(path)
		var node: Node3D = null
		if res is Mesh:
			var mi := MeshInstance3D.new()
			mi.mesh = res
			node = mi
		elif res is PackedScene:
			node = (res as PackedScene).instantiate() as Node3D
		if node != null:
			_model.add_child(node)
			var bounds := MagazinePickup.mesh_bounds(node)
			var fit := 0.32 / maxf(maxf(bounds.size.x, bounds.size.y), maxf(bounds.size.z, 0.001))
			node.scale = Vector3.ONE * fit
			node.position = -bounds.get_center() * fit
			return
	if item_id == "crystal":
		_crystal(colour)
	else:
		_grenade(colour)


func _crystal(colour: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.emission_enabled = true
	mat.emission = colour
	mat.emission_energy_multiplier = 2.2
	mat.roughness = 0.2
	for k in 3:
		var shard := MeshInstance3D.new()
		var prism := CylinderMesh.new()
		prism.top_radius = 0.0
		prism.bottom_radius = 0.07 - float(k) * 0.015
		prism.height = 0.42 - float(k) * 0.1
		prism.radial_segments = 5
		prism.rings = 1
		shard.mesh = prism
		shard.material_override = mat
		shard.position = Vector3(float(k - 1) * 0.07, prism.height * 0.5 - 0.15, float(k % 2) * 0.05)
		shard.rotation = Vector3(float(k - 1) * 0.35, 0.0, float(k - 1) * -0.25)
		_model.add_child(shard)
	var glow := OmniLight3D.new()
	glow.light_color = colour
	glow.light_energy = 0.8
	glow.omni_range = 2.5
	_model.add_child(glow)


func _grenade(colour: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour.darkened(0.35)
	mat.roughness = 0.7
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.05
	capsule.height = 0.15
	body.mesh = capsule
	body.material_override = mat
	_model.add_child(body)
	var lever := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(0.02, 0.1, 0.012)
	lever.mesh = bar
	lever.material_override = mat
	lever.position = Vector3(0.045, 0.04, 0.0)
	_model.add_child(lever)
