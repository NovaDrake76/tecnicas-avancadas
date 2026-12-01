class_name ChunkManager
extends Node3D


signal chunk_shown(coord: Vector2i)
signal chunk_hidden(coord: Vector2i)
signal origin_shifted(offset: Vector3, shifts: int)

const TEX_SAND := "res://World/textures/band_sand.png"
const TEX_FIELD := "res://Levels/terrain/textures/valley_grass.png"
const TEX_ROCK := "res://Levels/terrain/textures/cliff_rock.png"
const TEX_SNOW := "res://World/textures/band_snow.png"
const TEX_GRAVEL := "res://Levels/terrain/textures/m_river_gravel.png"
const SHADER := "res://World/terrain.gdshader"
const APPLY_PER_FRAME := 2

var settings: WorldSettings
var state: WorldState
var player: Node3D
var world_root: Node
var origin := Vector2i.ZERO
var floating_origin := true
var shifts := 0
var tinted := false
var on_item_taken := Callable()

var _terrain: TerrainNoise
var _density: TerrainNoise
var _live := {}
var _pool: Array[WorldChunk] = []
var _pending := {}
var _results := {}
var _mutex := Mutex.new()
var _look := {}
var _centre := Vector2i(1 << 30, 0)


func setup(world_settings: WorldSettings, world_state: WorldState, who: Node3D, root: Node) -> void:
	settings = world_settings
	state = world_state
	player = who
	world_root = root
	_terrain = TerrainNoise.terrain(settings, state.world_seed)
	_density = TerrainNoise.density(settings, state.world_seed)
	if _look.is_empty():
		_build_look()
	_look["water"].size = Vector2(settings.chunk_size(), settings.chunk_size())


func terrain_noise() -> TerrainNoise:
	return _terrain


func density_noise() -> TerrainNoise:
	return _density


func chunk_size() -> float:
	return settings.chunk_size()


func true_x(scene_x: float) -> float:
	return float(origin.x) * chunk_size() + scene_x


func true_z(scene_z: float) -> float:
	return float(origin.y) * chunk_size() + scene_z


func chunk_of_true(tx: float, tz: float) -> Vector2i:
	return Vector2i(floori(tx / chunk_size()), floori(tz / chunk_size()))


func player_chunk() -> Vector2i:
	if player == null:
		return Vector2i.ZERO
	return chunk_of_true(true_x(player.global_position.x), true_z(player.global_position.z))


func surface_y(tx: float, tz: float) -> float:
	var coord := chunk_of_true(tx, tz)
	if _live.has(coord):
		var chunk: WorldChunk = _live[coord]
		var size := chunk_size()
		return ChunkBuilder.surface_at(chunk.data["heights"], settings.chunk_quads, settings.vertex_spacing,
			tx - float(coord.x) * size, tz - float(coord.y) * size)
	return ChunkBuilder.natural_y(settings, _terrain, tx, tz)


func set_origin_for(tx: float, tz: float) -> Vector3:
	origin = chunk_of_true(tx, tz)
	for coord in _live:
		(_live[coord] as WorldChunk).position = _chunk_position(coord)
	return Vector3(tx - float(origin.x) * chunk_size(), 0.0, tz - float(origin.y) * chunk_size())


func live_coords() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for coord in _live:
		out.append(coord)
	return out


func chunk_at(coord: Vector2i) -> WorldChunk:
	return _live.get(coord) as WorldChunk


func pool_size() -> int:
	return _pool.size()


func building() -> int:
	return _pending.size()


