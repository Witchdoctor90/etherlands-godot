extends Node2D
## The stall of the merchant or the alchemist: goods lie on the counter over their prices, and whoever
## stands before one of them and has the coins takes it away. No screen opens.

const Beacon := preload("res://game/beacon.gd")
const Services := preload("res://game/services.gd")
const Captives := preload("res://game/captives.gd")
const FONT := preload("res://assets/fonts/pixelify-sans-latin-700-normal.woff2")
const LINE := Color("0b0816")
const RARITY := {"common": Color("d8d0f5"), "rare": Color("27d3f5"), "epic": Color("ff4fc0"), "legend": Color("ffe45e")}
## Where the foot of the counter stands, and the tiles nobody walks through.
const PLACE := Vector2(240, 160)
const TILES := Rect2i(9, 4, 12, 6)
## Middle of the slots, from the middle of the counter.
const SLOTS := {"merchant": [-72.0, -36.0, 0.0, 36.0, 72.0], "alchemist": [-48.0, 0.0, 48.0]}
## Height of the cloth the goods lie on, and of the middle of the price tags.
const CLOTH := -21.0
const TAG := -8.0
## A crate beside the stall holds other goods, for gems.
const CRATE := Vector2(122, 6)
## Gems are real money: the crate asks once more within this time.
const SURE := 4.0
const WIDEST := 30.0
## The ware the hero stands at rises over his head.
const RAISED := 15.0

var run: Node
## "merchant" or "alchemist".
var kind := "merchant"
var _slots: Array = []
var _wares: Array = []
var _goods: Array[Sprite2D] = []
var _tags := Node2D.new()
var _crate: AnimatedSprite2D
## The slot the hero stands at, or -1.
var _chosen := -1
var _shake := 0.0
var _sure_left := 0.0


## Puts the stall into the room round the merchant who already stands there.
func build(keeper: Node2D) -> void:
	position = PLACE
	_slots = SLOTS[kind]
	keeper.position = PLACE + Vector2(0, -34)
	for x in range(TILES.position.x, TILES.end.x):
		for y in range(TILES.position.y, TILES.end.y):
			run._room.block(Vector2i(x, y))
	var back := _layer("back")
	back.position = PLACE + Vector2(0, -40)
	back.offset = Vector2(0, -24)
	run._world.add_child(back)
	var rug := _layer("rug")
	rug.position = PLACE + Vector2(0, 20)
	rug.z_index = -1
	run._world.add_child(rug)
	var front := _layer("front")
	front.position = Vector2(0, -52)
	add_child(front)
	for i in _slots.size():
		var ware := Sprite2D.new()
		add_child(ware)
		_goods.append(ware)
	_tags.draw.connect(_draw_tags)
	add_child(_tags)
	run._world.add_child(self)
	for side: float in [-96.0, 96.0]:
		run.lights.lamp(PLACE + Vector2(side, -58), 60.0, Color("ffc46b"), 0.5)
	run.lights.lamp(PLACE + Vector2(0, 14), 110.0, Color("ffd9a0"), 0.3)
	if kind == "merchant" and not run.cells[run.at].get("restocked", false):
		_crate = run._sprite("pr-crate-2", PLACE + CRATE)
		_crate.scale = Vector2.ONE * 1.5
	lay_out()


## A picture drawn for this stall, two of its pixels to one of the world.
func _layer(id: String) -> Sprite2D:
	var node := Sprite2D.new()
	node.texture = load("res://assets/stall/%s-%s.png" % [kind, id])
	node.scale = Vector2(0.5, 0.5)
	if id == "back":
		node.offset *= 2.0
	return node


## Shows what is still for sale.
func lay_out() -> void:
	_wares = run.services.wares()
	for i in _slots.size():
		var ware := _goods[i]
		ware.visible = not _wares[i]["sold"]
		ware.texture = SpriteLibrary.icon(_wares[i]["id"])
		var size := ware.texture.get_size()
		ware.scale = Vector2.ONE * (minf(WIDEST / size.x, 1.0) if Data.weapons.has(_wares[i]["id"]) else 1.25)
		ware.position = Vector2(_slots[i], CLOTH - size.y * ware.scale.y / 2.0 + 3.0)
		ware.set_meta(&"rest", ware.position.y)


func ware(slot: int) -> Dictionary:
	return _wares[slot]


## What the hero can reach here, in the form of the run's list of usable things.
func options() -> Array:
	var list := []
	for i in _slots.size():
		if not _wares[i]["sold"]:
			var price: int = _wares[i]["price"]
			var lacks := price - int(run.coins)
			list.append({"kind": "ware", "word": "BUY", "at": PLACE + Vector2(_slots[i], 12), "slot": i,
				"say": "BUY  %d" % price if lacks <= 0 else "NEED %d MORE" % lacks, "poor": lacks > 0,
				"over": PLACE + Vector2(_slots[i], CLOTH - RAISED - 18)})
	if _crate:
		var asks := "%d GEMS" % Services.REROLL_GEMS
		list.append({"kind": "restock", "word": "SURE?" if _sure_left > 0 else "SWAP", "at": _crate.position + Vector2(0, 6), "node": _crate,
			"say": "SURE?  " + asks if _sure_left > 0 else "NEW GOODS  " + asks, "poor": Store.gems < Services.REROLL_GEMS})
	return list


