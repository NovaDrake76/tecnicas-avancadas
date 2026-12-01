class_name InventoryPanel
extends CanvasLayer


const SLOT_SIZE := Vector2(150, 150)

var _inventory: Inventory
var _title: Label
var _grid: GridContainer
var _boxes: Array[PanelContainer] = []


func _ready() -> void:
	layer = 6
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(centre)
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", _box(Color(0.03, 0.04, 0.035, 0.88), 28.0))
	centre.add_child(sheet)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	sheet.add_child(column)
	_title = Label.new()
	_title.add_theme_font_override("font", MenuStyle.FACE_BOLD)
	_title.add_theme_font_size_override("font_size", 40)
	_title.add_theme_color_override("font_color", MenuStyle.BRIGHT)
	column.add_child(_title)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	column.add_child(_grid)
	var hint := Label.new()
	hint.text = "I  CLOSE        E  TAKE AN ITEM        F5  SAVE        F9  LOAD"
	hint.add_theme_font_override("font", MenuStyle.FACE_MEDIUM)
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_color", MenuStyle.DIM)
	column.add_child(hint)


func bind(inventory: Inventory) -> void:
	if _inventory != null and _inventory.changed.is_connected(refresh):
		_inventory.changed.disconnect(refresh)
	_inventory = inventory
	_inventory.changed.connect(refresh)
	refresh()


func toggle() -> void:
	visible = not visible


func refresh() -> void:
	if _inventory == null:
		return
	_title.text = "INVENTORY   %d / %d SLOTS" % [_inventory.slots.size(), _inventory.capacity]
	while _boxes.size() < _inventory.capacity:
		var box := PanelContainer.new()
		box.custom_minimum_size = SLOT_SIZE
		_grid.add_child(box)
		_boxes.append(box)
	for i in _boxes.size():
		var box := _boxes[i]
		for child in box.get_children():
			child.queue_free()
		box.visible = i < _inventory.capacity
		var filled := i < _inventory.slots.size()
		var colour := Color(0.3, 0.32, 0.3)
		if filled:
			colour = Inventory.ITEMS.get(String(_inventory.slots[i]["id"]), {}).get("colour", Color.WHITE)
		box.add_theme_stylebox_override("panel", _box(Color(0.09, 0.1, 0.09, 0.95), 12.0, colour if filled else Color(1, 1, 1, 0.08)))
		var stack := VBoxContainer.new()
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(stack)
		var name_label := Label.new()
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.custom_minimum_size = Vector2(SLOT_SIZE.x - 24.0, 0.0)
		name_label.add_theme_font_override("font", MenuStyle.FACE_MEDIUM)
		name_label.add_theme_font_size_override("font_size", 22)
		name_label.add_theme_color_override("font_color", colour.lightened(0.25) if filled else MenuStyle.DIM)
		name_label.text = Inventory.title_of(String(_inventory.slots[i]["id"])).to_upper() if filled else "EMPTY"
		stack.add_child(name_label)
		if filled:
			var qty := Label.new()
			qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			qty.add_theme_font_override("font", MenuStyle.FACE_BOLD)
			qty.add_theme_font_size_override("font_size", 44)
			qty.add_theme_color_override("font_color", MenuStyle.BRIGHT)
			var id := String(_inventory.slots[i]["id"])
			qty.text = "%d / %d" % [int(_inventory.slots[i]["qty"]), Inventory.stack_of(id)]
			stack.add_child(qty)


func _box(fill: Color, margin: float, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin
	style.content_margin_bottom = margin
	if border.a > 0.0:
		style.border_width_bottom = 4
		style.border_color = border
	return style
