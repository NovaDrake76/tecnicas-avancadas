class_name ProceduralWorld
extends Node3D


signal loaded

const PLAYER_SCENE := "res://Player/Player.tscn"
const DEFAULT_SETTINGS := "res://World/world_settings.tres"
const WATER_BLOCK_LAYER := 5
const MAP_LAYER := 11
const SPAWN_FROM_DOOR := 26.0
const TURBO := 5.0

## the world's parameters (noise, curve, bands, chunks, items, cave, inventory). edit the resource to change the world.
@export var settings: WorldSettings

@onready var chunks: ChunkManager = $Chunks
@onready var hud: CanvasLayer = $HUD
@onready var inventory_panel: InventoryPanel = $InventoryPanel
@onready var debug_view: WorldDebug = $Debug
@onready var map_camera: Camera3D = $MapCamera
@onready var spawn_marker: Marker3D = $PlayerSpawn
@onready var world_environment: WorldEnvironment = $WorldEnvironment

var state: WorldState
var player: Player
var cave_entrance := {}
var ready_to_play := false

var _settings: WorldSettings
var _base_movement: MovementConfig
var _turbo := false
var _map := false
var _tinted_before := false
var _marker: MeshInstance3D


func _ready() -> void:
	add_to_group("procedural_world")
	var source := settings if settings != null else load(DEFAULT_SETTINGS) as WorldSettings
	_settings = source.duplicate(true) as WorldSettings
	state = WorldState.new(_settings.world_seed, _settings.inventory_slots)
	state.noise = _settings.noise_params()
	_make_player()
	chunks.on_item_taken = _on_item_taken
	chunks.setup(_settings, state, player, self)
	debug_view.bind(self)
	inventory_panel.bind(state.inventory)
	if hud.has_method("bind_inventory"):
		hud.call("bind_inventory", state.inventory)
	var spawn := find_spawn()
	_enter_at(spawn["x"], spawn["z"], -INF, spawn["yaw"])
	Score.world_ambience()
	ready_to_play = true
	loaded.emit()
	Fade.uncover()


func settings_in_use() -> WorldSettings:
	return _settings


func _make_player() -> void:
	var packed := load(PLAYER_SCENE) as PackedScene
	player = packed.instantiate() as Player
	player.name = "1"
	add_child(player)
	player.set_collision_mask_value(WATER_BLOCK_LAYER, true)
	if player.camera != null:
		player.camera.set_cull_mask_value(MAP_LAYER, false)
	Armory.reset()
	Armory.apply_to_player(player)
	_base_movement = player.movement
	_marker = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 7.0
	disc.bottom_radius = 7.0
	disc.height = 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.25, 0.2)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material = mat
	_marker.mesh = disc
	_marker.layers = 1 << (MAP_LAYER - 1)
	_marker.position = Vector3(0.0, 40.0, 0.0)
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	player.add_child(_marker)


func find_spawn() -> Dictionary:
	var size := _settings.chunk_size()
	var terrain := chunks.terrain_noise()
	for ring in 5:
		for cz in range(-ring, ring + 1):
			for cx in range(-ring, ring + 1):
				if maxi(absi(cx), absi(cz)) != ring:
					continue
				var site := ChunkBuilder.cave_site(_settings, terrain, state.world_seed, cx, cz)
				if site.is_empty():
					continue
				var grid := ChunkBuilder.cave_grid(_settings, state.world_seed, cx, cz)
				var door := ChunkBuilder.cave_door(_settings, site, grid)
				if door == Vector3.INF:
					continue
				var out := Vector3(float(grid.entrance_out.x), 0.0, float(grid.entrance_out.y))
				var tx := float(cx) * size + door.x + out.x * SPAWN_FROM_DOOR
				var tz := float(cz) * size + door.z + out.z * SPAWN_FROM_DOOR
				if not _walkable(tx, tz):
					continue
				cave_entrance = {"chunk": Vector2i(cx, cz), "x": float(cx) * size + door.x,
					"z": float(cz) * size + door.z, "y": door.y, "out": out}
				return {"x": tx, "z": tz, "yaw": atan2(out.x, out.z)}
	for r in range(0, 400, 6):
		for k in 12:
			var a := TAU * float(k) / 12.0
			var tx := size * 0.5 + cos(a) * float(r)
			var tz := size * 0.5 + sin(a) * float(r)
			if _walkable(tx, tz):
				return {"x": tx, "z": tz, "yaw": 0.0}
	return {"x": size * 0.5, "z": size * 0.5, "yaw": 0.0}


