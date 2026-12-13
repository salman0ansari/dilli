extends RefCounted
## Experimental garden handbill. Only the notch *past* the old south boundary
## is new ground. In particular, neither the old crossing nor the four flat
## tread divisions are an unlock. This is only the public garden exterior.
const AREA := "palika-terrace"
const PICKUP := "central-park.south-path"
const DROP := "palika.public-steps"
# Projected vertices on way/80499764 and way/1306311531. These interaction
# points are fictional, not information about real people or access.
const START := Vector2(252.56, -65.06)
const END := Vector2(236.78, 7.71)
const CUT := 50.500640869140625

# Reviewed clipping of way/485053607 in X-east, Z-south metres, as produced
# by dilli-streets/src/palika.rs. © OpenStreetMap contributors, ODbL.
# Check playable geometry rather than hashing unrelated art or mesh batches.
const OUTLINE := [
	Vector2(185.814316, CUT), Vector2(182.31, 61.72), Vector2(176.51, 60.09),
	Vector2(143.42, 119.42), Vector2(254.18, 156.72), Vector2(260.04, 153.28),
	Vector2(263.04, 122.66), Vector2(267.49, 123.02), Vector2(272.332367, CUT),
]

static func restriction(state: Dictionary) -> String:
	var access: Dictionary = state.get("access", {})
	if access.get(AREA, "disabled") == "disabled":
		return "Palika garden preview unavailable."
	if access.get("rajiv-chowk") != "unlocked":
		return "Palika garden · Finish both B Block errands first."
	if state.get("active") != null:
		return "Palika garden opens after the handbill drop-off."
	return "Palika garden · Pick up Noor’s handbill on Central Park’s south path."

static func _reviewed(host: Node3D, data: Dictionary, bounds: Array) -> bool:
	if data.get("units") != "metres" or data.get("axis") != "X east, Y up, Z south":
		return false
	var ext: Variant = data.get("walking_extension")
	if not ext is Dictionary or ext.get("id") != AREA or data.get("origin") != [77.2167, 28.6314]:
		return false
	if ext.get("park") != "way/485053607" or ext.get("junction") != "way/1306311539":
		return false
	var stop: Variant = ext.get("stop")
	if not stop is Dictionary or stop.get("source_id") != "way/1566307658" or stop.get("placement") != "mapped_path_vertex":
		return false
	if host._point(stop.get("at")) != Vector2(217.68, 73.29):
		return false
	if ext.get("base_bounds") != [bounds[0], bounds[1], bounds[2], CUT]:
		return false
	var ring: Variant = ext.get("outline")
	if not ring is Array or ring.size() != OUTLINE.size() or ext.get("seam") != [ring[0], ring[-1]]:
		return false
	for i in OUTLINE.size():
		if host._point(ring[i]) != OUTLINE[i]:
			return false
	var limit: Variant = ext.get("gameplay_boundary")
	var edges: Variant = data.get("barriers")
	if not limit is Dictionary or not edges is Array or limit.get("count") != ring.size() + 1:
		return false
	var first: int = edges.size() - ring.size() - 1
	if first < 0 or limit.get("first_barrier") != first:
		return false
	var chain: Array = [[bounds[0], CUT]] + ring + [[bounds[2], CUT]]
	for i in chain.size() - 1:
		if edges[first + i] != [chain[i], chain[i + 1]]:
			return false
	var paths := ["way/80499764", "way/1306311531", "way/1306311539", "way/1306311540"]
	var features: Variant = data.get("features")
	if not features is Array:
		return false
	for feature in features:
		if feature is Dictionary and feature.get("kind") == "path":
			paths.erase(feature.get("id"))
	var crossings: Variant = data.get("crossings")
	if not paths.is_empty() or not crossings is Array:
		return false
	for crossing in crossings:
		if crossing is Dictionary and crossing.get("source_id") == "way/1306311540":
			if host._point(crossing.get("at")) == Vector2(243.65, -38.52):
				return host._zone_at(START) == "central-park" and host._zone_at(END) == "b-block"
	return false

static func prepare(host: Node3D, data: Dictionary) -> bool:
	var bounds: Variant = data.get("bounds")
	if not bounds is Array or bounds.size() != 4:
		return false
	var lo: Vector2 = host._point(bounds.slice(0, 2))
	var hi: Vector2 = host._point(bounds.slice(2))
	if not lo.is_finite() or not hi.is_finite() or hi.y <= CUT:
		return false
	# If the optional manifest is missing or inconsistent, don't let the
	# player cross the old limit. Both legacy gates still use their own state.
	host.zones[AREA] = PackedVector2Array([
		Vector2(lo.x, CUT), Vector2(hi.x, CUT), hi, Vector2(lo.x, hi.y)
	])
	if lo.distance_to(Vector2(87.49457, -359.49936)) > 0.001 or hi.distance_to(Vector2(497.49457, 157.72)) > 0.001:
		return false
	if host.availability != "all" or not _reviewed(host, data, bounds):
		return false
	host._store_zone(AREA, data.walking_extension.outline)
	host.stops[PICKUP] = START
	host.stops[DROP] = END
	return true
