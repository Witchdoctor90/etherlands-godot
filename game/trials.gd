extends RefCounted
## One fight room of a stage sets a condition. Meeting it fills the chest
## further; failing costs nothing but that.

const SURVIVE_TIME := 25.0
const SWIFT_TIME := 30.0
## kind -> what the hero is told
const WORDS := {"survive": "Trial: hold out", "clean": "Trial: take no damage", "swift": "Trial: clear it in time"}

var run: Node
var kind := ""
var won := false
var _left := 0.0
var _taken := 0.0
var _label: Label


func begin(info: Dictionary) -> void:
	kind = ""
	won = false
	if _label:
		_label.visible = false
	if info["type"] != "fight" or info["cleared"] or run.mode == "rush":
		return
	kind = info.get("trial", "")
	if kind == "":
		return
	_left = SURVIVE_TIME if kind == "survive" else SWIFT_TIME
	_taken = run.hero().taken
	run.toast(WORDS[kind])
	if not _label:
		_label = Label.new()
		_label.add_theme_font_size_override("font_size", 12)
		_label.add_theme_color_override("font_color", Color("ffe45e"))
		_label.add_theme_color_override("font_outline_color", Color("0b0816"))
		_label.add_theme_constant_override("outline_size", 3)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_label.offset_left = -80
		_label.offset_right = 80
		_label.offset_top = 30
		run._layer.add_child(_label)
	_label.visible = true
	_show()


func step(delta: float) -> void:
	if kind == "":
		return
	match kind:
		"clean":
			if run.hero().taken > _taken:
				_fail()
				return
		"swift":
			_left -= delta
			if _left <= 0:
				_fail()
				return
		"survive":
			_left -= delta
			# Foes keep coming until the time is up, and then they all fall.
			if _left > 0:
				run._waves_left = maxi(run._waves_left, 1)
			else:
				run._waves_left = 0
				for enemy: Node2D in run.enemies():
					enemy.hp = 0
	_show()


## Called when the room is clear; true if the condition was met.
func finish() -> bool:
	if kind == "":
		return false
	kind = ""
	_label.visible = false
	won = true
	run.toast("Trial won!")
	Sound.play("achievement")
	return true


func reward(into: Dictionary) -> void:
	if not won:
		return
	won = false
	var loot: RefCounted = run.loot
	into["items"].append_array([loot.pick(["gem"]), loot.pick(["gem"]), loot.roll_passive(run.floor_number)])
	if into["weapon"] == "" and run.spare_arm():
		into["weapon"] = loot.roll_weapon(run.floor_number, run.hero().weapons, "rare")


func _fail() -> void:
	kind = ""
	_label.visible = false
	run.toast("Trial failed")
	Sound.play("block")


func _show() -> void:
	_label.text = "NO DAMAGE" if kind == "clean" else "%s  %d" % ["HOLD OUT" if kind == "survive" else "TIME", ceili(maxf(_left, 0))]
