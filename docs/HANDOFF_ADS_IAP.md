# HANDOFF — تبلیغات ادیوری + پرداخت پولکی (شاخهٔ `ads-iap`) — نسخهٔ 1.1.0 / versionCode 20

> این فایل با هر پوش به‌روز می‌شود. هیچ عاملی بازی را روی گوشی واقعی تست نکرده است.
> Updated with every push. No agent has tested anything on a real phone.

**آخرین به‌روزرسانی / Last update:** 2026-12-28 (Asia/Tehran)

## وضعیت CI / CI status
| Run | Commit (ads-iap) | What | Result |
|-----|------------------|------|--------|
| 169 | `9029501` | first full run (gradle export, RSA filled, App ID empty) | ✅ success. Smoke OK, gradle export OK, both plugins in the manifest (`plugin.v2.GodotAdivery`, `plugin.v2.GodotPoolakey`), versionCode 20 / 1.1.0, minSdk 24, permissions INTERNET, ACCESS_NETWORK_STATE, VIBRATE, PAY_THROUGH_BAZAAR, AD_ID. **But APK too big:** release 148,982,319 B, debug 161,899,645 B (native libs stored uncompressed by the gradle template: 125 MB). |
| 170 | `c275780` | App ID filled + handoff | cancelled (superseded by the size fix) |
| 171 | `b4d1f1d` | `gradle_build/compress_native_libraries=true` | superseded by 173 (same fix included) |
| 172 | `1eb1091` | no app-open ad right after a full-screen ad or the payment screen | cancelled (superseded by 173) |
| 173 | `f59720d` | Poolakey: a consume asked while disconnected runs after reconnect | ✅ success (run id 52253787871). Smoke OK. Artifacts: `naghi-1.1.0-release-apk` (zip 62,800,315 B; APK `naghi-1.1.0-release.apk` 63,264,491 B), `naghi-1.1.0-debug-apk` (zip 70,478,456 B; APK `naghi-1.1.0-debug.apk` 71,135,721 B), `screenshots`. Size fix confirmed: release is below 1.0.0 (64,845,877 B). Not tested on a phone. |
| 174 | (this push) | Owner test on a phone (1.1.0 release from run 173): Bazaar purchases OK, banner shows; **tapping "watch an ad" (rewarded) closes the app**. Cause (most likely, no logcat): the prebuilt AAR calls `Adivery.showAd` on Godot's render thread (no Looper). Fix: `plugin_src/godotadivery` (upstream source) with `show_ad`, `request_rewarded_ad`, `prepare_interstitial_ad` on the UI thread + try/catch; new CI step "Build Adivery plugin AAR" rebuilds both AARs before export (commit `068228d`) | ✅ success (run id 52271788776). AAR step built debug 16,645 B / release 16,026 B; release `classes.dex` contains the new `show_ad failed` log string. Artifacts: `naghi-1.1.0-release-apk` (zip 62,801,280 B; APK 63,265,039 B), `naghi-1.1.0-debug-apk` (zip 70,478,933 B), `screenshots`. Owner tested this release APK on a phone (2026-12-28 15:28 +0330): everything works, including rewarded and interstitial ads. |

Check: `GET https://api.github.com/repos/MohammadMahdiDev/naghi-platformer/actions/runs?branch=ads-iap`

## انجام‌شده / Done
1. **Vendored plugins** (MIT, licences kept): `addons/adivery` = DexterFstone/godot-adivery release v4.2.2.dev1 (only change: gradle dependency `com.adivery:sdk:4.9.0`, matching the bundled AAR); `addons/poolakey` = DexterFstone/godot-poolakey release v4.2.3 (v4.5 needs Godot 4.5). Both enabled in `project.godot` `[editor_plugins]`. See `VENDORED.md` in each folder.
2. **Drivers:** `scripts/store/adivery_ads.gd` (rewarded, interstitial, app-open on resume, banner) and `scripts/store/poolakey_store.gd` (purchase / consume / owned_skus / price_of from Bazaar SkuDetails, restore of full_version, recovery of a paid-but-not-granted pack via `Game.recover_pack`). `scripts/store/drivers.gd` uses them only when the config value is filled AND the plugin singleton exists; otherwise the fake drivers (headless smoke = fake).
3. **Rules in `scripts/game.gd`:** app-open is muted while a full-screen ad or Bazaar's payment screen is open and comes back 3 s after the game runs again (`Game._hold_app_open`, `adivery_ads._mute_app_open`). `INTERSTITIAL_ENABLED = true` with all old rules; rewarded only on `is_rewarded`; caps 2/8 unchanged; app-open never in the first session or for full_version owners; banner only on main menu + level select (hidden under shop/about/daily/settings/comic and during gameplay; never for full_version owners or screenshots). `Game.banner_reserve()` keeps level-select dots above the real banner.
4. **Config `store_config.cfg`:** Bazaar RSA key, Adivery App ID `535c7add-d78d-4192-96c0-cc218ff6339c`, placements rewarded / interstitial / app-open / banner. Bazaar products (owner): `full_version`, `tickets_5`, `tickets_15`.
5. **Export:** `export_presets.cfg` gradle build, `min_sdk="24"` (Adivery AAR needs 24), INTERNET + ACCESS_NETWORK_STATE, 1.1.0 / 20, same package and signing. CI installs platform 34, build-tools 34.0.0, NDK 23.2.8568313 and unzips `android_source.zip` into `android/build` (+ `android/.build_version` = `4.3.stable`). Branch `ads-iap` is in the push trigger. Artifacts: `naghi-1.1.0-debug-apk`, `naghi-1.1.0-release-apk`, `screenshots`.
6. **Tests:** `--smoke --only=99` prints `DRIVER CONFIG CHECKS OK` and `AD RULE CHECKS OK` locally (Godot 4.3 arm64, headless).
7. **Docs:** `docs/PAYMENT_ACTIVATION_FA.md` (owner guide), README, `docs/HANDOFF_NAGHI.md` items 38–41.

