extends RefCounted
## v1.1: the REAL ad driver: Adivery through the vendored plugin addons/adivery (DexterFstone/godot-adivery,
## MIT; Android singleton "GodotAdivery"). drivers.gd creates it only when store_config.cfg has the App ID and the
## rewarded placement AND the singleton exists, so desktop / headless / plain builds never reach this file.
## Same interface as fake_ads.gd: show_rewarded(done), show_interstitial(done), set_banner_visible(on),
## set_app_open_enabled(on). Results: "" (watched to the end / shown), "skipped" (closed before the reward),
## "unavailable" (no ad loaded, no placement, or the SDK never showed it).
## Plugin signals may arrive from the Android UI thread, so every handler only hands over with call_deferred.

const SINGLETON := "GodotAdivery"
const SHOW_TIMEOUT_S := 12.0      # an ad that was asked for but never reported "shown" counts as unavailable
const RELOAD_GAP_S := 60.0        # re-request a failed placement at most once a minute
const BANNER_SIZE := 1            # BannerSize.BANNER = 320 x 50 dp

var app_id := ""
var rewarded_id := ""
var interstitial_id := ""
var app_open_id := ""
var banner_id := ""
var banner_on := false
var app_open_on := false

var _s: Object = null
var _rewarded_done = null          # Callable while a rewarded ad is open
var _rewarded_seq := 0
var _rewarded_shown := false
var _inter_done = null
var _inter_seq := 0
var _inter_shown := false
var _banner_made := false
var _last_reload := {}            # placement -> msec of the last re-request


func _init(cfg: Dictionary) -> void:
	app_id = str(cfg.get("ad_app", ""))
	rewarded_id = str(cfg.get("ad_rewarded", ""))
	interstitial_id = str(cfg.get("ad_interstitial", ""))
	app_open_id = str(cfg.get("ad_app_open", ""))
	banner_id = str(cfg.get("ad_banner", ""))
	if app_id == "" or not Engine.has_singleton(SINGLETON):
		return
	_s = Engine.get_singleton(SINGLETON)
	_s.configure(app_id)
	_s.connect("rewarded_ad_shown", func(_p): _on_rewarded_shown.call_deferred())
	_s.connect("rewarded_ad_closed", func(_p, rewarded): _on_rewarded_closed.call_deferred(bool(rewarded)))
	_s.connect("interstitial_ad_shown", func(_p): _on_inter_shown.call_deferred())
	_s.connect("interstitial_ad_closed", func(_p): _on_inter_closed.call_deferred())
	_s.connect("banner_ad_error", func(_p, reason): print("ADIVERY banner error: ", reason))
	# each prepare_* call adds one listener in the plugin, so every placement is prepared once here; Adivery
	# loads the next ad of a placement by itself after one is shown.
	if rewarded_id != "":
		_s.request_rewarded_ad(rewarded_id)
	if interstitial_id != "":
		_s.prepare_interstitial_ad(interstitial_id)
	if app_open_id != "":
		_s.prepare_app_open_ad(app_open_id)
		_s.set_i_placement_id(app_open_id)
		_s.set_show_on_resume(false)   # Game turns it on (not first session, not full version)


func _loaded(pid: String) -> bool:
	return _s != null and pid != "" and bool(_s.is_loaded(pid))


## Nothing loaded (no network when the game started): ask again, at most once a minute per placement.
func _reload(pid: String, kind: String) -> void:
	if _s == null or pid == "":
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_reload.get(pid, -100000000)) < int(RELOAD_GAP_S * 1000.0):
		return
	_last_reload[pid] = now
	if kind == "rewarded":
		_s.request_rewarded_ad(pid)
	else:
		_s.prepare_interstitial_ad(pid)


func _timer(sec: float) -> Signal:
	return (Engine.get_main_loop() as SceneTree).create_timer(sec, true).timeout


