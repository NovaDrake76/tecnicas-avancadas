class_name CaveGenerator
extends RefCounted


const FLOOR := 0
const WALL := 1
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var width := 0
var height := 0
var cells := PackedByteArray()
var entrance := Vector2i(-1, -1)
var entrance_out := Vector2i.ZERO
var regions_before := 0
var removed := 0
var tunnels := 0


func _init(w: int, h: int) -> void:
	width = w
	height = h
	cells.resize(w * h)
	cells.fill(WALL)


func at(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= width or y >= height:
		return WALL
	return cells[y * width + x]


func set_cell(x: int, y: int, value: int) -> void:
	if x >= 0 and y >= 0 and x < width and y < height:
		cells[y * width + x] = value


func cell_of(index: int) -> Vector2i:
	return Vector2i(index % width, int(float(index) / float(width)))


func is_border(x: int, y: int) -> bool:
	return x == 0 or y == 0 or x == width - 1 or y == height - 1


func fill(rng: RandomNumberGenerator, wall_share: float) -> void:
	for y in height:
		for x in width:
			var wall := is_border(x, y) or rng.randf() < wall_share
			cells[y * width + x] = WALL if wall else FLOOR


func walls_around(x: int, y: int) -> int:
	var count := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			if at(x + dx, y + dy) == WALL:
				count += 1
	return count


func smooth_once() -> void:
	var next := cells.duplicate()
	for y in height:
		for x in width:
			var n := walls_around(x, y)
			if is_border(x, y) or n > 4:
				next[y * width + x] = WALL
			elif n < 4:
				next[y * width + x] = FLOOR
	cells = next


func regions() -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	var seen := PackedByteArray()
	seen.resize(width * height)
	for start in width * height:
		if seen[start] == 1 or cells[start] != FLOOR:
			continue
		var region := PackedInt32Array()
		var queue := PackedInt32Array([start])
		seen[start] = 1
		var head := 0
		while head < queue.size():
			var i := queue[head]
			head += 1
			region.append(i)
			var p := cell_of(i)
			for d in SIDES:
				var q := p + d
				if q.x < 0 or q.y < 0 or q.x >= width or q.y >= height:
					continue
				var j := q.y * width + q.x
				if seen[j] == 0 and cells[j] == FLOOR:
					seen[j] = 1
					queue.append(j)
		out.append(region)
	return out


func remove_small(min_cells: int) -> void:
	for region in regions():
		if region.size() < min_cells:
			removed += 1
			for i in region:
				cells[i] = WALL


func connect_all() -> void:
	var guard := 0
	while guard < 64:
		guard += 1
		var all := regions()
		if all.size() <= 1:
			return
		var main := 0
		for r in all.size():
			if all[r].size() > all[main].size():
				main = r
		var region_of := PackedInt32Array()
		region_of.resize(width * height)
		region_of.fill(-1)
		for r in all.size():
			for i in all[r]:
				region_of[i] = r
		var came := PackedInt32Array()
		came.resize(width * height)
		came.fill(-2)
		var queue := PackedInt32Array()
		for i in all[main]:
			came[i] = -1
			queue.append(i)
		var head := 0
		var reached := -1
		while head < queue.size() and reached < 0:
			var i := queue[head]
			head += 1
			var p := cell_of(i)
			for d in SIDES:
				var q := p + d
				if q.x < 1 or q.y < 1 or q.x >= width - 1 or q.y >= height - 1:
					continue
				var j := q.y * width + q.x
				if came[j] != -2:
					continue
				came[j] = i
				if region_of[j] >= 0 and region_of[j] != main:
					reached = j
					break
				queue.append(j)
		if reached < 0:
			return
		var step := came[reached]
		while step >= 0 and region_of[step] != main:
			_carve(cell_of(step))
			step = came[step]
		tunnels += 1


func _carve(p: Vector2i) -> void:
	for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var q: Vector2i = p + d
		if not is_border(q.x, q.y):
			set_cell(q.x, q.y, FLOOR)


func open_entrance() -> void:
	var best := -1
	var best_cell := Vector2i(-1, -1)
	var best_out := Vector2i.ZERO
	var sides := [[Vector2i(0, 1), Vector2i(0, -1)], [Vector2i(0, -1), Vector2i(0, 1)],
		[Vector2i(1, 0), Vector2i(-1, 0)], [Vector2i(-1, 0), Vector2i(1, 0)]]
	for side in sides:
		var inward: Vector2i = side[0]
		var outward: Vector2i = side[1]
		for k in range(3, (width if inward.y != 0 else height) - 4):
			var start := Vector2i(k, 0 if inward.y > 0 else height - 1) if inward.y != 0 \
				else Vector2i(0 if inward.x > 0 else width - 1, k)
			var depth := 1
			while depth < maxi(width, height) and at(start.x + inward.x * depth, start.y + inward.y * depth) == WALL:
				depth += 1
			if depth >= maxi(width, height) - 1:
				continue
			if best < 0 or depth < best:
				best = depth
				best_cell = start
				best_out = outward
	if best < 0:
		return
	entrance = best_cell
	entrance_out = best_out
	var inward_dir := -best_out
	var across := Vector2i(absi(inward_dir.y), absi(inward_dir.x))
	for depth in best + 1:
		var p := best_cell + inward_dir * depth
		set_cell(p.x, p.y, FLOOR)
		set_cell(p.x + across.x, p.y + across.y, FLOOR)


func generate(rng: RandomNumberGenerator, wall_share: float, iterations: int, min_cells: int) -> void:
	fill(rng, wall_share)
	for _i in iterations:
		smooth_once()
	regions_before = regions().size()
	remove_small(min_cells)
	connect_all()
	open_entrance()


func floor_count() -> int:
	var count := 0
	for c in cells:
		if c == FLOOR:
			count += 1
	return count
