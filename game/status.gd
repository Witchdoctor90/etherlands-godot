extends RefCounted
## Effects currently on one enemy, as described in data/statuses.csv.

var active := {}


func add(id: String) -> void:
	var row: Dictionary = Data.statuses[id]
	var stacks := int(active[id]["stacks"]) if active.has(id) else 0
	active[id] = {"left": row["duration"], "stacks": mini(stacks + 1, int(row["stacks"]))}


## Ages the effects and returns the damage they did during this step.
func step(delta: float) -> float:
	var damage := 0.0
	for id: String in active.keys():
		damage += Data.statuses[id]["dps"] * active[id]["stacks"] * delta
		active[id]["left"] -= delta
		if active[id]["left"] <= 0:
			active.erase(id)
	return damage


func total(column: String) -> float:
	var result := 0.0
	for id: String in active:
		result = maxf(result, Data.statuses[id][column])
	return result
