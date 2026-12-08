class_name WindGauge
extends Control


const RADIUS := 22.0
const TOP := 64.0
const COLOR := Color(0.92, 0.94, 0.9)
const INK := Color(0.0, 0.0, 0.0, 0.7)
const TEXT_SIZE := 18

var _angle := 0.0
var _speed := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	Wind.strength_changed.connect(func(value: float) -> void: visible = value > 0.0)


func screen_angle() -> float:
	return _angle


func speed() -> float:
	return _speed


func _process(_delta: float) -> void:
	if not visible:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var wind := Wind.velocity
	_speed = wind.length()
	var local := cam.global_transform.basis.inverse() * wind
	_angle = atan2(local.x, -local.z)
	queue_redraw()


func _draw() -> void:
	var centre := Vector2(size.x * 0.5, TOP)
	draw_arc(centre, RADIUS, 0.0, TAU, 40, INK, 5.0, true)
	draw_arc(centre, RADIUS, 0.0, TAU, 40, Color(COLOR, 0.45), 1.6, true)
	var dir := Vector2(sin(_angle), -cos(_angle))
	var side := Vector2(dir.y, -dir.x)
	var reach := RADIUS * (0.3 + 0.45 * clampf(_speed / maxf(Wind.strength, 0.01), 0.0, 1.0))
	var tip := centre + dir * reach
	var tail := centre - dir * reach
	var strokes := [[tail, tip], [tip, tip - dir * 9.0 + side * 7.0], [tip, tip - dir * 9.0 - side * 7.0]]
	for stroke in strokes:
		draw_line(stroke[0], stroke[1], INK, 6.0, true)
	for stroke in strokes:
		draw_line(stroke[0], stroke[1], COLOR, 2.6, true)
	var text := "WIND  %.1f m/s" % _speed
	var font := MenuStyle.FACE_MEDIUM
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
	var at := Vector2(centre.x - width * 0.5, TOP + RADIUS + 24.0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, 5, INK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, COLOR)
