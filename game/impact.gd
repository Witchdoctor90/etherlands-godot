extends Node2D
## The weight of an ability on the floor: the ground it strikes, filled and rimmed at its
## true reach, with cracks, flying grit and, where the blows keep falling, streaks.

const GROW := 0.11
const FADE := 0.35

var radius := 60.0
var color := Color.WHITE
## How long the zone stands before it fades.
var hold := 0.3
## Only the rim: for a reach that is shown and not struck.
var outline := false
## Cracks in the floor, for a blow that lands with weight.
var cracked := false
## Streaks keep falling inside it while it stands.
var rain := false
## Where a leap began, relative to here; zero for none.
var trail := Vector2.ZERO

var _age := 0.0
var _cracks: Array = []
var _grit: Array = []


func _ready() -> void:
	z_index = -1
	# Short jagged splits round the middle and near the rim, not spokes from one point.
	for i in 14:
		var angle := TAU * i / 14.0 + randf_range(-0.25, 0.25)
		var from := radius * (0.22 if i % 2 == 0 else 0.55) * randf_range(0.8, 1.2)
		var line := PackedVector2Array()
		for step in 4:
			var turn := angle + randf_range(-0.22, 0.22)
			line.append(Vector2.from_angle(turn) * (from + step * radius * 0.11))
		_cracks.append(line)
	for i in 26:
		var angle := randf() * TAU
		_grit.append([Vector2.from_angle(angle) * radius * randf_range(0.25, 0.7), Vector2.from_angle(angle) * randf_range(30, 90),
			randf_range(18, 44), randf_range(1.5, 3.5)])


func _process(delta: float) -> void:
	_age += delta
	if _age >= GROW + hold + FADE:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var grown := ease(clampf(_age / GROW, 0.0, 1.0), 0.4)
	var alpha := 1.0 - clampf((_age - GROW - hold) / FADE, 0.0, 1.0)
	var flash := 1.0 - clampf(_age / 0.18, 0.0, 1.0)
	var reach := radius * grown
	if not outline:
		draw_circle(Vector2.ZERO, reach, Color(color, (0.22 + 0.4 * flash) * alpha))
	draw_arc(Vector2.ZERO, reach, 0, TAU, 64, Color(0.04, 0.03, 0.09, 0.7 * alpha), 6.0)
	draw_arc(Vector2.ZERO, reach, 0, TAU, 64, Color(color, alpha), 3.0)
	draw_arc(Vector2.ZERO, reach - 4.0, 0, TAU, 64, Color(1, 1, 1, 0.55 * alpha), 1.0)
	# A second wave runs out past the rim and is gone at once.
	var wave := clampf(_age / 0.3, 0.0, 1.0)
	if wave < 1.0:
		draw_arc(Vector2.ZERO, radius * (0.5 + 0.75 * wave), 0, TAU, 64, Color(1, 1, 1, 0.7 * (1.0 - wave)), 2.0)
	if cracked and grown >= 0.6:
		for line: PackedVector2Array in _cracks:
			draw_polyline(line, Color(0.03, 0.02, 0.05, 0.65 * alpha), 1.5)
			draw_polyline(line, Color(color, flash * alpha), 1.0)
	if trail != Vector2.ZERO:
		var fade := 1.0 - clampf(_age / 0.4, 0.0, 1.0)
		draw_line(trail, Vector2.ZERO, Color(color, 0.5 * fade), 14.0 * fade + 1.0)
		draw_line(trail, Vector2.ZERO, Color(1, 1, 1, fade), 3.0 * fade)
	if rain and _age < GROW + hold:
		for i in 14:
			# Each streak has its own place and moment, without keeping any state.
			var turn := fmod(_age * 2.6 + i * 0.37, 1.0)
			var spot := Vector2.from_angle(i * 2.4 + floorf(_age * 2.6 + i * 0.37)) * radius * fmod(0.31 + i * 0.173, 0.95)
			var height := (1.0 - turn) * 46.0
			draw_line(spot + Vector2(-height * 0.25, -height - 9), spot + Vector2(-height * 0.25, -height), Color(1, 1, 1, 0.9 * alpha), 1.5)
			if turn > 0.85:
				draw_arc(spot, 4.0, 0, TAU, 10, Color(color, alpha), 1.0)
	var flight := clampf(_age / 0.45, 0.0, 1.0)
	if flight < 1.0 and not outline:
		for bit: Array in _grit:
			var at: Vector2 = bit[0] + bit[1] * flight + Vector2(0, -bit[2] * sin(flight * PI))
			draw_rect(Rect2(at - Vector2.ONE * bit[3] / 2, Vector2.ONE * bit[3]), Color(color.lightened(0.4), 1.0 - flight))
