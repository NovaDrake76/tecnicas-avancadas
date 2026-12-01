class_name WorldDebug
extends CanvasLayer


const FACE := preload("res://Fonts/IBMPlexMono-Medium.ttf")
const EVERY := 0.1

var world: ProceduralWorld
var _label: Label
var _wait := 0.0
var _events: Array[String] = []


func _ready() -> void:
	layer = 5
	_label = Label.new()
	_label.add_theme_font_override("font", FACE)
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_color", Color(0.85, 0.95, 0.85))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override("outline_size", 6)
	_label.anchor_left = 1.0
	_label.anchor_right = 1.0
	_label.offset_left = -760.0
	_label.offset_right = -40.0
	_label.offset_top = 110.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_label)


func bind(owner_world: ProceduralWorld) -> void:
	world = owner_world
	world.chunks.chunk_shown.connect(func(c: Vector2i) -> void: _event("+ chunk %d, %d" % [c.x, c.y]))
	world.chunks.chunk_hidden.connect(func(c: Vector2i) -> void: _event("- chunk %d, %d" % [c.x, c.y]))
	world.chunks.origin_shifted.connect(func(moved: Vector3, n: int) -> void:
		_event("ORIGIN SHIFT #%d  by %.0f, %.0f m" % [n, moved.x, moved.z]))


func _event(text: String) -> void:
	_events.push_front(text)
	if _events.size() > 6:
		_events.resize(6)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or world == null or world.player == null or not visible:
		return
	_wait = EVERY
	var chunks := world.chunks
	var p := world.player.global_position
	var tx := chunks.true_x(p.x)
	var tz := chunks.true_z(p.z)
	var c := chunks.player_chunk()
	var shaped := p.y / world.settings_in_use().max_height
	var band: TerrainBand = world.settings_in_use().bands[world.settings_in_use().band_at(shaped)]
	var lines: Array[String] = [
		"SEED %d   FPS %d" % [world.state.world_seed, Engine.get_frames_per_second()],
		"TRUE   %9.1f %6.1f %9.1f" % [tx, p.y, tz],
		"SCENE  %9.1f %6.1f %9.1f" % [p.x, p.y, p.z],
		"CHUNK  %d, %d   ORIGIN %d, %d   SHIFTS %d" % [c.x, c.y, chunks.origin.x, chunks.origin.y, chunks.shifts],
		"LOADED %d   POOL %d   BUILDING %d" % [chunks.live_coords().size(), chunks.pool_size(), chunks.building()],
		"BAND %s%s   FLOATING ORIGIN %s" % [band.label.to_upper(), "" if band.walkable else " (NOT WALKABLE)",
			"ON" if chunks.floating_origin else "OFF"],
		"COLLECTED %d   ITEMS HERE %d" % [world.state.collected.size(), _items_here(c)],
	]
	lines.append("")
	lines.append_array(_events)
	_label.text = "\n".join(lines)


func _items_here(coord: Vector2i) -> int:
	var chunk := world.chunks.chunk_at(coord)
	return chunk.items().size() if chunk != null else 0
