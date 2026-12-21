extends Node
## Google Play purchases. Gems are granted only after Play confirms consumption.

signal log_message(text: String)
signal gems_changed(total: int)

const PRODUCTS := {"gems_80": 80, "gems_500": 500, "gems_1200": 1200, "gems_2600": 2600}
const SAVE_PATH := "user://wallet.cfg"

var gems := 0
var _client: BillingClient
var _pending: Dictionary = {}  # purchase_token -> gems


func _ready() -> void:
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) == OK:
		gems = file.get_value("wallet", "gems", 0)
	if not Engine.has_singleton("GodotGooglePlayBilling"):
		return
	_client = BillingClient.new()
	add_child(_client)
	_client.connected.connect(_on_connected)
	_client.disconnected.connect(func() -> void: _say("disconnected"))
	_client.connect_error.connect(func(code: int, message: String) -> void: _say("connect error %d %s" % [code, message]))
	_client.query_product_details_response.connect(_on_products)
	_client.query_purchases_response.connect(_on_purchases)
	_client.on_purchase_updated.connect(_on_purchases)
	_client.consume_purchase_response.connect(_on_consumed)
	_client.start_connection()


func is_available() -> bool:
	return _client != null and _client.is_ready()


func buy(product_id: String) -> void:
	if not is_available():
		_say("Billing is available only in an Android build from Google Play")
		return
	var result: Dictionary = _client.purchase(product_id)
	if result.get("response_code", -1) != BillingClient.BillingResponseCode.OK:
		_say("purchase failed: %s" % result.get("debug_message", "unknown"))


func _on_connected() -> void:
	_say("connected")
	_client.query_product_details(PackedStringArray(PRODUCTS.keys()), BillingClient.ProductType.INAPP)
	# Finishes purchases interrupted by a crash or lost connection.
	_client.query_purchases(BillingClient.ProductType.INAPP)


func _on_products(response: Dictionary) -> void:
	_say("products: %d (code %s)" % [response.get("product_details", []).size(), response.get("response_code")])


func _on_purchases(response: Dictionary) -> void:
	if response.get("response_code", -1) != BillingClient.BillingResponseCode.OK:
		_say("purchases error: %s" % response.get("debug_message", "unknown"))
		return
	for purchase: Dictionary in response.get("purchases", []):
		if purchase["purchase_state"] != BillingClient.PurchaseState.PURCHASED:
			continue
		var amount := 0
		for product_id: String in purchase["product_ids"]:
			amount += PRODUCTS.get(product_id, 0)
		if amount > 0:
			_pending[purchase["purchase_token"]] = amount
			_client.consume_purchase(purchase["purchase_token"])


func _on_consumed(response: Dictionary) -> void:
	var token: String = response.get("token", response.get("purchase_token", ""))
	if response.get("response_code", -1) != BillingClient.BillingResponseCode.OK or not _pending.has(token):
		_say("consume failed: %s" % response)
		return
	var amount: int = _pending[token]
	_pending.erase(token)
	_set_gems(gems + amount)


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
	var file := ConfigFile.new()
	file.set_value("wallet", "gems", gems)
	file.save(SAVE_PATH)
	gems_changed.emit(gems)


func _say(text: String) -> void:
	print("[Store] ", text)
	log_message.emit(text)
