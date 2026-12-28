# Vendored: godot-adivery

- Source: https://github.com/DexterFstone/godot-adivery (MIT, see LICENSE in this folder), release
  `v4.2.2.dev1` (asset `adivery.zip`, identical to `main` commit 4e74c4d, 2026-08-14). Godot 4.2+, v2 Android plugin,
  singleton `GodotAdivery`, needs a gradle build.
- One change: `plugin.gd` asks gradle for `com.adivery:sdk:4.9.0` instead of `4.6.0`, because the bundled AARs were
  compiled against Adivery SDK 4.9.0 (`source/godotadivery/app/build.gradle.kts` upstream).
- The bundled AAR manifest has minSdk 24, so the export preset sets `gradle_build/min_sdk="24"` (Android 7.0+).
- The game does not use the addon's `Adivery` node; `scripts/store/adivery_ads.gd` talks to the `GodotAdivery`
  singleton directly (the node's banner wrapper calls a `set_visibility` method the Java side does not have).
