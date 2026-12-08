class_name SeededPlacement
extends RefCounted


const SPOT_SUPPLY := &"spot_supply"
const SPOT_TRUSTED := &"spot_trusted"
const PICKUP_SCENE := "res://Guns/magazine/magazine_pickup.tscn"
const NOISE_SCALE := 0.045
const NOISE_OCTAVES := 3
const NOISE_OFFSET := 500.0
const SUPPLY_THRESHOLD := 0.0
const MAX_TRIES := 24
const MIN_APART := 18.0
const FLOOR_TOLERANCE := 1.6
const EDGE_REACH := 5.0
const SUPPLY_TYPES := [Ordnance.MagType.Rifle, Ordnance.MagType.Rifle, Ordnance.MagType.PistolHeavy,
	Ordnance.MagType.Shotgun, Ordnance.MagType.PistolMachine, Ordnance.MagType.Marksman]


static func density(seed_value: int) -> TerrainNoise:
	return TerrainNoise.new(seed_value, NOISE_SCALE, NOISE_OCTAVES, 0.5, 2.0, NOISE_OFFSET)


static func spots(level: Node, group: StringName) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if level == null or not level.is_inside_tree():
		return out
	for node in level.get_tree().get_nodes_in_group(group):
		var spot := node as Node3D
		if spot != null and level.is_ancestor_of(spot):
			out.append(spot)
	out.sort_custom(func(a: Node3D, b: Node3D) -> bool: return String(a.name) < String(b.name))
	return out


static func ranked(level: Node, group: StringName, seed_value: int) -> Array[Node3D]:
	var noise := density(seed_value)
	var scored: Array = []
	for spot in spots(level, group):
		var at := spot.global_position
		scored.append([noise.fbm(at.x, at.z), spot])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out: Array[Node3D] = []
	for row in scored:
		out.append(row[1])
	return out


static func seeded_objectives(level: Node) -> Array[Objective]:
	var out: Array[Objective] = []
	if level == null or not level.is_inside_tree():
		return out
	for node in level.get_tree().get_nodes_in_group("objective"):
		var o := node as Objective
		if o != null and level.is_ancestor_of(o) and o.spot_group != &"":
			out.append(o)
	out.sort_custom(func(a: Objective, b: Objective) -> bool: return String(a.name) < String(b.name))
	return out


static func plan(level: Node, seed_value: int) -> Dictionary:
	var out := {}
	var used := {}
	for o in seeded_objectives(level):
		var taken: int = used.get(o.spot_group, 0)
		var order := ranked(level, o.spot_group, seed_value)
		if taken < order.size():
			out[o] = order[taken]
			used[o.spot_group] = taken + 1
	return out


static func supply_rows(level: Node, seed_value: int, mission: String) -> Array[Dictionary]:
	var noise := density(seed_value)
	var out: Array[Dictionary] = []
	var all := spots(level, SPOT_SUPPLY)
	for i in all.size():
		var at := all[i].global_position
		if noise.fbm(at.x + 300.0, at.z + 300.0) <= SUPPLY_THRESHOLD:
			continue
		var key := "%d:%s:supply:%d" % [seed_value, mission, i]
		out.append({"key": key, "spot": all[i],
			"type": SUPPLY_TYPES[ChunkBuilder.mix(seed_value, i, 7, 53) % SUPPLY_TYPES.size()]})
	return out


static func islands(mesh: NavigationMesh) -> PackedInt32Array:
	var count := mesh.get_polygon_count()
	var parent := PackedInt32Array()
	parent.resize(count)
	for i in count:
		parent[i] = i
	var owner_of := {}
	for i in count:
		for v in mesh.get_polygon(i):
			if owner_of.has(v):
				var a := _root(parent, i)
				var b := _root(parent, owner_of[v])
				if a != b:
					parent[a] = b
			else:
				owner_of[v] = i
	for i in count:
		parent[i] = _root(parent, i)
	return parent


