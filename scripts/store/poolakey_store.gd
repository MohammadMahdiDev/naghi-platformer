extends RefCounted
## v1.1: the REAL store driver: Cafe Bazaar in-app billing through Poolakey, via the vendored plugin
## addons/poolakey (DexterFstone/godot-poolakey v4.2.3, MIT; Android singleton "GodotPoolakey", Poolakey 2.2.0).
## drivers.gd creates it only when store_config.cfg has the Bazaar RSA key AND the singleton exists.
## Same interface as fake_store.gd: purchase(sku, done), consume(sku, done), owned_skus(), price_of(sku).
## Results: "" bought, "owned" (already owned / pack not consumed yet), "cancelled", "unavailable".
## Bazaar answers asynchronously and its signals may come from the Android UI thread, so every handler only
## hands over with call_deferred; owned_skus() and price_of() answer from what Bazaar last reported.

const SINGLETON := "GodotPoolakey"
const GRANTED_PATH := "user://iap_granted.cfg"   # purchase tokens whose tickets Game already gave
const BUY_STALE_MS := 180000                       # a purchase flow with no answer for 3 min is dropped
const RECONNECT_GAP_MS := 30000

var rsa := ""
var connected := false
var owned: Array = []            # product ids Bazaar says this account owns (full version + unconsumed packs)
var tokens: Dictionary = {}      # product id -> purchase token
var prices: Dictionary = {}      # product id -> Bazaar's price text
var _s: Object = null
var _buy_sku := ""
var _buy_done = null
var _buy_ms := 0
var _consume_queue: Array = []   # [sku, token, done]
var _consuming := false
var _last_connect_ms := -100000000


func _init(key: String) -> void:
	rsa = key
	if rsa == "" or not Engine.has_singleton(SINGLETON):
		return
	_s = Engine.get_singleton(SINGLETON)
	_s.connect("connection_succeed", func(): _on_connected.call_deferred())
	_s.connect("connection_failed", func(m): _on_disconnected.call_deferred(str(m)))
	_s.connect("disconnected", func(): _on_disconnected.call_deferred("disconnected"))
	_s.connect("purchase_succeed", func(info): _on_bought.call_deferred(info))
	_s.connect("purchase_canceled", func(): _finish_buy.call_deferred("cancelled"))
	_s.connect("purchase_failed", func(m): _buy_failed.call_deferred(str(m)))
	_s.connect("failed_to_begin_flow", func(m): _buy_failed.call_deferred(str(m)))
	_s.connect("consume_succeed", func(): _consumed.call_deferred(""))
	_s.connect("consume_failed", func(m): _consumed.call_deferred(str(m)))
	_s.connect("purchased_query_succeed", func(items): _on_owned.call_deferred(items))
	_s.connect("purchased_query_failed", func(m): print("POOLAKEY owned query failed: ", m))
	_s.connect("get_sku_details_succeed", func(items): _on_prices.call_deferred(items))
	_s.connect("get_sku_details_failed", func(m): print("POOLAKEY price query failed: ", m))
	_connect()


func _connect() -> void:
	if _s == null or connected:
		return
	_last_connect_ms = Time.get_ticks_msec()
	_s.connect_to_cafebazaar(rsa)


func _skus() -> PackedStringArray:
	var out := PackedStringArray([Game.FULL_SKU])
	for k in Game.TICKET_PACKS:
		out.append(str(k))
	return out


func _on_connected() -> void:
	connected = true
	_s.get_purchased_products()
	_s.get_in_app_sku_details(_skus())
	_next_consume()   # a consume asked for while Bazaar was not connected


func _on_disconnected(msg: String) -> void:
	connected = false
	print("POOLAKEY not connected: ", msg)


