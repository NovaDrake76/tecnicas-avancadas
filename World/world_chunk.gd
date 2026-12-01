class_name WorldChunk
extends Node3D


const ITEM_SCENE := "res://World/world_item.tscn"
const WATER_BLOCK_LAYER := 5

var coord := Vector2i.ZERO
var data := {}

var _ground: MeshInstance3D
var _water: MeshInstance3D
var _body: StaticBody3D
var _shape: CollisionShape3D
var _block_body: StaticBody3D
var _block_shape: CollisionShape3D
var _items: Node3D
var _cave: Node3D
var _item_scene: PackedScene


func _init() -> void:
	_ground = MeshInstance3D.new()
	_ground.name = "Ground"
	add_child(_ground)
	_water = MeshInstance3D.new()
	_water.name = "Water"
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water)
	_body = StaticBody3D.new()
	_body.name = "Body"
	add_child(_body)
	_shape = CollisionShape3D.new()
	_shape.shape = HeightMapShape3D.new()
	_body.add_child(_shape)
	_block_body = StaticBody3D.new()
	_block_body.name = "WaterBlock"
	_block_body.collision_layer = 0
	_block_body.set_collision_layer_value(WATER_BLOCK_LAYER, true)
	_block_body.collision_mask = 0
	add_child(_block_body)
	_block_shape = CollisionShape3D.new()
	_block_shape.shape = HeightMapShape3D.new()
	_block_body.add_child(_block_shape)
	_items = Node3D.new()
	_items.name = "Items"
	add_child(_items)
	_cave = Node3D.new()
	_cave.name = "Cave"
	add_child(_cave)


func apply(chunk: Dictionary, settings: WorldSettings, state: WorldState, look: Dictionary, on_taken: Callable) -> void:
	data = chunk
	coord = chunk["coord"]
	name = "Chunk_%d_%d" % [coord.x, coord.y]
	var quads := settings.chunk_quads
	var size := settings.chunk_size()

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = chunk["verts"]
	arrays[Mesh.ARRAY_NORMAL] = chunk["normals"]
	arrays[Mesh.ARRAY_TEX_UV] = chunk["uvs"]
	arrays[Mesh.ARRAY_COLOR] = chunk["tints"]
	arrays[Mesh.ARRAY_CUSTOM0] = chunk["weights"]
	arrays[Mesh.ARRAY_INDEX] = chunk["indices"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(0, look["terrain"])
	_ground.mesh = mesh

	var map := _shape.shape as HeightMapShape3D
	map.map_width = quads + 1
	map.map_depth = quads + 1
	map.map_data = chunk["heights"]
	_shape.position = Vector3(size * 0.5, 0.0, size * 0.5)
	_shape.scale = Vector3(settings.vertex_spacing, 1.0, settings.vertex_spacing)
	_shape.disabled = false

	var has_water: bool = chunk["has_water"]
	_water.visible = has_water
	_block_shape.disabled = not has_water
	if has_water:
		_water.mesh = look["water"]
		_water.position = Vector3(size * 0.5, settings.water_level(), size * 0.5)
		var block := _block_shape.shape as HeightMapShape3D
		block.map_width = quads + 1
		block.map_depth = quads + 1
		block.map_data = chunk["block"]
		_block_shape.position = _shape.position
		_block_shape.scale = _shape.scale

	_build_cave(chunk["cave"], look)
	refresh_items(state, on_taken)
	visible = true


func refresh_items(state: WorldState, on_taken: Callable) -> void:
	for child in _items.get_children():
		child.queue_free()
	if _item_scene == null:
		_item_scene = load(ITEM_SCENE) as PackedScene
	for row in data.get("items", []):
		var key := String(row["key"])
		if state != null and state.is_collected(key):
			continue
		var item := _item_scene.instantiate() as WorldItem
		item.setup(key, String(row["id"]))
		item.position = row["pos"]
		item.rotation.y = float(row["yaw"])
		if on_taken.is_valid():
			item.taken.connect(on_taken)
		_items.add_child(item)


func release() -> void:
	visible = false
	_shape.disabled = true
	_block_shape.disabled = true
	for child in _items.get_children():
		child.queue_free()
	for child in _cave.get_children():
		child.queue_free()
	data = {}


func items() -> Array[WorldItem]:
	var out: Array[WorldItem] = []
	for child in _items.get_children():
		var item := child as WorldItem
		if item != null and not item.is_queued_for_deletion():
			out.append(item)
	return out


func set_tint(colour: Color) -> void:
	_ground.set_instance_shader_parameter(&"chunk_tint", colour)


func has_cave() -> bool:
	return not (data.get("cave", {}) as Dictionary).is_empty()


func _build_cave(cave: Dictionary, look: Dictionary) -> void:
	for child in _cave.get_children():
		child.queue_free()
	if cave.is_empty():
		return
	var mesh := ArrayMesh.new()
	for part in [["rock", "rock_n", "cave_rock"], ["ground", "ground_n", "cave_floor"]]:
		var verts: PackedVector3Array = cave[part[0]]
		if verts.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = cave[part[1]]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, look[part[2]])
	var view := MeshInstance3D.new()
	view.name = "Rock"
	view.mesh = mesh
	## both faces cast, or the sun leaks through a one-sided ceiling into the cave.
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_cave.add_child(view)
	var body := StaticBody3D.new()
	body.name = "Walls"
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(cave["faces"])
	var holder := CollisionShape3D.new()
	holder.shape = shape
	body.add_child(holder)
	_cave.add_child(body)
	for at in cave["lights"] as PackedVector3Array:
		var lamp := OmniLight3D.new()
		lamp.position = at
		lamp.light_color = Color(0.55, 0.85, 1.0)
		lamp.light_energy = 1.1
		lamp.omni_range = 6.0
		lamp.shadow_enabled = false
		_cave.add_child(lamp)
		var glow := MeshInstance3D.new()
		glow.mesh = look["glow"]
		glow.position = at - Vector3(0.0, 0.45, 0.0)
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cave.add_child(glow)
	var door: Vector3 = cave["door"]
	if door != Vector3.INF:
		var out: Vector3 = cave["door_out"]
		var across := Vector3(out.z, 0.0, out.x).abs()
		for side in [-1.0, 1.0]:
			var torch := OmniLight3D.new()
			torch.position = door + out * 3.0 + across * side * 2.6 + Vector3.UP * 2.2
			torch.light_color = Color(1.0, 0.66, 0.32)
			torch.light_energy = 2.0
			torch.omni_range = 8.0
			torch.shadow_enabled = false
			_cave.add_child(torch)