static func _root(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


static func island_at(mesh: NavigationMesh, region: Transform3D, parent: PackedInt32Array, point: Vector3) -> int:
	var verts := mesh.get_vertices()
	var local := region.affine_inverse() * point
	var best := -1
	var best_dy := FLOOR_TOLERANCE
	for i in mesh.get_polygon_count():
		var poly := mesh.get_polygon(i)
		var inside := true
		var sign_seen := 0.0
		var height := 0.0
		for k in poly.size():
			var a := verts[poly[k]]
			var b := verts[poly[(k + 1) % poly.size()]]
			height += a.y
			var cross := (b.x - a.x) * (local.z - a.z) - (b.z - a.z) * (local.x - a.x)
			if absf(cross) < 0.000001:
				continue
			if sign_seen == 0.0:
				sign_seen = signf(cross)
			elif signf(cross) != sign_seen:
				inside = false
				break
		if not inside:
			continue
		var dy := absf(height / float(poly.size()) - local.y)
		if dy < best_dy:
			best_dy = dy
			best = parent[i]
	if best >= 0:
		return best
	var nearest := EDGE_REACH
	for i in mesh.get_polygon_count():
		for v in mesh.get_polygon(i):
			var d := verts[v].distance_to(local)
			if d < nearest:
				nearest = d
				best = parent[i]
	return best


static func settle(level: Node, region: NavigationRegion3D, seed_value: int) -> Dictionary:
	var mesh: NavigationMesh = region.navigation_mesh if region != null else null
	var checked := mesh != null and mesh.get_polygon_count() > 0
	var parent := islands(mesh) if checked else PackedInt32Array()
	var home := -1
	var start := level.get_tree().get_first_node_in_group("player_spawn") as Node3D
	if checked and start != null:
		home = island_at(mesh, region.global_transform, parent, _feet(level, start.global_position))
	checked = checked and home >= 0
	var island_of := {}
	var rejected := 0
	for attempt in MAX_TRIES:
		var trial := seed_value + attempt
		var picks := plan(level, trial)
		var fine := true
		var chosen: Array[Vector3] = []
		for o in picks:
			var spot: Node3D = picks[o]
			if checked:
				if not island_of.has(spot):
					island_of[spot] = island_at(mesh, region.global_transform, parent, spot.global_position)
				if island_of[spot] != home and not spot.is_in_group(SPOT_TRUSTED):
					fine = false
			for other in chosen:
				if other.distance_to(spot.global_position) < MIN_APART:
					fine = false
			chosen.append(spot.global_position)
		if fine:
			return {"seed": trial, "picks": picks, "checked": checked, "rejected": rejected}
		rejected += 1
	return {"seed": seed_value, "picks": {}, "checked": checked, "rejected": rejected}


static func _feet(level: Node, point: Vector3) -> Vector3:
	var world := (level as Node3D).get_world_3d() if level is Node3D else null
	if world == null:
		return point
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.5, point + Vector3.DOWN * 40.0, 1)
	var hit := world.direct_space_state.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else point


static func apply(level: Node, region: NavigationRegion3D, seed_value: int, mission: String, taken: Dictionary) -> Dictionary:
	var result := settle(level, region, seed_value)
	var picks: Dictionary = result["picks"]
	for o in picks:
		var spot: Node3D = picks[o]
		(o as Objective).global_transform = spot.global_transform
	var final_seed: int = result["seed"]
	var supplies := 0
	var packed := load(PICKUP_SCENE) as PackedScene
	for row in supply_rows(level, final_seed, mission):
		if taken.has(row["key"]) or packed == null:
			continue
		var pick := packed.instantiate() as MagazinePickup
		pick.magazine = Armory.make_magazine(row["type"])
		pick.name = "Supply_%s" % String(row["key"]).replace(":", "_")
		pick.set_meta(&"supply_key", row["key"])
		var key := String(row["key"])
		pick.contents_changed.connect(func(_mag: Magazine) -> void: taken[key] = true)
		level.add_child(pick)
		pick.global_position = (row["spot"] as Node3D).global_position
		supplies += 1
	result["supplies"] = supplies
	return result
