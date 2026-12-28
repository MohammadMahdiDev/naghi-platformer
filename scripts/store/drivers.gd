extends RefCounted
## v1.1: picks the store and ad drivers. The real drivers are Cafe Bazaar Poolakey (scripts/store/poolakey_store.gd,
## plugin addons/poolakey, singleton "GodotPoolakey") and Adivery (scripts/store/adivery_ads.gd, plugin
## addons/adivery, singleton "GodotAdivery"). A real driver is used only when the owner filled store_config.cfg
## AND the plugin singleton is present (gradle-built Android APK). Anything else (empty value, desktop, headless
## smoke test, plain template) keeps the fake drivers exactly as in 1.0 (release build: "unavailable").

const CONFIG_PATH := "res://store_config.cfg"
const POOLAKEY_SINGLETON := "GodotPoolakey"
const ADIVERY_SINGLETON := "GodotAdivery"


## Reads the owner's config; missing file or keys -> empty strings.
static func read_config(path: String = CONFIG_PATH) -> Dictionary:
	var c := ConfigFile.new()
	var ok := c.load(path) == OK
	var out := {}
	for k in [["rsa", "bazaar", "rsa_public_key"], ["ad_app", "adivery", "app_id"],
			["ad_rewarded", "adivery", "rewarded_placement_id"], ["ad_interstitial", "adivery", "interstitial_placement_id"],
			["ad_app_open", "adivery", "app_open_placement_id"], ["ad_banner", "adivery", "banner_placement_id"]]:
		out[k[0]] = str(c.get_value(k[1], k[2], "")).strip_edges() if ok else ""
	return out


## Why the real store driver is (not) used: "empty_config", "no_plugin" or "ready".
static func store_state(cfg: Dictionary, has_plugin := Engine.has_singleton(POOLAKEY_SINGLETON)) -> String:
	if str(cfg.get("rsa", "")) == "":
		return "empty_config"
	if not has_plugin:
		return "no_plugin"
	return "ready"


## The ads need the App ID and the rewarded placement; interstitial / app-open / banner are each optional
## (an empty placement just turns that ad type off).
static func ads_state(cfg: Dictionary, has_plugin := Engine.has_singleton(ADIVERY_SINGLETON)) -> String:
	if str(cfg.get("ad_app", "")) == "" or str(cfg.get("ad_rewarded", "")) == "":
		return "empty_config"
	if not has_plugin:
		return "no_plugin"
	return "ready"


static func make_store(cfg: Dictionary):
	var st := store_state(cfg)
	if st == "ready":
		return preload("res://scripts/store/poolakey_store.gd").new(str(cfg.rsa))
	if st != "empty_config":
		push_warning("store config filled but Poolakey plugin missing (%s); fake store kept" % st)
	return preload("res://scripts/store/fake_store.gd").new()


static func make_ads(cfg: Dictionary):
	var st := ads_state(cfg)
	if st == "ready":
		return preload("res://scripts/store/adivery_ads.gd").new(cfg)
	if st != "empty_config":
		push_warning("ad config filled but Adivery plugin missing (%s); fake ads kept" % st)
	return preload("res://scripts/store/fake_ads.gd").new()
