extends CanvasLayer
## Test builds only: the first script errors are shown on the screen, so that a bug met on a
## phone can be read off a screenshot.

const SHOWN := 3

var _catch := Catch.new()
var _label := Label.new()


class Catch extends Logger:
	var lines: Array[String] = []
	var lock := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type != Logger.ERROR_TYPE_SCRIPT:
			return
		var text := "%s:%d %s" % [file.get_file(), line, rationale if rationale != "" else code]
		lock.lock()
		if lines.size() < SHOWN and not lines.has(text):
			lines.append(text)
		lock.unlock()


func _ready() -> void:
	layer = 100
	_label.position = Vector2(4, 4)
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_color", Color("ff5c6c"))
	_label.add_theme_color_override("font_outline_color", Color("0b0816"))
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)
	OS.add_logger(_catch)


func _exit_tree() -> void:
	OS.remove_logger(_catch)


func _process(_delta: float) -> void:
	_catch.lock.lock()
	_label.text = "\n".join(_catch.lines)
	_catch.lock.unlock()
