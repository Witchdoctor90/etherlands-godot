extends Node
## Rewarded ads only. Uses Google's public test unit id until release.

signal log_message(text: String)
signal rewarded
## An ad was asked for and there is none because the network is not there.
signal offline

## AdMob's load error for a lost connection.
const NETWORK_ERROR := 2

const TEST_REWARDED_ANDROID := "ca-app-pub-3940256099942544/5224354917"

var _ad: RewardedAd
var _no_network := false
var _load_callback := RewardedAdLoadCallback.new()
var _reward_listener := OnUserEarnedRewardListener.new()
var _content_callback := FullScreenContentCallback.new()
var _init_listener := OnInitializationCompleteListener.new()


func _ready() -> void:
	if not Engine.has_singleton("PoingGodotAdMob"):
		return
	_load_callback.on_ad_loaded = _on_loaded
	_load_callback.on_ad_failed_to_load = func(error: LoadAdError) -> void:
		_no_network = error.code == NETWORK_ERROR
		_say("load failed: " + error.message)
	_reward_listener.on_user_earned_reward = func(_item: RewardedItem) -> void: rewarded.emit()
	_content_callback.on_ad_dismissed_full_screen_content = _reload
	# Loading before the SDK has finished initializing crashes the app.
	_init_listener.on_initialization_complete = func(_status: InitializationStatus) -> void: _reload()
	MobileAds.initialize(_init_listener)


func show_rewarded() -> void:
	if _ad == null:
		_say("ad is not ready (ads work only on Android)")
		if _no_network:
			offline.emit()
			# The next tap may find the network back.
			_reload()
		return
	_ad.show(_reward_listener)


func _reload() -> void:
	if _ad:
		_ad.destroy()
		_ad = null
	RewardedAdLoader.new().load(TEST_REWARDED_ANDROID, AdRequest.new(), _load_callback)


func _on_loaded(ad: RewardedAd) -> void:
	_no_network = false
	_ad = ad
	_ad.full_screen_content_callback = _content_callback
	_say("rewarded ad ready")


func _say(text: String) -> void:
	print("[Ads] ", text)
	log_message.emit(text)