## Rewarded ad; the reward is given only when Adivery reports is_rewarded on close.
func show_rewarded(done: Callable) -> void:
	if _rewarded_done != null:
		done.call("unavailable")
		return
	if not _loaded(rewarded_id):
		_reload(rewarded_id, "rewarded")
		done.call("unavailable")
		return
	_rewarded_done = done
	_rewarded_seq += 1
	_rewarded_shown = false
	var seq := _rewarded_seq
	_mute_app_open()
	_s.show_ad(rewarded_id)
	await _timer(SHOW_TIMEOUT_S)
	if seq == _rewarded_seq and _rewarded_done != null and not _rewarded_shown:
		_finish_rewarded("unavailable")


func _on_rewarded_shown() -> void:
	_rewarded_shown = true


func _on_rewarded_closed(rewarded: bool) -> void:
	_finish_rewarded("" if rewarded else "skipped")


func _finish_rewarded(r: String) -> void:
	if _rewarded_done == null:
		return   # a second listener in the plugin, or the timeout already answered
	var d: Callable = _rewarded_done
	_rewarded_done = null
	_rewarded_seq += 1
	_unmute_app_open()
	d.call(r)


## Interstitial (Game.interstitial_due() decides when). done.call(result) when it is closed or unavailable.
func show_interstitial(done: Callable) -> void:
	if _inter_done != null or not _loaded(interstitial_id):
		_reload(interstitial_id, "interstitial")
		done.call("unavailable")
		return
	_inter_done = done
	_inter_seq += 1
	_inter_shown = false
	var seq := _inter_seq
	_mute_app_open()
	_s.show_ad(interstitial_id)
	await _timer(SHOW_TIMEOUT_S)
	if seq == _inter_seq and _inter_done != null and not _inter_shown:
		_finish_inter("unavailable")


func _on_inter_shown() -> void:
	_inter_shown = true


func _on_inter_closed() -> void:
	_finish_inter("")


func _finish_inter(r: String) -> void:
	if _inter_done == null:
		return
	var d: Callable = _inter_done
	_inter_done = null
	_inter_seq += 1
	_unmute_app_open()
	d.call(r)


## A full-screen ad sends the game to the background for longer than 5 s; without this the plugin would show
## an app-open ad right after it. Off while the ad is open, back on 3 s after the game is running again.
var _mute := 0
func _mute_app_open() -> void:
	_mute += 1
	if _s != null and app_open_id != "":
		_s.set_show_on_resume(false)


func _unmute_app_open() -> void:
	await _timer(3.0)
	_mute = maxi(0, _mute - 1)
	if _s != null and app_open_id != "":
		_s.set_show_on_resume(app_open_on and _mute == 0)


## App-open ad: the plugin shows it when the game comes back after more than 5 s in the background.
func set_app_open_enabled(on: bool) -> void:
	app_open_on = on and app_open_id != ""
	if _s != null and app_open_id != "":
		_s.set_show_on_resume(app_open_on and _mute == 0)


## Banner (320 x 50 dp, bottom centre). Made on first use, then only shown / hidden.
func set_banner_visible(on: bool) -> void:
	banner_on = on and banner_id != ""
	if _s == null or banner_id == "":
		return
	if banner_on and not _banner_made:
		_banner_made = true
		_s.prepare_banner_ad(banner_id, true)
		_s.set_banner_size(banner_id, BANNER_SIZE)
		_place_banner()
		_s.load_banner_ad(banner_id)
	if _banner_made:
		_s.set_banner_visibility(banner_id, banner_on)


## Banner height in window pixels (Game.banner_reserve turns it into viewport units).
func banner_height_px() -> float:
	return 50.0 * maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)


## Window pixels: centred at the bottom edge (over the hint ribbon of the menu, clear of every button).
func _place_banner() -> void:
	var dens := maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
	var win := Vector2(DisplayServer.window_get_size())
	var bw := 320.0 * dens
	var bh := 50.0 * dens
	_s.set_banner_position(banner_id, maxf(0.0, (win.x - bw) * 0.5), maxf(0.0, win.y - bh))
