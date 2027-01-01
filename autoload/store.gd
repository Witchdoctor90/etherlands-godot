extends Node
## Google Play purchases. Gems are granted only after Play confirms consumption.

signal log_message(text: String)
signal gems_changed(total: int)
## Play has told what the products cost.
signal prices_changed
## Something the player asked to buy did not go through for want of a network.
signal offline

## Play's codes for a connection that is not there: disconnected, unavailable, network error.
const NO_NETWORK := [-1, 2, 12]

const PRODUCTS := {"gems_80": 80, "gems_500": 500, "gems_1200": 1200, "gems_2600": 2600}
## Bought once and kept: Play remembers it, so it comes back after a new install too.
const OATH := "keepers_oath"
const SaveFile := preload("res://scripts/save_file.gd")
const PATH := "user://account.json"
## The wallet of earlier builds, read once.
const OLD_PATH := "user://wallet.cfg"
## How many finished purchases are remembered against being granted twice.
const KEPT_TOKENS := 200

var gems := 0
var _client: BillingClient
## Product id -> the price as Play words it, in the player's own money.
var prices := {}
var _buying := false
## The Keeper's Oath is sworn.
var oath := false
## The month whose season pass was bought with gems, "YYYY-MM".
var pro_month := ""
## Keys of everything already paid out: purchase tokens and finished runs.
var _granted: Array = []


func _ready() -> void:
	load_account()
	if not Engine.has_singleton("GodotGooglePlayBilling"):
		return
	_client = BillingClient.new()
	add_child(_client)
	_client.connected.connect(_on_connected)
	_client.disconnected.connect(func() -> void: _say("disconnected"))
	_client.connect_error.connect(func(code: int, message: String) -> void: _say("connect error %d %s" % [code, message]))
	_client.query_product_details_response.connect(_on_products)
	_client.query_purchases_response.connect(_on_owned)
	_client.on_purchase_updated.connect(_on_purchases)
	_client.consume_purchase_response.connect(_on_consumed)
	_client.start_connection()


func load_account() -> void:
	var data := SaveFile.read(PATH)
	if data.is_empty():
		var old := ConfigFile.new()
		if old.load(OLD_PATH) == OK:
			gems = int(old.get_value("wallet", "gems", 0))
			_write()
		return
	gems = int(data.get("gems", 0))
	pro_month = String(data.get("pro_month", ""))
	# A pass of the old kind, bought once for good, covers the month it is first seen in.
	if pro_month == "" and data.get("pro", false):
		pro_month = Time.get_date_string_from_system().left(7)
	_granted = data.get("granted", [])
	oath = data.get("oath", false)


func is_available() -> bool:
	return _client != null and _client.is_ready()


func buy(product_id: String) -> void:
	if not is_available():
		_say("Billing is available only in an Android build from Google Play")
		if _client:
			offline.emit()
		return
	_buying = true
	var result: Dictionary = _client.purchase(product_id)
	if result.get("response_code", -1) != BillingClient.BillingResponseCode.OK:
		_failed(result.get("response_code", -1))
		_say("purchase failed: %s" % result.get("debug_message", "unknown"))


func _on_connected() -> void:
	_say("connected")
	_client.query_product_details(PackedStringArray(PRODUCTS.keys() + [OATH]), BillingClient.ProductType.INAPP)
	# Finishes purchases interrupted by a crash or lost connection.
	_client.query_purchases(BillingClient.ProductType.INAPP)


func _on_products(response: Dictionary) -> void:
	_say("products: %d (code %s)" % [response.get("product_details", []).size(), response.get("response_code")])
	for product: Dictionary in response.get("product_details", []):
		for offer: Dictionary in product.get("one_time_purchase_offer_details_list", []):
			prices[product["product_id"]] = offer["formatted_price"]
			break
	prices_changed.emit()


func _failed(code: int) -> void:
	if _buying and code in NO_NETWORK:
		offline.emit()
	_buying = false


## Everything Play holds for this account: an oath that was paid back is not among it.
func _on_owned(response: Dictionary) -> void:
	if response.get("response_code", -1) == BillingClient.BillingResponseCode.OK:
		set_oath(response.get("purchases", []).any(func(purchase: Dictionary) -> bool:
			return OATH in purchase["product_ids"] and purchase["purchase_state"] == BillingClient.PurchaseState.PURCHASED))
	_on_purchases(response)


func set_oath(sworn: bool) -> void:
	if oath == sworn:
		return
	oath = sworn
	_write()
	gems_changed.emit(gems)


func _on_purchases(response: Dictionary) -> void:
	if response.get("response_code", -1) != BillingClient.BillingResponseCode.OK:
		_say("purchases error: %s" % response.get("debug_message", "unknown"))
		_failed(response.get("response_code", -1))
		return
	for purchase: Dictionary in response.get("purchases", []):
		if purchase["purchase_state"] != BillingClient.PurchaseState.PURCHASED:
			continue
		if OATH in purchase["product_ids"]:
			set_oath(true)
			# Not acknowledged within three days, Play gives the money back.
			if not purchase.get("is_acknowledged", false):
				_client.acknowledge_purchase(purchase["purchase_token"])
			continue
		var amount := 0
		for product_id: String in purchase["product_ids"]:
			amount += PRODUCTS.get(product_id, 0)
		if amount > 0:
			# Paid out and remembered in one write, only then consumed: a kill in between
			# brings the purchase back, and the key stops a second payment.
			if grant(purchase["purchase_token"], amount):
				_client.consume_purchase(purchase["purchase_token"])


func _on_consumed(response: Dictionary) -> void:
	if response.get("response_code", -1) != BillingClient.BillingResponseCode.OK:
		_say("consume failed, Play will offer it again: %s" % response)


## Adds gems once for a key. True when the key is safely on disk, now or from before.
func grant(key: String, amount: int) -> bool:
	if _granted.has(key):
		return true
	_granted.append(key)
	while _granted.size() > KEPT_TOKENS:
		_granted.pop_front()
	gems += amount
	if not _write():
		_granted.erase(key)
		gems -= amount
		return false
	gems_changed.emit(gems)
	return true


func set_pro(month: String) -> void:
	pro_month = month
	_write()


func _write() -> bool:
	return SaveFile.write(PATH, {"version": 1, "gems": gems, "pro_month": pro_month, "oath": oath, "granted": _granted})


## Gems earned in the game.
func add(amount: int) -> void:
	if amount > 0:
		_set_gems(gems + amount)


## Asks Play again for purchases that were not finished.
func restore() -> void:
	if is_available():
		_client.query_purchases(BillingClient.ProductType.INAPP)


func spend(amount: int) -> bool:
	if gems < amount:
		return false
	_set_gems(gems - amount)
	return true


func _set_gems(total: int) -> void:
	gems = total
	_write()
	gems_changed.emit(gems)


func _say(text: String) -> void:
	print("[Store] ", text)
	log_message.emit(text)
