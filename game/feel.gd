extends RefCounted
## The small things that make a blow land: a short stop of time, a kick of the camera
## against the shot, a shake, a look ahead towards the aim and spent cases on the floor.

const Meta := preload("res://game/meta.gd")
## Ordinary hits stop time no more often than this, so fast guns do not crawl.
const STOP_GAP := 0.1
const KICK_RETURN := 30.0
const LEAD := 24.0
const BOSS_LEAD := 64.0
## How far the camera draws back when the guard himself is in the hall, and how near it is without him.
const WIDE := 0.76
const NEAR := 1.0
const CASINGS := 60
const BRASS_GUNS: Array[String] = ["pistol", "smg", "shotgun", "minigun", "sniper", "double", "auto", "slug", "burst"]

var run: Node
var _stop := 0.0
var _gap := 0.0
var _kick := Vector2.ZERO
var _shake := 0.0
var _power := 0.0
var _lead := Vector2.ZERO
## The zoom in the hall of the guard; 0 anywhere else.
var _zoom := 0.0
var _cases: Array = []


## A new room: nothing carries over.
func clear() -> void:
	_stop = 0.0
	_kick = Vector2.ZERO
	_shake = 0.0
	_lead = Vector2.ZERO
	_zoom = 0.0
	_cases.clear()


## Stops the fight for a moment. A long stop (a boss, a barrel) ignores the gap.
func stop(time: float) -> void:
	if time < 0.05 and _gap > 0:
		return
	_stop = maxf(_stop, time)
	_gap = STOP_GAP


## True while the fight stands still.
func stopped(delta: float) -> bool:
	_gap -= delta
	if _stop <= 0:
		return false
	_stop -= delta
	return true


func kick(direction: Vector2, pixels: float) -> void:
	_kick = -direction * maxf(pixels, _kick.length())


func shake(time: float, pixels: float) -> void:
	if _shake <= 0 or pixels >= _power:
		_power = pixels
	_shake = maxf(_shake, time)


## Where the camera looks from the hero, and how far it jerks.
func camera(delta: float, camera_node: Camera2D, hero: Node2D, moving: bool) -> void:
	var wanted := Vector2.ZERO
	if hero.is_alive() and (hero.target or moving):
		wanted = hero.aim * LEAD
	# A great boss is kept in view whole, with its head below the bar of its health.
	var boss: Node2D = run._boss
	if boss and boss._boss["kind"] == "boss" and hero.is_alive():
		var middle: Vector2 = boss.position + Vector2(0, boss.ground + boss._box.get_center().y) - hero.position
		wanted = (middle * 0.45 + Vector2(0, -14)).limit_length(BOSS_LEAD)
	if run.finale:
		# The guard is as tall as the hall: the view stays with both, and hardly follows the hero.
		var wide: bool = run.finale.wide()
		wanted = Vector2(lerpf(240.0, hero.position.x, 0.3), clampf(hero.position.y * 0.3 + 68.0, 92.0, 141.0)) - hero.position
		if run.finale.focus != Vector2.INF:
			wanted = run.finale.focus - hero.position
		elif wide:
			# He is taller than the hall itself.
			wanted = Vector2(lerpf(240.0, hero.position.x, 0.15), 88.0) - hero.position
		# The last scene has the camera to itself.
		if not run.finale.quiet:
			_zoom = lerpf(_zoom if _zoom > 0 else camera_node.zoom.x, WIDE if wide else NEAR, 1.0 - exp(-delta * (2.6 if wide else 1.8)))
			if absf(_zoom - NEAR) < 0.004 and not wide:
				_zoom = NEAR
			camera_node.zoom = Vector2.ONE * _zoom
	_lead = _lead.lerp(wanted, minf(delta * 4.0, 1.0))
	camera_node.position = _lead
	_kick = _kick.move_toward(Vector2.ZERO, delta * KICK_RETURN)
	_shake -= delta
	var jitter := Vector2.ZERO
	if _shake > 0:
		jitter = Vector2(run.random.randf_range(-_power, _power), run.random.randf_range(-_power, _power))
	camera_node.offset = _kick + jitter if Meta.setting("shake") else Vector2.ZERO


func lead_from(where: Vector2) -> void:
	_lead = where


## A spent case flies out of the gun and stays on the floor.
func casing(hero: Node2D, template: String) -> void:
	if not BRASS_GUNS.has(template):
		return
	var piece := ColorRect.new()
	piece.size = Vector2(2, 1)
	piece.color = Color("d94a3a") if template == "shotgun" else Color("e8b84a")
	piece.position = hero.position + Vector2(0, -7)
	run._floor_layer.add_child(piece)
	var side := -1.0 if hero.aim.x >= 0 else 1.0
	var land: Vector2 = hero.position + Vector2(side * run.random.randf_range(5, 14), run.random.randf_range(-1, 5))
	var tween := piece.create_tween()
	tween.tween_property(piece, "position:x", land.x, 0.25)
	tween.parallel().tween_property(piece, "position:y", piece.position.y - 7, 0.1).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(piece, "position:y", land.y, 0.15).set_delay(0.1).set_ease(Tween.EASE_IN)
	_cases.append(piece)
	if _cases.size() > CASINGS:
		var old: Variant = _cases.pop_front()
		if is_instance_valid(old):
			old.queue_free()