## مانده / Left
0. Done: run 174 green and owner phone test passed (2026-12-28). Before publishing: turn off Adivery test mode for the app and all 4 placements.
1. Confirm run 171 is green and the APK size is back near 1.0.0 (64,845,877 B release); classes.dex grows ~2.6 MB (Adivery SDK + Kotlin + OkHttp + Sentry, Poolakey).
2. If the gradle export fails: read the "Export Android debug APK" log, fix (max ~4 attempts per failure).
3. Owner: switch off test mode for the app and all 4 placements in the Adivery panel before release; test purchase + ads on a real phone (agents never did).

## گام بعدی دقیق / Exact next steps
1. Wait for the newest run on `ads-iap`; if green, download artifact sizes via `GET /actions/runs/{id}/artifacts`.
2. If red: `GET /actions/jobs/{job_id}/logs`, fix, push to `ads-iap` (git-data API, see `tools/push_api.py` pattern; set REPO to `MohammadMahdiDev/naghi-platformer` and the branch to `ads-iap`), update this file.
3. Never touch `main`, never force-push, never change the release signing secrets.

## Known risks (untested on a phone)
- The vendored Adivery Java calls the SDK (prepare/show/banner creation and position) from Godot's thread, like upstream does; the banner is the riskiest part.
- Plugin signals may come from the UI thread; the GDScript drivers only hand over with `call_deferred`.
- minSdk raised 21 → 24 (Android 7.0+).

---

## Continuation prompt (فارسی)
تو روی بازی اندرویدی گودو 4.3 «معمولیِ دونده» در مخزن `MohammadMahdiDev/naghi-platformer`، شاخهٔ `ads-iap` کار می‌کنی (هرگز به `main` دست نزن، force-push نکن، رازهای امضای ریلیز را تغییر نده). فقط از GitHub REST API کار کن و پوش را با git-data API (blob/tree/commit/ref) انجام بده. پیام کامیت فارسی. اول `docs/HANDOFF_ADS_IAP.md`، `docs/PAYMENT_ACTIVATION_FA.md` و `docs/HANDOFF_NAGHI.md` را بخوان. هدف: APK دیباگ و ریلیز 1.1.0 / versionCode 20 با ادیوری (جایزه‌ای، میان‌صفحه‌ای، بازشدن برنامه، بنر منو) و پولکی بازار، با CI سبز (`.github/workflows/build.yml`). همهٔ مقدارهای پیکربندی در `store_config.cfg` پر است. آخرین اجرای CI شاخه را بررسی کن؛ اگر شکست خورد لاگ را بخوان و رفع کن (حداکثر حدود ۴ تلاش برای هر خطا)، تست هدلس `godot --headless --path . -- --smoke` باید سبز بماند (در هدلس افزونه نیست و درایور فیک استفاده می‌شود). بعد از هر پوش این فایل را به‌روز کن. هرگز ادعای تست روی گوشی نکن. در پایان: SHA کامیت‌ها، شمارهٔ اجرای CI و نتیجه، نام آرتیفکت‌ها و حجم APKها را گزارش کن.

## Continuation prompt (English)
You are continuing work on the Godot 4.3 Android game «معمولیِ دونده» in `MohammadMahdiDev/naghi-platformer`, branch `ads-iap` (never touch `main`, never force-push, never change the release signing secrets). Work only through the GitHub REST API; push with the git-data API (blobs/trees/commits/refs). Commit messages in Persian. First read `docs/HANDOFF_ADS_IAP.md`, `docs/PAYMENT_ACTIVATION_FA.md` and `docs/HANDOFF_NAGHI.md`. Goal: debug + release APK 1.1.0 / versionCode 20 with Adivery (rewarded, interstitial, app-open, menu banner) and Cafe Bazaar Poolakey, with CI green (`.github/workflows/build.yml`, gradle export). All config values in `store_config.cfg` are filled. Check the latest CI run on the branch; if it failed, read the job log and fix it (max ~4 attempts per failure); the headless smoke test `godot --headless --path . -- --smoke` must stay green (headless has no plugins, so the fake drivers are used). Update this file with every push. Never claim phone testing. At the end report commit SHAs, CI run number and conclusion, artifact names and APK sizes.