## What Bazaar says this account owns: the full version comes back (Game.restore_purchases); a ticket pack that
## was paid but never given (the game was closed in the middle) gives its tickets now; a pack whose tickets were
## already given is just consumed.
func _on_owned(items) -> void:
	owned = []
	tokens = {}
	if items is Dictionary:
		for v in items.values():
			if v is Dictionary and str(v.get("product_id", "")) != "":
				var sku := str(v.product_id)
				if not sku in owned:
					owned.append(sku)
				tokens[sku] = str(v.get("purchase_token", ""))
	Game.restore_purchases()
	var granted := _granted()
	for sku in owned.duplicate():
		if Game.TICKET_PACKS.has(sku):
			if granted.has_section_key("granted", _key(str(tokens[sku]))):
				consume(sku, func(_r): pass)
			elif Game.has_method("recover_pack"):
				Game.recover_pack(sku)


func _on_prices(items) -> void:
	if items is Dictionary:
		for v in items.values():
			if v is Dictionary and str(v.get("sku", "")) != "":
				prices[str(v.sku)] = str(v.get("price", ""))


func purchase(sku: String, done: Callable) -> void:
	if _s == null:
		done.call("unavailable")
		return
	if not connected:
		if Time.get_ticks_msec() - _last_connect_ms > RECONNECT_GAP_MS:
			_connect()
		done.call("unavailable")
		return
	if sku in owned:
		done.call("owned")
		return
	if _buy_done != null:
		if Time.get_ticks_msec() - _buy_ms < BUY_STALE_MS:
			done.call("unavailable")
			return
		_finish_buy("unavailable")
	_buy_sku = sku
	_buy_done = done
	_buy_ms = Time.get_ticks_msec()
	_s.purchase_product(sku, "", "")


func _on_bought(info) -> void:
	var sku := _buy_sku
	if info is Dictionary and str(info.get("product_id", "")) != "":
		sku = str(info.product_id)
	if sku == "":
		return
	if not sku in owned:
		owned.append(sku)
	if info is Dictionary:
		tokens[sku] = str(info.get("purchase_token", ""))
	_finish_buy("")


func _buy_failed(msg: String) -> void:
	print("POOLAKEY purchase failed: ", msg)
	_finish_buy("unavailable")


func _finish_buy(r: String) -> void:
	if _buy_done == null:
		return
	var d: Callable = _buy_done
	_buy_done = null
	_buy_sku = ""
	d.call(r)


## Marks a bought ticket pack as used on Bazaar so it can be bought again. done.call(""|"not_owned"|error).
func consume(sku: String, done: Callable) -> void:
	if _s == null or not tokens.has(sku) or str(tokens[sku]) == "":
		done.call("not_owned")
		return
	var token := str(tokens[sku])
	_mark_granted(token, sku)   # Game gave the tickets before calling consume
	_consume_queue.append([sku, token, done])
	_next_consume()


func _next_consume() -> void:
	if _consuming or _consume_queue.is_empty() or not connected:
		return
	_consuming = true
	_s.consume_product(str(_consume_queue[0][1]))


func _consumed(err: String) -> void:
	if _consume_queue.is_empty():
		_consuming = false
		return
	var job: Array = _consume_queue.pop_front()
	_consuming = false
	if err == "":
		owned.erase(job[0])
		tokens.erase(job[0])
		var g := _granted()
		if g.has_section_key("granted", _key(str(job[1]))):
			g.erase_section_key("granted", _key(str(job[1])))
			g.save(GRANTED_PATH)
	else:
		print("POOLAKEY consume failed: ", err)
	var cb: Callable = job[2]
	cb.call(err)
	_next_consume()


## Tokens are stored hashed (a ConfigFile key must be a plain word).
func _key(token: String) -> String:
	return "t" + token.sha256_text().substr(0, 40)


func _granted() -> ConfigFile:
	var g := ConfigFile.new()
	g.load(GRANTED_PATH)
	return g


func _mark_granted(token: String, sku: String) -> void:
	var g := _granted()
	g.set_value("granted", _key(token), sku)
	g.save(GRANTED_PATH)


func owned_skus() -> Array:
	return owned.duplicate()


## Bazaar's own price text for the SKU ("" until Bazaar answered; the shop then shows "—").
func price_of(sku: String) -> String:
	return str(prices.get(sku, ""))
