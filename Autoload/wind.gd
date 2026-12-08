extends Node


signal strength_changed(value: float)

const TURN_RATE := 0.012
const GUST_RATE := 0.07
const TURN_SPAN := 1.4
const CALM_SHARE := 0.35

var strength := 0.0
var velocity := Vector3.ZERO

var _noise := FastNoiseLite.new()
var _heading := 0.0


func _ready() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	_noise.frequency = 1.0
	Run.level_started.connect(func(_index: int, _name: String) -> void:
		setup(Run.run_seed, float(Run.current().get("wind", 0.0))))
	Run.armory_entered.connect(func(_next: int, _name: String) -> void: setup(0, 0.0))


func setup(seed_value: int, max_speed: float) -> void:
	_noise.seed = seed_value
	_heading = float(ChunkBuilder.mix(seed_value, 3, 5, 71) % 6283) / 1000.0
	strength = maxf(max_speed, 0.0)
	velocity = at(0.0)
	strength_changed.emit(strength)


func at(seconds: float) -> Vector3:
	if strength <= 0.0:
		return Vector3.ZERO
	var angle := _heading + _noise.get_noise_2d(seconds * TURN_RATE, 11.5) * TURN_SPAN * 2.0
	var gust := _noise.get_noise_2d(seconds * GUST_RATE, 47.25) * 0.5 + 0.5
	var speed := strength * (CALM_SHARE + (1.0 - CALM_SHARE) * smoothstep(0.2, 0.8, gust))
	return Vector3(sin(angle), 0.0, cos(angle)) * speed


func _physics_process(_delta: float) -> void:
	if strength > 0.0:
		velocity = at(Run.elapsed)
