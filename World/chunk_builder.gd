class_name ChunkBuilder
extends RefCounted


const TILE := 4.0
const BLEND := 0.012
const CAVE_MARGIN := 3.0
const CAVE_FALLOFF := 14.0
const WATER_WALL := 4.0
const SITE_SAMPLES := 7
const SALT_CAVE := 17
const SALT_CAVE_RNG := 91
const SALT_JITTER_X := 23
const SALT_JITTER_Z := 29
const SALT_YAW := 31
const CAVE_DENSITY_SHIFT := 5000.0
const CAVE_ITEM_EXTRA := 0.04


static func mix(a: int, b: int, c: int, d: int) -> int:
	var h := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791) ^ (d * 2654435761)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return h & 0x7fffffff


static func hash01(a: int, b: int, c: int, d: int) -> float:
	return float(mix(a, b, c, d) % 100003) / 100003.0


static func natural_y(settings: WorldSettings, terrain: TerrainNoise, gx: float, gz: float) -> float:
	return settings.shape(terrain.fbm01(gx, gz)) * settings.max_height


static func cave_site(settings: WorldSettings, terrain: TerrainNoise, seed_value: int, cx: int, cz: int) -> Dictionary:
	if mix(seed_value, cx, cz, SALT_CAVE) % maxi(settings.cave_rarity, 1) != 0:
		return {}
	var size := settings.chunk_size()
	var foot := float(settings.cave_cells) * settings.cave_cell
	var x0 := (size - foot) * 0.5
	var z0 := (size - foot) * 0.5
	var lo := INF
	var hi := -INF
	var total := 0.0
	var span := foot + CAVE_MARGIN * 2.0
	for i in SITE_SAMPLES:
		for j in SITE_SAMPLES:
			var lx := x0 - CAVE_MARGIN + span * float(i) / float(SITE_SAMPLES - 1)
			var lz := z0 - CAVE_MARGIN + span * float(j) / float(SITE_SAMPLES - 1)
			var y := natural_y(settings, terrain, float(cx) * size + lx, float(cz) * size + lz)
			lo = minf(lo, y)
			hi = maxf(hi, y)
			total += y
	var pad := total / float(SITE_SAMPLES * SITE_SAMPLES)
	if pad < settings.water_level() + 1.5 or hi - lo > settings.cave_max_relief:
		return {}
	return {"x0": x0, "z0": z0, "foot": foot, "pad_y": pad}


static func cave_grid(settings: WorldSettings, seed_value: int, cx: int, cz: int) -> CaveGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = mix(seed_value, cx, cz, SALT_CAVE_RNG)
	var gen := CaveGenerator.new(settings.cave_cells, settings.cave_cells)
	gen.generate(rng, settings.cave_fill, settings.cave_iterations, settings.cave_min_region)
	return gen


static func cave_door(settings: WorldSettings, site: Dictionary, grid: CaveGenerator) -> Vector3:
	if grid.entrance.x < 0:
		return Vector3.INF
	var c := settings.cave_cell
	return Vector3(float(site["x0"]) + (float(grid.entrance.x) + 0.5 + float(absi(grid.entrance_out.y)) * 0.5) * c,
		float(site["pad_y"]),
		float(site["z0"]) + (float(grid.entrance.y) + 0.5 + float(absi(grid.entrance_out.x)) * 0.5) * c)


static func pad_mask(site: Dictionary, lx: float, lz: float) -> float:
	var x0: float = site["x0"] - CAVE_MARGIN
	var z0: float = site["z0"] - CAVE_MARGIN
	var x1: float = site["x0"] + site["foot"] + CAVE_MARGIN
	var z1: float = site["z0"] + site["foot"] + CAVE_MARGIN
	var dx := maxf(maxf(x0 - lx, lx - x1), 0.0)
	var dz := maxf(maxf(z0 - lz, lz - z1), 0.0)
	return 1.0 - smoothstep(0.0, CAVE_FALLOFF, sqrt(dx * dx + dz * dz))