func _walkable(tx: float, tz: float) -> bool:
	var y := ChunkBuilder.natural_y(_settings, chunks.terrain_noise(), tx, tz)
	return _settings.bands[_settings.band_at(y / _settings.max_height)].walkable


func _enter_at(tx: float, tz: float, ty: float, yaw: float) -> void:
	var scene := chunks.set_origin_for(tx, tz)
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(scene.x, 200.0, scene.z)
	chunks.build_blocking()
	var ground := chunks.surface_y(tx, tz) + 0.3
	var y := maxf(ty, ground) if ty > -INF else ground
	player.global_position = Vector3(scene.x, y, scene.z)
	player.rotation.y = yaw
	player.look_at_pitch(-0.05)
	spawn_marker.global_position = Vector3(scene.x, ground + 1.0, scene.z)
	spawn_marker.rotation.y = yaw


func true_position() -> Vector3:
	var p := player.global_position
	return Vector3(chunks.true_x(p.x), p.y, chunks.true_z(p.z))


func _on_item_taken(item: WorldItem) -> void:
	if not is_instance_valid(item) or item.is_queued_for_deletion():
		return
	var left := state.inventory.add(item.item_id, 1)
	if left > 0:
		_say("INVENTORY FULL: %s STAYS ON THE GROUND" % Inventory.title_of(item.item_id).to_upper())
		UiSfx.play("error")
		return
	state.mark_collected(item.key)
	_say("+1 %s" % Inventory.title_of(item.item_id).to_upper())
	Sfx.play_2d(&"pickup")
	item.queue_free()


func _say(text: String) -> void:
	if hud.has_method("show_message"):
		hud.call("show_message", text)


func save_world() -> Error:
	var p := player.global_position
	state.player_x = chunks.true_x(p.x)
	state.player_y = p.y
	state.player_z = chunks.true_z(p.z)
	state.player_yaw = player.rotation.y
	state.noise = _settings.noise_params()
	var err := state.save()
	_say("WORLD SAVED" if err == OK else "COULD NOT SAVE (%d)" % err)
	return err


func load_world(path := WorldState.SAVE_PATH) -> bool:
	var data := WorldState.read(path)
	if data.is_empty():
		_say("NO SAVE TO LOAD")
		return false
	chunks.release_all()
	state.from_dict(data)
	_settings = _settings.with_params(state.noise)
	chunks.settings = _settings
	chunks.reseed()
	_enter_at(state.player_x, state.player_z, state.player_y, state.player_yaw)
	_say("WORLD LOADED")
	return true


func set_turbo(on: bool) -> void:
	_turbo = on
	if not on:
		player.movement = _base_movement
		return
	var fast := _base_movement.duplicate() as MovementConfig
	fast.ground_max_speed *= TURBO
	fast.run_max_speed *= TURBO
	fast.ground_accelerate *= 3.0
	player.movement = fast


func set_map(on: bool) -> void:
	_map = on
	var env := world_environment.environment
	if on:
		_tinted_before = chunks.tinted
		chunks.set_tinted(true)
		env.fog_enabled = false
		map_camera.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		map_camera.make_current()
	else:
		chunks.set_tinted(_tinted_before)
		env.fog_enabled = true
		if player.camera != null:
			player.camera.make_current()


func _process(_delta: float) -> void:
	if _map and player != null:
		map_camera.global_position = player.global_position + Vector3(0.0, 300.0, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if not ready_to_play:
		return
	if event.is_action_pressed("world_inventory"):
		inventory_panel.toggle()
	elif event.is_action_pressed("world_save"):
		save_world()
	elif event.is_action_pressed("world_load"):
		load_world()
	elif event.is_action_pressed("world_debug"):
		debug_view.visible = not debug_view.visible
	elif event.is_action_pressed("world_chunks"):
		chunks.set_tinted(not chunks.tinted)
	elif event.is_action_pressed("world_map"):
		set_map(not _map)
	elif event.is_action_pressed("world_turbo"):
		set_turbo(not _turbo)
		_say("FAST TRAVEL ON" if _turbo else "FAST TRAVEL OFF")
	elif event.is_action_pressed("world_origin"):
		chunks.floating_origin = not chunks.floating_origin
		_say("FLOATING ORIGIN ON" if chunks.floating_origin else "FLOATING ORIGIN OFF")
