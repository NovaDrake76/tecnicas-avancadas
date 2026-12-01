class_name TerrainNoise
extends RefCounted


var world_seed := 0
var scale := 0.006
var octaves := 5
var persistence := 0.5
var lacunarity := 2.0
var offset := 0.0

var _perlin := FastNoiseLite.new()


func _init(seed_value: int, scale_value: float, octave_count: int, persistence_value: float,
		lacunarity_value: float, offset_value := 0.0) -> void:
	world_seed = seed_value
	scale = scale_value
	octaves = maxi(octave_count, 1)
	persistence = persistence_value
	lacunarity = lacunarity_value
	offset = offset_value
	_perlin.noise_type = FastNoiseLite.TYPE_PERLIN
	_perlin.fractal_type = FastNoiseLite.FRACTAL_NONE
	_perlin.frequency = 1.0
	_perlin.seed = seed_value


static func terrain(settings: WorldSettings, seed_value: int) -> TerrainNoise:
	return TerrainNoise.new(seed_value, settings.scale, settings.octaves, settings.persistence,
		settings.lacunarity)


static func density(settings: WorldSettings, seed_value: int) -> TerrainNoise:
	return TerrainNoise.new(seed_value, settings.item_scale, 3, 0.5, 2.0, settings.item_offset)


func perlin(x: float, z: float) -> float:
	return _perlin.get_noise_2d(x, z)


func fbm(x: float, z: float) -> float:
	var amp := 1.0
	var freq := 1.0
	var total := 0.0
	var max_amp := 0.0
	var nx := x * scale + offset
	var nz := z * scale + offset
	for _i in octaves:
		total += _perlin.get_noise_2d(nx * freq, nz * freq) * amp
		max_amp += amp
		amp *= persistence
		freq *= lacunarity
	return total / max_amp


func fbm01(x: float, z: float) -> float:
	return fbm(x, z) * 0.5 + 0.5
