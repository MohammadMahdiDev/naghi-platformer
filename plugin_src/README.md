# plugin_src

`godotadivery/` is the source of DexterFstone/godot-adivery (MIT, `main` 4e74c4d = release v4.2.2.dev1,
`source/godotadivery`), vendored so CI can rebuild `addons/adivery/bin/GodotAdivery-{debug,release}.aar`.

Change (naghi, v1.1.0): `show_ad`, `request_rewarded_ad` and `prepare_interstitial_ad` run the Adivery call on the
Android UI thread inside try/catch. Godot calls plugin methods on its render thread, which has no Looper; the
prebuilt AAR called `Adivery.showAd` there and the app closed when "watch an ad" was tapped (reported on a phone,
2026-12-28; banner and Bazaar were fine).

CI step "Build Adivery plugin AAR" runs `./gradlew :app:assembleDebug :app:assembleRelease` here and copies the
two AARs over `addons/adivery/bin/` before the export. `.gdignore` keeps Godot from importing this folder.
