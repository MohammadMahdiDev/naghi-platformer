# Vendored: godot-poolakey

- Source: https://github.com/DexterFstone/godot-poolakey (MIT, see LICENSE in this folder), release `v4.2.3`
  (asset `poolakey.zip`, 2024-12-22; commit 8f36d2b). Godot 4.2+, v2 Android plugin, singleton `GodotPoolakey`,
  wraps `com.github.cafebazaar.Poolakey:poolakey:2.2.0` from jitpack.io, minSdk 21.
- Not the newer `v4.5` release: that one is built for Godot 4.5 (`godot.runOnHostThread`, `@abstract` in GDScript)
  and does not run on Godot 4.3.
- Unchanged. The game does not use the addon's `Poolakey` node; `scripts/store/poolakey_store.gd` talks to the
  `GodotPoolakey` singleton directly.
