extends Node2D
## A blow as wide as the hall. "stop": a curtain of eyes that lets through whoever stands still;
## "run": arrows that let through whoever moves; "wave": blades that rain everywhere but in one
## lane, and the lane wanders.

const TELL := 0.95
const PACE := 210.0
const LANE := 40.0
const WAVE_TELL := 0.9
const WAVE_LONG := 3.0

var kind := "stop"
var damage := 20.0
var by := ""
var way := 1.0
var tempo := 1.0
## The floor it lies on.
var area := Rect2(16, 16, 448, 256)
var _age := 0.0
## 0 on its way, 1 let through, 2 struck.
var _judged := 0
var _judged_at := 0.0
var _lane := 240.0
var _from := 240.0
var _sway := 1.0


func _ready() -> void:
	z_index = 6
	_from = _lane
	_sway = 1.0 if randf() < 0.5 else -1.0


func front() -> float:
	var start := area.position.x - 50.0 if way > 0 else area.end.x + 50.0
	return start + way * maxf(_age - TELL / tempo, 0.0) * PACE


func lane() -> float:
	var at := maxf(_age - WAVE_TELL, 0.0)
	return clampf(_from + _sway * sin(at * 1.05) * 105.0, area.position.x + LANE, area.end.x - LANE)


## Returns false once it is over.
func step(delta: float, hero: Node2D) -> bool:
	_age += delta
	queue_redraw()
	if kind == "wave":
		if _age > WAVE_TELL and _age < WAVE_TELL + WAVE_LONG and absf(hero.position.x - lane()) > LANE:
			hero.hurt(damage * 0.6, by)
		return _age < WAVE_TELL + WAVE_LONG + 0.2
	var x := front()
	if _judged == 0 and (x - hero.position.x) * way >= 0:
		var moving: bool = hero.velocity.length() > 8.0
		_judged = 1 if moving == (kind == "run") else 2
		_judged_at = _age
		Sound.play("block" if _judged == 1 else "hit")
		if _judged == 2:
			# No dash passes through a rule.
			hero.break_dash()
			hero.hurt(damage, by)
	return x > area.position.x - 60 and x < area.end.x + 60


func _put(sprite: String, frame: int, at: Vector2, large := 1.0, mirror := false, tint := Color.WHITE) -> void:
	var picture := SpriteLibrary.frame(sprite, frame)
	draw_set_transform(at, 0.0, Vector2(-large if mirror else large, large))
	draw_texture(picture, -picture.get_size() / 2.0, tint)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if kind == "wave":
		_draw_wave()
		return
	if _age < TELL / tempo:
		var edge := area.position.x + 26.0 if way > 0 else area.end.x - 26.0
		for n in 3:
			_put("ui-tell-" + kind, int(_age * 10.0) % 6, Vector2(edge, area.position.y + area.size.y * (n + 0.5) / 3.0), 1.2, way < 0)
		return
	var x := front()
	var rows := int(ceilf(area.size.y / 96.0))
	for n in rows:
		var at := Vector2(x, area.position.y + 48.0 + n * (area.size.y - 96.0) / maxf(rows - 1, 1))
		if _judged == 0:
			var sprite := "fx-%s-wall" % kind
			_put(sprite, int(_age * float(SpriteLibrary.entry(sprite)["fps"])) % int(SpriteLibrary.entry(sprite)["frames"]), at, 1.0, way < 0)
		elif _age - _judged_at < 0.5:
			_put("fx-%s-%s" % [kind, "pass" if _judged == 1 else "fail"], mini(int((_age - _judged_at) * 12.0), 5), at, 1.0, way < 0)


func _draw_wave() -> void:
	var middle := lane()
	var left := Rect2(area.position, Vector2(middle - LANE - area.position.x, area.size.y))
	var right := Rect2(middle + LANE, area.position.y, area.end.x - middle - LANE, area.size.y)
	var coming := _age < WAVE_TELL
	for part: Rect2 in [left, right]:
		draw_rect(part, Color(1.0, 0.22, 0.28, 0.1 + 0.16 * minf(_age / WAVE_TELL, 1.0)))
	draw_line(Vector2(middle - LANE, area.position.y), Vector2(middle - LANE, area.end.y), Color(1.0, 0.35, 0.4, 0.9), 1.0)
	draw_line(Vector2(middle + LANE, area.position.y), Vector2(middle + LANE, area.end.y), Color(1.0, 0.35, 0.4, 0.9), 1.0)
	if coming:
		return
	var picture := SpriteLibrary.frame("fx-feathers-wave", int(_age * 14.0) % 8)
	for part: Rect2 in [left, right]:
		var y := part.position.y
		while y < part.end.y:
			var x := area.position.x
			while x < part.end.x:
				var cell := Rect2(x, y, 128, 128)
				var seen := cell.intersection(part)
				if seen.size.x > 0 and seen.size.y > 0:
					draw_texture_rect_region(picture, seen, Rect2(seen.position - cell.position, seen.size))
				x += 128.0
			y += 128.0