## Why it would be a waste to buy this now, or nothing.
func _useless(slot: int) -> String:
	var hero: Node2D = run.hero()
	if (slot == 4 if kind == "merchant" else slot == 0) and hero.hp >= hero.max_hp:
		return "You are not hurt"
	if kind == "alchemist" and slot == 1 and hero.energy >= hero.max_energy:
		return "Your energy is full"
	return ""


## Takes the ware home, if the purse allows it.
func buy(slot: int) -> bool:
	if _wares[slot]["sold"]:
		return false
	var lacks: int = _wares[slot]["price"] - int(run.coins)
	var refusal := "Not enough coins: %d more" % lacks if lacks > 0 else _useless(slot)
	if refusal != "":
		_shake = 0.35
		run.toast(refusal)
		Sound.play("error")
		run.buzz(30)
		return false
	run.services.act("buy" if kind == "merchant" else "brew", str(slot))
	run.effect("fx-pickup", PLACE + _goods[slot].position)
	run._npc.play(&"act")
	run.toast(_wares[slot]["name"])
	lay_out()
	run.checkpoint()
	return true


func restock() -> void:
	if Store.gems < Services.REROLL_GEMS:
		run.toast("Not enough gems")
		Sound.play("error")
		return
	if _sure_left <= 0:
		_sure_left = SURE
		Sound.play("menu")
		return
	run.services.act("restock", "")
	run.effect("fx-poof", _crate.position + Vector2(0, -8))
	_crate.queue_free()
	_crate = null
	for i in _slots.size() - 1:
		run.effect("fx-teleport", PLACE + _goods[i].position)
	lay_out()
	run.checkpoint()


## Which ware the hero stands at.
func choose(slot: int) -> void:
	if slot != _chosen:
		if _chosen >= 0:
			Beacon.strip(_goods[_chosen])
		_chosen = slot
		if slot >= 0:
			Beacon.dress(_goods[slot], Color.WHITE)


func _process(delta: float) -> void:
	_shake = maxf(_shake - delta, 0.0)
	_sure_left -= delta
	for i in _goods.size():
		var lift := RAISED + sin(Time.get_ticks_msec() / 160.0) if i == _chosen else 0.0
		_goods[i].position.y = lerpf(_goods[i].position.y, _goods[i].get_meta(&"rest") - lift, minf(delta * 14.0, 1.0))
	_tags.queue_redraw()


func _words(at: Vector2, text: String, color: Color) -> void:
	_tags.draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 3, LINE)
	_tags.draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, color)


## A board under every ware: its price in gold, or in red for a purse too light.
func _draw_tags() -> void:
	for i in _slots.size():
		var gone: bool = _wares[i]["sold"]
		var poor: bool = not gone and _wares[i]["price"] > int(run.coins)
		var text := "SOLD" if gone else str(_wares[i]["price"])
		var wide := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var icon := 0.0 if gone else 10.0
		var middle := Vector2(_slots[i], TAG)
		if i == _chosen:
			middle.x += sin(_shake * 60.0) * _shake * 8.0
		var board := Rect2(middle - Vector2(16, 6), Vector2(32, 12))
		_tags.draw_rect(board.grow(1), LINE)
		_tags.draw_rect(board, Color.WHITE if i == _chosen else RARITY[_wares[i]["rarity"]] if not gone else Color("4b3f82"))
		_tags.draw_rect(board.grow(-1), Color("231b40"))
		if not gone:
			_tags.draw_texture(SpriteLibrary.frame("ic-coin"), (middle + Vector2(-(wide + icon) / 2.0, -4.5)).round())
		_words((middle + Vector2(-(wide + icon) / 2.0 + icon, 3)).round(), text, Color("8a80b8") if gone else Color("ff5c6c") if poor else Color("5cf07f") if run.services.owed() else Color("ffe45e"))
	if run.services.owed():
		# A plate hung on the awning, for one who set the keeper free.
		var note := "-%d%%" % roundi(Captives.DISCOUNT * 100)
		var plate := Rect2(Vector2(48, -82 + sin(Time.get_ticks_msec() / 300.0)).round(), Vector2(34, 16))
		_tags.draw_rect(plate.grow(1), LINE)
		_tags.draw_rect(plate, Color("5cf07f"))
		_tags.draw_rect(plate.grow(-1), Color("14604a"))
		_words(plate.position + Vector2((34 - FONT.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x) / 2.0, 11), note, Color.WHITE)
	if _crate:
		var at: Vector2 = _crate.position - PLACE + Vector2(0, 14)
		var board := Rect2(at - Vector2(13, 6), Vector2(26, 12))
		_tags.draw_rect(board.grow(1), LINE)
		_tags.draw_rect(board, Color("5fd8ff"))
		_tags.draw_rect(board.grow(-1), Color("231b40"))
		_tags.draw_texture(SpriteLibrary.frame("ic-gem"), at + Vector2(-10, -4.5))
		_words(at + Vector2(3, 3), str(Services.REROLL_GEMS), Color("aef4ff") if Store.gems >= Services.REROLL_GEMS else Color("ff5c6c"))
