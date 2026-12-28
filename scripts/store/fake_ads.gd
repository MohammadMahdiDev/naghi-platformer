extends RefCounted
## Phase B: FAKE rewarded-ad driver (stand-in for the ad SDK; no SDK, no App/Zone ID, no network).
## Debug build: the "ad" is watched to the end at once. Release build: "unavailable", so no free
## reward can leak into a store build before the real driver exists.

## Calls done.call(result) with result "" (watched to the end), "unavailable" or "skipped".
func show_rewarded(done: Callable) -> void:
	if not OS.is_debug_build():
		done.call("unavailable")
		return
	print("FAKE AD watched")
	done.call("")


## v0.13: an interstitial (full-screen ad between levels). Fake: nothing shown; done.call(result).
## Only ever called when Game.interstitial_due() says so (INTERSTITIAL_ENABLED is false for now).
func show_interstitial(done: Callable) -> void:
	if not OS.is_debug_build():
		done.call("unavailable")
		return
	print("FAKE INTERSTITIAL shown")
	done.call("")


## v1.1: the banner (main menu + level select only; Game decides). Fake: nothing is drawn, the state is kept
## so the smoke test can check the rules.
var banner_on := false
func set_banner_visible(on: bool) -> void:
	banner_on = on


## v1.1: the app-open ad on resume (Game turns it off for full-version owners and in the first session).
var app_open_on := false
func set_app_open_enabled(on: bool) -> void:
	app_open_on = on
