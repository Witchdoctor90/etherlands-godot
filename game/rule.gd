extends Node2D
## A long blow of the guard with a rule of its own, which the hero has to find out. What it does is
## told by its age alone: hurts() can be asked about any moment, by the tests and by the bots too.

signal jolt

const FLOOR := Rect2(16, 16, 448, 256)
const RED := Color(1.0, 0.22, 0.28)
const LINE := Color("0b0816")
const PALE := Color("fff3c4")

var damage := 20.0
var by := ""
## The share of the guard's blow it weighs.
var weight := 0.8
var tempo := 1.0
var guard: Node2D
var _age := 0.0


## Called once, when it is known where the hero stands.
func begin(_hero: Node2D) -> void:
	pass


## Seconds by its own clock, which runs as fast as the guard's.
func length() -> float:
	return 1.0


func hurts(_spot: Vector2, _at: float) -> bool:
	return false


## What happens between two moments, once.
func _pass(_from: float, _hero: Node2D) -> void:
	pass


func _crossed(from: float, moment: float) -> bool:
	return from < moment and _age >= moment


## Returns false once it is over.
func step(delta: float, hero: Node2D) -> bool:
	var from := _age
	_age += delta * tempo
	_pass(from, hero)
	if hurts(hero.position, _age):
		hero.hurt(damage * weight, by)
	queue_redraw()
	return _age < length()
