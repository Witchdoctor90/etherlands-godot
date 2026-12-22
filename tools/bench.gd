extends SceneTree
## Weapon bench: every weapon is held down against dummies, stepped as the game steps it,
## and what it really deals and costs is written to a table.
##   godot --headless --path . --fixed-fps 60 -s tools/bench.gd -- [out.csv] [weapon ids...]
## Dummies walk back after a shove, so knockback costs a weapon what it would in a fight.
## A gun is tried from afar and from close and keeps the better of the two: a player
## stands where the weapon works. The table says which it was.

const SECONDS := 20.0
const TICK := 1.0 / 60.0
const HP := 1000000000.0
const WALK := 35.0
## Where the dummies stand, seen from the hero: guns are fired from afar, blades from close.
const FAR := {"one": [Vector2(70, 0)],
	"pack": [Vector2(64, 0), Vector2(70, -20), Vector2(70, 20), Vector2(90, -10), Vector2(90, 10), Vector2(112, 0)]}
const CLOSE := {"one": [Vector2(36, 0)],
	"pack": [Vector2(36, 0), Vector2(40, -20), Vector2(40, 20), Vector2(56, -10), Vector2(56, 10), Vector2(76, 0)]}
const NEAR := {"one": [Vector2(24, 0)],
	"pack": [Vector2(24, 0), Vector2(22, -18), Vector2(22, 18), Vector2(40, -10), Vector2(40, 10), Vector2(56, 0)]}

var _app: Node
var _run: Node
var _frame := 0
var _queue: Array = []
var _rows: Array = []
var _out := "user://bench.csv"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
		_queue = Array(args.slice(1))
	_app = load("res://scenes/app.tscn").instantiate()
	root.add_child(_app)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 5:
		_app.act("@run")
		_run = _app.run
	if _frame < 10:
		return false
	var data: Node = root.get_node("Data")
	if _frame == 10:
		_run.set_physics_process(false)
		if _queue.is_empty():
			_queue = data.weapons.keys()
	if _queue.is_empty():
		_write()
		return true
	# One weapon a frame, so that spent effects are freed in between.
	var id: String = _queue.pop_front()
	var melee: bool = data.weapon(id)["kind"] == "melee"
	var one := _measure(data, id, (NEAR if melee else FAR)["one"])
	var pack := _measure(data, id, (NEAR if melee else FAR)["pack"])
	var from := "melee" if melee else "far"
	if not melee:
		var close_one := _measure(data, id, CLOSE["one"])
		var close_pack := _measure(data, id, CLOSE["pack"])
		if close_one[0] * close_pack[0] > one[0] * pack[0] or (one[0] + pack[0] < close_one[0] + close_pack[0] and one[0] * pack[0] == 0):
			one = close_one
			pack = close_pack
			from = "close"
	var row: Dictionary = data.weapon(id)
	_rows.append([id, row["name"], row["rarity"], row["template"], row["kind"], row.get("cast", ""), row["element"],
		one[0], pack[0], one[1], pack[1], from])
	return false


## [damage a second, energy a second].
func _measure(data: Node, id: String, places: Array) -> Array:
	seed(hash(id))
	var hero: Node2D = _run.hero()
	for enemy in _run.enemies().duplicate():
		_run.enemies().erase(enemy)
		enemy.free()
	for shot: Node2D in _run._shots + _run._enemy_shots:
		shot.queue_free()
	_run._shots.clear()
	_run._enemy_shots.clear()
	_run.combat.clear()
	var at: Vector2 = _run._room.inner().get_center() + Vector2(-60, 0)
	# Another weapon in hand first, so that nothing of the last measurement is carried over.
	hero.equip("gun-pistol")
	hero.equip(id)
	hero._shot_left = 0.0
	hero._combo_left = 0.0
	hero.combo = 0
	hero.crit = -1.0
	hero.position = at
	var dummies: Array = []
	var script: GDScript = load("res://game/enemy.gd")
	for place: Vector2 in places:
		var enemy: Node2D = script.new()
		enemy.setup("slime")
		_run._add_enemy(enemy)
		enemy.position = at + place
		enemy.hp = HP
		enemy.speed = 0
		enemy.seen = true
		enemy._spawn_left = 0
		dummies.append(enemy)
	var spent := 0.0
	for tick in int(SECONDS / TICK):
		hero.position = at
		hero.energy = hero.max_energy
		if hero.step(TICK, Vector2.ZERO, _run.enemies(), true) and hero.pay_shot():
			_run.combat.fire(hero, hero.strength() * _run.damage_bonus * hero.weapon["damage"])
		_run.combat.step(TICK)
		for i in dummies.size():
			var enemy: Node2D = dummies[i]
			enemy._step_status(TICK)
			var home: Vector2 = at + places[i]
			var walk := Vector2.ZERO if enemy.status.total("stun") > 0 or enemy.pull != Vector2.ZERO else (home - enemy.position).limit_length(WALK * TICK) / TICK
			enemy.position += (walk + enemy._knockback + enemy.pull) * TICK
			enemy.pull = Vector2.ZERO
			enemy._knockback = enemy._knockback.move_toward(Vector2.ZERO, TICK * 500)
		for shot: Node2D in _run._shots.duplicate():
			if not shot.step(TICK, _run.enemies(), _run._room.inner().grow(10), _run.combat.on_hit):
				_run._shots.erase(shot)
				shot.queue_free()
		spent += hero.max_energy - hero.energy
	var dealt := 0.0
	for enemy: Node2D in dummies:
		dealt += HP - enemy.hp
	return [snappedf(dealt / SECONDS, 0.1), snappedf(spent / SECONDS, 0.01)]


func _write() -> void:
	var file := FileAccess.open(_out, FileAccess.WRITE)
	file.store_csv_line(PackedStringArray(["id", "name", "rarity", "template", "kind", "cast", "element",
		"dps_one", "dps_pack", "energy_one", "energy_pack", "from"]))
	for row: Array in _rows:
		file.store_csv_line(PackedStringArray(row.map(func(v: Variant) -> String: return str(v))))
	print("bench: %d weapons -> %s" % [_rows.size(), _out])
