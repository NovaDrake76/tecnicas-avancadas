class_name WorldSettings
extends Resource


@export_group("Noise")
## the seed of a new world; the same seed and parameters always give the same world.
@export var world_seed := 7
## how big the hills are: a hill measures about 1 / scale metres.
@export_range(0.0005, 0.1, 0.0001) var scale := 0.006
## how many layers of detail are summed (fBm).
@export_range(1, 8) var octaves := 5
## how much each layer's height falls: high is rough, low is smooth.
@export_range(0.1, 0.9, 0.01) var persistence := 0.5
## how much each layer's frequency rises.
@export_range(1.5, 3.5, 0.05) var lacunarity := 2.0
## the height of the highest possible point, in metres.
@export_range(5.0, 200.0, 0.5) var max_height := 70.0
## redistributes the noise (0 to 1) before it becomes height (0 to 1): flat lowlands, steep peaks.
@export var height_curve: Curve
## the height bands, lowest first; the first one is the water.
@export var bands: Array[TerrainBand] = []

@export_group("Chunks")
## quads along a chunk's side; the chunk has one more vertex than that.
@export_range(8, 128) var chunk_quads := 64
## metres between two vertices.
@export_range(0.25, 4.0, 0.05) var vertex_spacing := 2.0
## how far from the scene origin the operative may get before the world is moved back under them.
@export_range(50.0, 100000.0, 10.0) var origin_limit := 512.0

@export_group("Items")
## the density noise's scale; a pocket of items measures about 1 / scale metres.
@export_range(0.001, 0.2, 0.001) var item_scale := 0.03
## shifts the density noise away from the terrain's, so the two maps are unrelated.
@export var item_offset := 1000.0
## an item spawns where the density passes this (density runs -1 to 1).
@export_range(-1.0, 1.0, 0.01) var item_threshold := 0.18
## metres between two candidate spots.
@export_range(1.0, 32.0, 0.5) var item_step := 8.0

@export_group("Cave")
## about one chunk in this many is checked for a cave site.
@export_range(1, 40) var cave_rarity := 4
## cells along the cave grid's side.
@export_range(12, 40) var cave_cells := 24
## metres per cave cell.
@export_range(1.0, 4.0, 0.25) var cave_cell := 2.0
## the share of cells that start as rock.
@export_range(0.3, 0.7, 0.01) var cave_fill := 0.47
## smoothing passes of the neighbourhood rule.
@export_range(1, 10) var cave_iterations := 5
## an empty region smaller than this many cells is filled in.
@export_range(1, 80) var cave_min_region := 14
## metres from the cave floor to its ceiling.
@export_range(2.5, 8.0, 0.25) var cave_height := 4.5
## a site whose ground varies more than this many metres is not used.
@export_range(1.0, 40.0, 0.5) var cave_max_relief := 22.0

@export_group("Inventory")
## how many slots the inventory has.
@export_range(2, 40) var inventory_slots := 8


func chunk_size() -> float:
	return float(chunk_quads) * vertex_spacing


func water_level() -> float:
	if bands.is_empty():
		return 0.0
	return bands[0].up_to * max_height


func band_at(shaped: float) -> int:
	for i in bands.size():
		if shaped <= bands[i].up_to:
			return i
	return bands.size() - 1


func shape(n01: float) -> float:
	if height_curve == null:
		return n01
	return height_curve.sample(clampf(n01, 0.0, 1.0))


func noise_params() -> Dictionary:
	return {"scale": scale, "octaves": octaves, "persistence": persistence, "lacunarity": lacunarity,
		"max_height": max_height}


func with_params(params: Dictionary) -> WorldSettings:
	var copy := duplicate(true) as WorldSettings
	copy.scale = float(params.get("scale", scale))
	copy.octaves = int(params.get("octaves", octaves))
	copy.persistence = float(params.get("persistence", persistence))
	copy.lacunarity = float(params.get("lacunarity", lacunarity))
	copy.max_height = float(params.get("max_height", max_height))
	return copy
