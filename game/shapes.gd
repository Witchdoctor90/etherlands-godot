extends RefCounted
## The area a blade wounds. The same numbers decide who is hit (here) and what is drawn
## (swing.gdshader), so the two cannot drift apart.

## sector: a slice of "angle"; band: a slice with its inner part empty, "size" is how deep
## the wounding rim is; line: a thrust "size" to each side; circle: a blow of radius
## "size" whose far edge is at "reach".


static func of(weapon: Dictionary, grow := 1.0, widen := 1.0) -> Dictionary:
	var row: Dictionary = Data.melee.get(weapon["id"], Data.melee[weapon["template"]])
	var reach: float = (row["reach"] if row["reach"] > 0 else weapon["reach"]) * grow
	var angle: float = row["angle"] if row["angle"] > 0 else weapon["spread"]
	return {"shape": row["shape"], "reach": reach, "half": minf(deg_to_rad(angle) / 2 * widen, PI),
		"size": row["size"] * grow * (widen if row["shape"] != "band" else 1.0)}


static func sector(reach: float, half: float) -> Dictionary:
	return {"shape": "sector", "reach": reach, "half": half, "size": 0.0}


## Whether a body of "radius", "offset" away from where the blow starts, is inside.
static func hits(shape: Dictionary, aim: Vector2, offset: Vector2, radius: float) -> bool:
	var reach: float = shape["reach"]
	var size: float = shape["size"]
	match shape["shape"]:
		"line":
			var along := clampf(offset.dot(aim), 0.0, maxf(reach - size, 0.0))
			return offset.distance_to(aim * along) <= size + radius
		"circle":
			return offset.distance_to(aim * (reach - size)) <= size + radius
	var far := offset.length()
	if far > reach + radius or (shape["shape"] == "band" and far < reach - size - radius):
		return false
	var half: float = shape["half"]
	return half >= PI or far <= radius or absf(aim.angle_to(offset)) <= half + asin(clampf(radius / far, 0.0, 1.0))


## Whether a body stands too near for the blow: in the empty middle of a band, or between
## the hero and a circle.
static func inside(shape: Dictionary, aim: Vector2, offset: Vector2, radius: float) -> bool:
	var reach: float = shape["reach"]
	var size: float = shape["size"]
	match shape["shape"]:
		"band":
			return offset.length() < reach - size - radius and hits(sector(reach, shape["half"]), aim, offset, radius)
		"circle":
			return not hits(shape, aim, offset, radius) and hits({"shape": "line", "reach": reach, "size": size}, aim, offset, radius)
	return false


## The angle the area takes as seen from the hero, for crates, drops and enemy shots.
static func spread(shape: Dictionary) -> float:
	var size: float = shape["size"]
	match shape["shape"]:
		"line":
			return atan2(size, shape["reach"] * 0.5)
		"circle":
			return asin(clampf(size / maxf(shape["reach"] - size, size), 0.0, 1.0))
	return shape["half"]