func desired(centre: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			out.append(centre + Vector2i(dx, dz))
	return out


func build_blocking() -> void:
	var centre := player_chunk()
	_centre = centre
	for coord in _live.keys():
		if not desired(centre).has(coord):
			_release(coord)
	for coord in desired(centre):
		if not _live.has(coord) and not _pending.has(coord):
			_start(coord)
	for coord in _pending.keys():
		_wait(coord)
	_drain(1 << 20)


func release_all() -> void:
	for coord in _pending.keys():
		_wait(coord)
	_pending.clear()
	_mutex.lock()
	_results.clear()
	_mutex.unlock()
	for coord in _live.keys():
		_release(coord)
	_centre = Vector2i(1 << 30, 0)


func reseed() -> void:
	release_all()
	_terrain = TerrainNoise.terrain(settings, state.world_seed)
	_density = TerrainNoise.density(settings, state.world_seed)
	_look["water"].size = Vector2(settings.chunk_size(), settings.chunk_size())


func refresh_items() -> void:
	for coord in _live:
		(_live[coord] as WorldChunk).refresh_items(state, on_item_taken)


func set_tinted(on: bool) -> void:
	tinted = on
	for coord in _live:
		_tint(_live[coord] as WorldChunk)


func _physics_process(_delta: float) -> void:
	if settings == null or player == null:
		return
	_check_origin()
	_update_grid(false)
	_drain(APPLY_PER_FRAME)


func _check_origin() -> void:
	if not floating_origin:
		return
	var p := player.global_position
	if Vector2(p.x, p.z).length() <= settings.origin_limit:
		return
	var size := chunk_size()
	var delta := Vector2i(roundi(p.x / size), roundi(p.z / size))
	if delta == Vector2i.ZERO:
		return
	shift_origin(delta)


func shift_origin(delta: Vector2i) -> void:
	var size := chunk_size()
	var offset := Vector3(float(delta.x) * size, 0.0, float(delta.y) * size)
	origin += delta
	for node in _shift_targets():
		node.global_position -= offset
	for coord in _live:
		(_live[coord] as WorldChunk).position = _chunk_position(coord)
	shifts += 1
	origin_shifted.emit(offset, shifts)


func _shift_targets() -> Array[Node3D]:
	var out: Array[Node3D] = []
	var roots: Array[Node] = []
	if world_root != null:
		roots.append(world_root)
	var scene := get_tree().current_scene
	if scene != null and scene != world_root:
		roots.append(scene)
	for root in roots:
		for child in root.get_children():
			var node := child as Node3D
			if node == null or node == self or node == world_root or node.is_in_group("origin_fixed"):
				continue
			out.append(node)
	return out


func _update_grid(force: bool) -> void:
	var centre := player_chunk()
	if centre == _centre and not force:
		return
	_centre = centre
	var want := desired(centre)
	for coord in _live.keys():
		if not want.has(coord):
			_release(coord)
	for coord in want:
		if not _live.has(coord) and not _pending.has(coord):
			_start(coord)


func _start(coord: Vector2i) -> void:
	var task := WorkerThreadPool.add_task(_build_task.bind(coord, settings, _terrain, _density, state.world_seed),
		false, "chunk %d,%d" % [coord.x, coord.y])
	_pending[coord] = task


func _build_task(coord: Vector2i, world_settings: WorldSettings, terrain: TerrainNoise, density: TerrainNoise,
		seed_value: int) -> void:
	var built := ChunkBuilder.build(world_settings, terrain, density, seed_value, coord.x, coord.y)
	_mutex.lock()
	_results[coord] = built
	_mutex.unlock()


func _drain(limit: int) -> void:
	var done := 0
	for coord in _pending.keys():
		if done >= limit:
			return
		var task: int = _pending[coord]
		if task >= 0 and not WorkerThreadPool.is_task_completed(task):
			continue
		_wait(coord)
		_pending.erase(coord)
		_mutex.lock()
		var built: Dictionary = _results.get(coord, {})
		_results.erase(coord)
		_mutex.unlock()
		if built.is_empty() or not desired(_centre).has(coord) or _live.has(coord):
			continue
		var chunk: WorldChunk = _pool.pop_back() if not _pool.is_empty() else null
		if chunk == null:
			chunk = WorldChunk.new()
			add_child(chunk)
		chunk.apply(built, settings, state, _look, on_item_taken)
		chunk.position = _chunk_position(coord)
		_tint(chunk)
		_live[coord] = chunk
		done += 1
		chunk_shown.emit(coord)


func _wait(coord: Vector2i) -> void:
	var task: int = _pending.get(coord, -1)
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)
		_pending[coord] = -1


func _release(coord: Vector2i) -> void:
	var chunk: WorldChunk = _live[coord]
	_live.erase(coord)
	chunk.release()
	_pool.append(chunk)
	chunk_hidden.emit(coord)


func _chunk_position(coord: Vector2i) -> Vector3:
	var size := chunk_size()
	return Vector3(float(coord.x - origin.x) * size, 0.0, float(coord.y - origin.y) * size)


func _tint(chunk: WorldChunk) -> void:
	if not tinted:
		chunk.set_tint(Color.WHITE)
		return
	var c := chunk.coord
	var even := (c.x + c.y) % 2 == 0
	var hue := fposmod(float(c.x) * 0.13 + float(c.y) * 0.29, 1.0)
	var colour := Color.from_hsv(hue, 0.45, 1.0) if even else Color.from_hsv(hue, 0.2, 0.75)
	chunk.set_tint(colour)


func _build_look() -> void:
	var terrain := ShaderMaterial.new()
	terrain.shader = load(SHADER) as Shader
	terrain.set_shader_parameter(&"slot_sand", load(TEX_SAND))
	terrain.set_shader_parameter(&"slot_field", load(TEX_FIELD))
	terrain.set_shader_parameter(&"slot_rock", load(TEX_ROCK))
	terrain.set_shader_parameter(&"slot_snow", load(TEX_SNOW))
	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.16, 0.36, 0.48, 0.78)
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.roughness = 0.08
	water_mat.metallic = 0.15
	var water := PlaneMesh.new()
	water.material = water_mat
	var rock := StandardMaterial3D.new()
	rock.albedo_texture = load(TEX_ROCK)
	rock.albedo_color = Color(0.78, 0.76, 0.74)
	rock.uv1_triplanar = true
	rock.uv1_scale = Vector3(0.3, 0.3, 0.3)
	rock.roughness = 1.0
	var gravel := StandardMaterial3D.new()
	gravel.albedo_texture = load(TEX_GRAVEL)
	gravel.uv1_triplanar = true
	gravel.uv1_scale = Vector3(0.4, 0.4, 0.4)
	gravel.roughness = 1.0
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(0.5, 0.85, 1.0)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.45, 0.85, 1.0)
	glow_mat.emission_energy_multiplier = 3.0
	var glow := CylinderMesh.new()
	glow.top_radius = 0.0
	glow.bottom_radius = 0.18
	glow.height = 0.7
	glow.radial_segments = 5
	glow.rings = 1
	glow.material = glow_mat
	_look = {"terrain": terrain, "water": water, "cave_rock": rock, "cave_floor": gravel, "glow": glow}
