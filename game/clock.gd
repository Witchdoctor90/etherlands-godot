extends RefCounted
## The time everything daily, weekly and seasonal goes by. It is asked of the network and then carried on
## by the ticks of the device, so turning the clock of the phone changes nothing. Until an answer has come
## the time is not known, and what hangs on it stays closed.
## The day turns at midnight UTC, for everyone at once.

## Any of them will do: every answer over HTTPS bears the date of the server.
const HOSTS := ["https://www.google.com/generate_204", "https://www.cloudflare.com/cdn-cgi/trace", "https://github.com/robots.txt"]
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const DAY := 86400
## A server whose clock says less than this is not to be believed: the game is younger.
const EARLIEST := 1798761600

static var _base := 0
static var _ticks := 0
static var _asking := false
## Nobody waits for a network where the game is run without a screen.
static var _own := DisplayServer.get_name() == "headless"


static func known() -> bool:
	return _own or _base > 0


## Seconds since 1970; 0 when the time is not known.
static func now() -> int:
	if _base > 0:
		return _base + (Time.get_ticks_msec() - _ticks) / 1000
	return int(Time.get_unix_time_from_system()) if _own else 0


## "YYYY-MM-DD", "" when the time is not known.
static func date() -> String:
	return Time.get_date_string_from_unix_time(now()) if known() else ""


static func seconds_to_midnight() -> int:
	return DAY - now() % DAY


static func believe(unix: int) -> bool:
	if unix < EARLIEST:
		return false
	_base = unix
	_ticks = Time.get_ticks_msec()
	return true


static func forget() -> void:
	_base = 0
	_own = false


## "Fri, 01 Jan 2027 20:00:00 GMT" -> seconds since 1970, 0 when it is anything else.
static func read(text: String) -> int:
	var parts := text.strip_edges().split(" ", false)
	if parts.size() != 6 or parts[5] != "GMT" or not parts[2] in MONTHS:
		return 0
	var hours := parts[4].split(":")
	if hours.size() != 3 or not parts[1].is_valid_int() or not parts[3].is_valid_int():
		return 0
	return Time.get_unix_time_from_datetime_dict({"year": int(parts[3]), "month": MONTHS.find(parts[2]) + 1, "day": int(parts[1]),
		"hour": int(hours[0]), "minute": int(hours[1]), "second": int(hours[2])})


## Asks one server after another; `done` is called with true as soon as one has answered, with false when none has.
## Without an answer the time is no longer known: the ticks stand still while the phone sleeps.
static func sync(host: Node, done: Callable) -> void:
	if _own:
		done.call(true)
		return
	if _asking:
		return
	_asking = true
	_ask(host, done, 0)


static func _ask(host: Node, done: Callable, number: int) -> void:
	if number >= HOSTS.size():
		_asking = false
		_base = 0
		done.call(false)
		return
	var request := HTTPRequest.new()
	request.timeout = 6.0
	request.max_redirects = 0
	host.add_child(request)
	request.request_completed.connect(func(_result: int, _code: int, headers: PackedStringArray, _body: PackedByteArray) -> void:
		request.queue_free()
		for header: String in headers:
			if header.to_lower().begins_with("date:") and believe(read(header.substr(5))):
				_asking = false
				done.call(true)
				return
		_ask(host, done, number + 1))
	if request.request(HOSTS[number], [], HTTPClient.METHOD_HEAD) != OK:
		request.queue_free()
		_ask(host, done, number + 1)