static func surface_at(heights: PackedFloat32Array, quads: int, spacing: float, lx: float, lz: float) -> float:
	var fx := clampf(lx / spacing, 0.0, float(quads) - 0.0001)
	var fz := clampf(lz / spacing, 0.0, float(quads) - 0.0001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - float(ix)
	var tz := fz - float(iz)
	var row := quads + 1
	var h00 := heights[iz * row + ix]
	var h10 := heights[iz * row + ix + 1]
	var h01 := heights[(iz + 1) * row + ix]
	var h11 := heights[(iz + 1) * row + ix + 1]
	if tx >= tz:
		return h00 + (h10 - h00) * tx + (h11 - h10) * tz
	return h00 + (h11 - h01) * tx + (h01 - h00) * tz


static func item_kind(settings: WorldSettings, d: float) -> String:
	var above := d - settings.item_threshold
	if above < 0.05:
		return "rifle_mag"
	if above < 0.09:
		return "pistol_mag"
	if above < 0.13:
		return "shells"
	return "frag"


static func build(settings: WorldSettings, terrain: TerrainNoise, density: TerrainNoise, seed_value: int,
		cx: int, cz: int) -> Dictionary:
	var quads := settings.chunk_quads
	var sp := settings.vertex_spacing
	var size := settings.chunk_size()
	var gx0 := float(cx) * size
	var gz0 := float(cz) * size
	var u0 := fposmod(gx0, TILE)
	var v0 := fposmod(gz0, TILE)
	var site := cave_site(settings, terrain, seed_value, cx, cz)
	var ext_side := quads + 3
	var ext := PackedFloat32Array()
	ext.resize(ext_side * ext_side)
	for z in ext_side:
		for x in ext_side:
			var lx := float(x - 1) * sp
			var lz := float(z - 1) * sp
			var y := natural_y(settings, terrain, gx0 + lx, gz0 + lz)
			if not site.is_empty():
				y = lerpf(y, site["pad_y"], pad_mask(site, lx, lz))
			ext[z * ext_side + x] = y

	var row := quads + 1
	var count := row * row
	var heights := PackedFloat32Array()
	heights.resize(count)
	var verts := PackedVector3Array()
	verts.resize(count)
	var normals := PackedVector3Array()
	normals.resize(count)
	var uvs := PackedVector2Array()
	uvs.resize(count)
	var tints := PackedColorArray()
	tints.resize(count)
	var weights := PackedFloat32Array()
	weights.resize(count * 4)
	var lowest := INF
	for z in row:
		for x in row:
			var e := (z + 1) * ext_side + (x + 1)
			var y := ext[e]
			var i := z * row + x
			heights[i] = y
			lowest = minf(lowest, y)
			verts[i] = Vector3(float(x) * sp, y, float(z) * sp)
			normals[i] = Vector3(ext[e - 1] - ext[e + 1], 2.0 * sp, ext[e - ext_side] - ext[e + ext_side]).normalized()
			uvs[i] = Vector2((u0 + float(x) * sp) / TILE, (v0 + float(z) * sp) / TILE)
			var shaped := y / settings.max_height
			var tint := Color(0.0, 0.0, 0.0, 1.0)
			var low_edge := -INF
			for b in settings.bands.size():
				var band := settings.bands[b]
				var high_edge := band.up_to if b < settings.bands.size() - 1 else INF
				var m := smoothstep(low_edge - BLEND, low_edge + BLEND, shaped) if low_edge > -INF else 1.0
				if high_edge < INF:
					m *= 1.0 - smoothstep(high_edge - BLEND, high_edge + BLEND, shaped)
				low_edge = band.up_to
				if m <= 0.0:
					continue
				weights[i * 4 + band.texture_slot] += m
				tint.r += band.colour.r * m
				tint.g += band.colour.g * m
				tint.b += band.colour.b * m
			tints[i] = tint

	var indices := PackedInt32Array()
	indices.resize(quads * quads * 6)
	var k := 0
	for z in quads:
		for x in quads:
			var i00 := z * row + x
			var i10 := i00 + 1
			var i01 := i00 + row
			var i11 := i01 + 1
			indices[k] = i00
			indices[k + 1] = i10
			indices[k + 2] = i11
			indices[k + 3] = i00
			indices[k + 4] = i11
			indices[k + 5] = i01
			k += 6

	var water := settings.water_level()
	var has_water := lowest < water
	var block := PackedFloat32Array()
	if has_water:
		block.resize(count)
		for i in count:
			block[i] = water + WATER_WALL if heights[i] < water else heights[i] - 2.0

	var cave := {}
	var cave_rect := Rect2()
	if not site.is_empty():
		var grid := cave_grid(settings, seed_value, cx, cz)
		cave = _cave_geometry(settings, terrain, grid, site, gx0, gz0)
		cave["grid"] = grid
		cave_rect = Rect2(site["x0"] - 1.0, site["z0"] - 1.0, site["foot"] + 2.0, site["foot"] + 2.0)

	var items: Array = []
	var index := 0
	var step := settings.item_step
	var kx0 := ceili(gx0 / step)
	var kx1 := ceili((gx0 + size) / step)
	var kz0 := ceili(gz0 / step)
	var kz1 := ceili((gz0 + size) / step)
	for kz in range(kz0, kz1):
		for kx in range(kx0, kx1):
			var px := float(kx) * step + (hash01(seed_value, kx, kz, SALT_JITTER_X) - 0.5) * step * 0.6
			var pz := float(kz) * step + (hash01(seed_value, kx, kz, SALT_JITTER_Z) - 0.5) * step * 0.6
			px = clampf(px, gx0, gx0 + size - 0.05)
			pz = clampf(pz, gz0, gz0 + size - 0.05)
			var d := density.fbm(px, pz)
			if d <= settings.item_threshold:
				continue
			var lx := px - gx0
			var lz := pz - gz0
			var y := surface_at(heights, quads, sp, lx, lz)
			if not settings.bands[settings.band_at(y / settings.max_height)].walkable:
				continue
			if cave_rect.has_area() and cave_rect.has_point(Vector2(lx, lz)):
				continue
			items.append({"key": WorldState.item_key(seed_value, cx, cz, index), "id": item_kind(settings, d),
				"pos": Vector3(lx, y, lz), "yaw": hash01(seed_value, kx, kz, SALT_YAW) * TAU})
			index += 1
	if not cave.is_empty():
		var grid: CaveGenerator = cave["grid"]
		var c := settings.cave_cell
		for j in grid.height:
			for i in grid.width:
				if grid.at(i, j) != CaveGenerator.FLOOR or i % 2 != 0 or j % 2 != 0:
					continue
				var lx: float = site["x0"] + (float(i) + 0.5) * c
				var lz: float = site["z0"] + (float(j) + 0.5) * c
				var d := density.fbm(gx0 + lx + CAVE_DENSITY_SHIFT, gz0 + lz + CAVE_DENSITY_SHIFT)
				if d <= settings.item_threshold + CAVE_ITEM_EXTRA:
					continue
				items.append({"key": WorldState.item_key(seed_value, cx, cz, index), "id": "crystal",
					"pos": Vector3(lx, float(site["pad_y"]) + 0.03, lz),
					"yaw": hash01(seed_value, i, j, SALT_YAW) * TAU})
				index += 1

	return {
		"coord": Vector2i(cx, cz),
		"heights": heights,
		"verts": verts,
		"normals": normals,
		"uvs": uvs,
		"tints": tints,
		"weights": weights,
		"indices": indices,
		"has_water": has_water,
		"block": block,
		"items": items,
		"cave": cave,
		"site": site,
	}


static func _cave_geometry(settings: WorldSettings, terrain: TerrainNoise, grid: CaveGenerator, site: Dictionary,
		gx0: float, gz0: float) -> Dictionary:
	var c := settings.cave_cell
	var ox: float = site["x0"]
	var oz: float = site["z0"]
	var base: float = site["pad_y"]
	var ceil_y := base + settings.cave_height
	var cw := grid.width + 1
	var tops := PackedFloat32Array()
	tops.resize(cw * (grid.height + 1))
	for j in grid.height + 1:
		for i in cw:
			var gx := gx0 + ox + float(i) * c
			var gz := gz0 + oz + float(j) * c
			var du := float(i) / float(grid.width) * 2.0 - 1.0
			var dv := float(j) / float(grid.height) * 2.0 - 1.0
			var dome := 1.0 - clampf(du * du + dv * dv, 0.0, 1.0)
			tops[j * cw + i] = ceil_y + 0.8 + 3.5 * dome + 1.6 * (terrain.perlin(gx * 0.09, gz * 0.09) * 0.5 + 0.5)
	var rock := PackedVector3Array()
	var rock_n := PackedVector3Array()
	var ground := PackedVector3Array()
	var ground_n := PackedVector3Array()
	var lights := PackedVector3Array()
	for j in grid.height:
		for i in grid.width:
			var x0 := ox + float(i) * c
			var z0 := oz + float(j) * c
			var x1 := x0 + c
			var z1 := z0 + c
			var r00 := Vector3(x0, tops[j * cw + i], z0)
			var r10 := Vector3(x1, tops[j * cw + i + 1], z0)
			var r01 := Vector3(x0, tops[(j + 1) * cw + i], z1)
			var r11 := Vector3(x1, tops[(j + 1) * cw + i + 1], z1)
			_tri(rock, rock_n, r00, r10, r11, _up_normal(r00, r10, r11))
			_tri(rock, rock_n, r00, r11, r01, _up_normal(r00, r11, r01))
			var is_floor := grid.at(i, j) == CaveGenerator.FLOOR
			if is_floor:
				_quad(ground, ground_n, Vector3(x0, base + 0.03, z0), Vector3(x1, base + 0.03, z0),
					Vector3(x1, base + 0.03, z1), Vector3(x0, base + 0.03, z1), Vector3.UP)
				_quad(rock, rock_n, Vector3(x0, ceil_y, z0), Vector3(x1, ceil_y, z0), Vector3(x1, ceil_y, z1),
					Vector3(x0, ceil_y, z1), Vector3.DOWN)
				if i % 5 == 2 and j % 5 == 2:
					lights.append(Vector3(x0 + c * 0.5, base + 0.7, z0 + c * 0.5))
			for side in CaveGenerator.SIDES:
				var ni: int = i + side.x
				var nj: int = j + side.y
				var outside := ni < 0 or nj < 0 or ni >= grid.width or nj >= grid.height
				var n := Vector3(float(side.x), 0.0, float(side.y))
				var a: Vector3
				var b: Vector3
				if side.x > 0:
					a = r10
					b = r11
				elif side.x < 0:
					a = r00
					b = r01
				elif side.y > 0:
					a = r01
					b = r11
				else:
					a = r00
					b = r10
				if outside:
					var from_y := ceil_y if is_floor else base - 1.0
					_quad(rock, rock_n, Vector3(a.x, from_y, a.z), Vector3(b.x, from_y, b.z), b, a, n)
					continue
				if is_floor and grid.at(ni, nj) == CaveGenerator.WALL:
					_wall(rock, rock_n, a, b, base, ceil_y, -n)
	var faces := PackedVector3Array()
	faces.append_array(rock)
	var door := cave_door(settings, site, grid)
	return {"rock": rock, "rock_n": rock_n, "ground": ground, "ground_n": ground_n, "faces": faces,
		"lights": lights, "door": door, "door_out": Vector3(float(grid.entrance_out.x), 0.0, float(grid.entrance_out.y)),
		"pad_y": base, "ceil_y": ceil_y}


static func _tri(out: PackedVector3Array, out_n: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		out.append(a)
		out.append(c)
		out.append(b)
	else:
		out.append(a)
		out.append(b)
		out.append(c)
	out_n.append(n)
	out_n.append(n)
	out_n.append(n)


static func _up_normal(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var n := (b - a).cross(c - a).normalized()
	return -n if n.y < 0.0 else n


static func _quad(out: PackedVector3Array, out_n: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		n: Vector3) -> void:
	_tri(out, out_n, a, b, c, n)
	_tri(out, out_n, a, c, d, n)


static func _wall(out: PackedVector3Array, out_n: PackedVector3Array, a: Vector3, b: Vector3, y0: float, y1: float,
		n: Vector3) -> void:
	if y1 - y0 <= 0.001:
		return
	_quad(out, out_n, Vector3(a.x, y0, a.z), Vector3(b.x, y0, b.z), Vector3(b.x, y1, b.z), Vector3(a.x, y1, a.z), n)
