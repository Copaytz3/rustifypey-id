# Rustify Mobile (Android + iOS) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add Android and iOS mobile apps to the Rustify workspace via a shared C-ABI Rust FFI bridge (`crates/rustify-ffi`) and a single Flutter mobile app (`mobile/`), while leaving the native Rust Desktop app (`crates/rustify`) completely intact.

**Architecture:** `rustify-core` gains an optional runtime `data_dir` override and mobile `rustls` TLS support without altering desktop behavior. A new `crates/rustify-ffi` crate (`cdylib` + `staticlib` + `rlib`) wraps `rustify-core`, `rustify-player`, and `rustify-audio` behind panic-safe `extern "C"` JSON endpoints. A new `mobile/` Flutter app binds `librustify_ffi` via `dart:ffi`, renders Home/Search/Library/Detail/Now Playing/Lyrics/EQ/Settings across Android & iOS, bridges lockscreen/background playback via `audio_service`, and ships cross-build scripts + GitHub Actions CI for Android APK & iOS IPA.

**Tech Stack:** Rust 2021 (Cargo workspace), `tokio`, `serde`/`serde_json`, `reqwest` (`rustls-tls` on mobile), `cpal`, Flutter/Dart (`dart:ffi`, `audio_service`, `path_provider`, `url_launcher`), Android NDK, Xcode / GitHub Actions (`ubuntu-latest` + `macos-latest`).

**Spec:** [docs/superpowers/specs/2026-12-28-mobile-android-ios-design.md](../../docs/superpowers/specs/2026-12-28-mobile-android-ios-design.md)

## Global Constraints

- **Desktop untouched:** Do NOT modify `crates/rustify` or `vendor/rust-glass`; `cargo test --workspace` must pass with zero regressions.
- **No Spotify protocol duplication in Dart:** All Spotify OAuth, API, PlayPlay decryption, caching, decoding, and DSP stay in Rust (`rustify-core`, `rustify-player`, `rustify-audio`).
- **Mobile TLS:** Mobile targets (`android`, `ios`) must use `rustls-tls` (no OpenSSL cross-compilation).
- **FFI panic safety:** Every `extern "C"` function in `crates/rustify-ffi` must catch panics (`std::panic::catch_unwind`) and return structured JSON `{"ok": false, "error": "..."}`.
- **Token storage (v1):** Stored in OS private app sandbox via `set_data_dir()` with `android:allowBackup="false"` in `AndroidManifest.xml`.
- **App identity:** Name `Rustify`, application/bundle ID `io.github.davidonchik.rustify`.

## Review Focus

1. **Null or invalid UTF-8 pointers passed across FFI:** Passing a null `*const c_char` or malformed UTF-8 into `rustify_init`, `rustify_poll_login`, or `rustify_command` must never UB/crash — must return `{"ok": false, "error": "..."}` (tested in Task 2).
2. **Calling playback/catalog commands before login or before `rustify_init`:** Must return a clean `{"ok": false, "error": "not initialized" | "not logged in"}` JSON error instead of panicking on `None` (tested in Task 2 & Task 3).
3. **Calling `rustify_free_string(null)`:** Must be a safe no-op (tested in Task 2).
4. **Re-initializing or calling `set_data_dir` with an empty path:** Empty path must be rejected/ignored so `data_dir()` never resolves to `/` or relative junk (tested in Task 1).
5. **Flutter UI resilience when FFI returns an error or empty catalog/lyrics:** Screens must show friendly empty/error states with a retry action rather than throwing unhandled Dart exceptions (tested in Task 5 & Task 6).

---

## File Structure Map

- **Modify:** `Cargo.toml` — add `"crates/rustify-ffi"` to workspace members.
- **Modify:** `crates/rustify-core/Cargo.toml` — enable `reqwest` `rustls-tls` for `target_os = "android"` and `target_os = "ios"`.
- **Modify:** `crates/rustify-core/src/user_data.rs` — add `set_data_dir(PathBuf)` override checked first in `data_dir()`.
- **Create:** `crates/rustify-ffi/Cargo.toml` — `cdylib`, `staticlib`, `rlib` crate depending on `rustify-core`, `rustify-player`, `rustify-audio`, `tokio`, `serde`, `serde_json`.
- **Create:** `crates/rustify-ffi/src/lib.rs` — `extern "C"` entry points (`rustify_init`, `rustify_start_login`, `rustify_poll_login`, `rustify_logout`, `rustify_auth_status`, `rustify_command`, `rustify_get_player_state`, `rustify_free_string`), panic guard, C string helpers.
- **Create:** `crates/rustify-ffi/src/runtime.rs` — `AppRuntime` singleton, Tokio runtime, session/player lifecycle, `PlayerState` JSON DTO.
- **Create:** `crates/rustify-ffi/src/commands.rs` — `Command` enum + handlers for Catalog, Playback, Queue, Lyrics, 6-band EQ, and Settings/Cache.
- **Create:** `mobile/` — Flutter app (`pubspec.yaml`, `lib/ffi/`, `lib/models/`, `lib/state/`, `lib/theme/`, `lib/screens/`, `lib/widgets/`, `lib/audio/`, `test/`).
- **Modify:** `mobile/android/app/src/main/AndroidManifest.xml` & `mobile/ios/Runner/Info.plist` — permissions, `allowBackup="false"`, background audio modes, `AudioService`.
- **Create:** `scripts/build-android-ffi.sh`, `scripts/build-ios-ffi.sh`, `.github/workflows/mobile.yml`.

---

### Task 1: Core Mobile Adaptations (`rustify-core` `set_data_dir` + Mobile TLS)

**Files:**
- Modify: `crates/rustify-core/src/user_data.rs:19-56`
- Modify: `crates/rustify-core/Cargo.toml:11-36`

**Interfaces:**
- Produces: `rustify_core::user_data::set_data_dir(path: PathBuf) -> Result<(), &'static str>`

- [ ] **Step 1: Write failing unit tests in `crates/rustify-core/src/user_data.rs`**

Add a `#[cfg(test)]` test covering:
- `set_data_dir(PathBuf::from(""))` returns `Err("data_dir path cannot be empty")`.
- `set_data_dir(temp_path)` causes `data_dir()` to return `temp_path`.

- [ ] **Step 2: Run test to verify it fails**

Run: `cargo test -p rustify-core user_data::tests`
Expected: FAIL (`set_data_dir` not found).

- [ ] **Step 3: Implement `set_data_dir` in `crates/rustify-core/src/user_data.rs` and mobile TLS in `crates/rustify-core/Cargo.toml`**

In `crates/rustify-core/src/user_data.rs`:
- Add `static DATA_DIR_OVERRIDE: RwLock<Option<PathBuf>> = RwLock::new(None);`
- Add `pub fn set_data_dir(path: PathBuf) -> Result<(), &'static str>` rejecting empty paths and storing the override.
- Check `DATA_DIR_OVERRIDE` at the top of `data_dir()`; fall through to existing platform logic when `None`.

In `crates/rustify-core/Cargo.toml`:
- Add `[target.'cfg(any(target_os = "android", target_os = "ios"))'.dependencies]` with `reqwest = { version = "0.12", default-features = false, features = ["json", "socks", "rustls-tls", "http2", "charset"] }`.

- [ ] **Step 4: Run tests to verify `rustify-core` passes and Desktop is unbroken**

Run: `cargo test -p rustify-core user_data::tests && cargo check -p rustify`
Expected: PASS and clean compile.

- [ ] **Step 5: Commit**

```bash
git add crates/rustify-core/src/user_data.rs crates/rustify-core/Cargo.toml
git commit -m "feat(core): add runtime data_dir override and mobile rustls TLS"
```

---

### Task 2: `crates/rustify-ffi` Foundation (Runtime, Lifecycle, Auth, State Snapshot)

**Files:**
- Modify: `Cargo.toml` (add `"crates/rustify-ffi"` to workspace members)
- Create: `crates/rustify-ffi/Cargo.toml`
- Create: `crates/rustify-ffi/src/runtime.rs`
- Create: `crates/rustify-ffi/src/lib.rs`

**Interfaces:**
- Consumes: `rustify_core::user_data::set_data_dir`, `rustify_core::login::*`, `rustify_core::{AuthSession, ApiClient}`, `rustify_player::{Player, PlayerState}`
- Produces:
  - `pub extern "C" fn rustify_init(data_dir: *const c_char) -> *mut c_char`
  - `pub extern "C" fn rustify_start_login() -> *mut c_char`
  - `pub extern "C" fn rustify_poll_login(device_code_json: *const c_char) -> *mut c_char`
  - `pub extern "C" fn rustify_logout() -> *mut c_char`
  - `pub extern "C" fn rustify_auth_status() -> *mut c_char`
  - `pub extern "C" fn rustify_get_player_state() -> *mut c_char`
  - `pub extern "C" fn rustify_free_string(ptr: *mut c_char)`
  - Internal `runtime::with_runtime` and `FfiResponse<T>` JSON envelope (`{"ok": bool, "data": ..., "error": ...}`).

- [ ] **Step 1: Create `crates/rustify-ffi/Cargo.toml` and register in root `Cargo.toml`**

Set `crate-type = ["cdylib", "staticlib", "rlib"]` and wire `rustify-core`, `rustify-player`, `rustify-audio`, `tokio`, `serde`, `serde_json`.

- [ ] **Step 2: Write failing tests in `crates/rustify-ffi/src/lib.rs`**

Tests asserting:
- `rustify_free_string(std::ptr::null_mut())` does not crash.
- `rustify_init(std::ptr::null())` returns `{"ok": false, ...}`.
- `rustify_init` with a valid temp directory returns `{"ok": true, "data": {"logged_in": false, ...}}`.
- `rustify_auth_status()` returns `{"ok": true, "data": {"logged_in": false, ...}}`.
- `rustify_get_player_state()` before login returns a valid default `PlayerStateDto` snapshot (`playing: false`).
- `rustify_poll_login(std::ptr::null())` returns `{"ok": false, ...}`.

- [ ] **Step 3: Run test to verify it fails**

Run: `cargo test -p rustify-ffi`
Expected: FAIL (unimplemented functions).

- [ ] **Step 4: Implement `crates/rustify-ffi/src/runtime.rs` and `crates/rustify-ffi/src/lib.rs`**

- `AppRuntime` holds `tokio::runtime::Runtime`, `Mutex<SessionState>` (`Option<AuthSession>`, `Option<ApiClient>`, `Option<Player>`).
- `ffi_guard` wraps every `extern "C"` entry point in `std::panic::catch_unwind` and serializes `Result<T, String>` into `CString::into_raw`.
- `rustify_init` sets `data_dir`, boots runtime, and tries `load_stored_session()` + `refresh_stored_session()` (if a stored session exists, spawns `Player`).

- [ ] **Step 5: Run tests to verify pass**

Run: `cargo test -p rustify-ffi`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add Cargo.toml crates/rustify-ffi
git commit -m "feat(ffi): add rustify-ffi crate with lifecycle, auth, and player state snapshot"
```

---

### Task 3: `crates/rustify-ffi` Command Dispatcher (Catalog, Playback, Lyrics, EQ, Cache)

**Files:**
- Create: `crates/rustify-ffi/src/commands.rs`
- Modify: `crates/rustify-ffi/src/lib.rs` (export `rustify_command`)

**Interfaces:**
- Consumes: `runtime::AppRuntime`, `rustify_core::{catalog, actions, lyrics, cache, spclient}`, `rustify_player::{PlayerCommand, RepeatMode}`
- Produces:
  - `pub extern "C" fn rustify_command(json_cmd: *const c_char) -> *mut c_char`
  - Tagged JSON `Command` variants: `get_home`, `search`, `get_library`, `get_liked_songs`, `get_playlist`, `get_album`, `get_artist`, `get_lyrics`, `toggle_like`, `play_context`, `toggle_play_pause`, `pause`, `resume`, `next`, `previous`, `seek`, `set_volume`, `set_shuffle`, `set_repeat`, `add_to_queue`, `set_eq`, `get_cache_stats`, `clear_audio_cache`, `set_audio_quality`.

- [ ] **Step 1: Write failing unit tests in `crates/rustify-ffi/src/commands.rs`**

Tests asserting:
- Invalid JSON passed to `rustify_command` returns `{"ok": false, "error": ...}`.
- Null pointer passed to `rustify_command` returns `{"ok": false, "error": ...}`.
- Calling `{"cmd": "get_home"}` or `{"cmd": "toggle_play_pause"}` when not logged in returns `{"ok": false, "error": "not logged in"}`.
- Calling `{"cmd": "get_cache_stats"}` and `{"cmd": "clear_audio_cache"}` works after `rustify_init` (even without login) and returns `{ bytes, files }`.
- 6-band EQ mapping (`[f32; 6]`) cleanly expands to `rustify_player`'s `EQ_BANDS` (12-band) array without panic.

- [ ] **Step 2: Run test to verify it fails**

Run: `cargo test -p rustify-ffi commands::tests`
Expected: FAIL.

- [ ] **Step 3: Implement `crates/rustify-ffi/src/commands.rs` and wire `rustify_command` in `lib.rs`**

Map all catalog, playback, lyrics, 6-band EQ (interpolating 6 basic bands to 12 `EQ_BANDS` matching desktop `rustify-audio::eq::BASIC`), and cache/quality commands to `rustify-core` & `rustify-player`.

- [ ] **Step 4: Run tests to verify pass**

Run: `cargo test -p rustify-ffi && cargo test -p rustify-core`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add crates/rustify-ffi/src/commands.rs crates/rustify-ffi/src/lib.rs
git commit -m "feat(ffi): add unified JSON command dispatcher for catalog, playback, lyrics, EQ, and cache"
```

---

### Task 4: Flutter Mobile App Foundation (`mobile/` Scaffold, FFI Bridge, Models, Controller, Theme)

**Files:**
- Create: `mobile/` (via `flutter create --org io.github.davidonchik --project-name rustify_mobile --platforms android,ios mobile`)
- Modify: `mobile/pubspec.yaml` (add `ffi`, `path_provider`, `url_launcher`, `audio_service`)
- Create: `mobile/lib/models/rustify_models.dart`
- Create: `mobile/lib/ffi/rustify_ffi.dart`
- Create: `mobile/lib/state/rustify_controller.dart`
- Create: `mobile/lib/theme/rustify_theme.dart`
- Create: `mobile/test/rustify_models_test.dart`

**Interfaces:**
- Consumes: `librustify_ffi.so` (Android/Linux) / `DynamicLibrary.process()` (iOS) C-ABI symbols from Tasks 2–3.
- Produces: `RustifyBridge` abstract interface (with `NativeRustifyBridge` + `FakeRustifyBridge` for widget tests), `RustifyController` (`ChangeNotifier`), `RustifyThemeMode` (`liquidGlass`, `spotify`, `appleMusic`).

- [ ] **Step 1: Scaffold Flutter project and add dependencies in `mobile/pubspec.yaml`**

Run `flutter create --org io.github.davidonchik --project-name rustify_mobile --platforms android,ios mobile`, add `ffi`, `path_provider`, `url_launcher`, `audio_service`, and run `flutter pub get`.

- [ ] **Step 2: Write failing Dart tests in `mobile/test/rustify_models_test.dart`**

Tests asserting:
- `PlayerStateSnapshot.fromJson` parses track metadata, `positionMs`, `durationMs`, `playing`, `paused`, `shuffle`, `repeat`, `upcoming`.
- `RustifyController` gracefully surfaces errors when bridge returns `{"ok": false, "error": "network error"}` without throwing.
- `RustifyController` updates state on `togglePlayPause`, `setEqBands`, and `setThemeMode`.

- [ ] **Step 3: Run test to verify it fails**

Run: `flutter test test/rustify_models_test.dart` (in `mobile/`)
Expected: FAIL (missing files).

- [ ] **Step 4: Implement models, `dart:ffi` bridge, controller, and theme**

- `NativeRustifyBridge` loads `librustify_ffi.so` on Android/Linux and `DynamicLibrary.process()` on iOS, always freeing returned pointers via `rustify_free_string`.
- `RustifyController` polls `getPlayerState()` every 250ms while playing and runs catalog commands off the UI isolate where supported.
- `RustifyTheme` implements Liquid Glass, Spotify Dark, and Apple Music Dark palettes.

- [ ] **Step 5: Run tests to verify pass**

Run: `flutter test test/rustify_models_test.dart` (in `mobile/`)
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add mobile
git commit -m "feat(mobile): scaffold Flutter app with dart:ffi bridge, models, controller, and themes"
```

---

### Task 5: Flutter Screens (Login, Home, Search, Library, Detail Views, Settings)

**Files:**
- Create: `mobile/lib/screens/login_screen.dart`
- Create: `mobile/lib/screens/main_shell.dart`
- Create: `mobile/lib/screens/home_screen.dart`
- Create: `mobile/lib/screens/search_screen.dart`
- Create: `mobile/lib/screens/library_screen.dart`
- Create: `mobile/lib/screens/detail_screen.dart`
- Create: `mobile/lib/screens/settings_screen.dart`
- Create: `mobile/test/screens_test.dart`

**Interfaces:**
- Consumes: `RustifyController`, `RustifyTheme`, `RustifyModels` from Task 4.
- Produces: Complete navigation shell (`LoginScreen` when logged out; `MainShell` with Home/Search/Library/Settings tabs when logged in).

- [ ] **Step 1: Write failing widget tests in `mobile/test/screens_test.dart`**

Tests using `FakeRustifyBridge` asserting:
- Logged-out state renders `LoginScreen` with device-code button.
- Logged-in state renders `MainShell` with Home, Search, Library, Settings navigation.
- Empty/error catalog responses render friendly retry state (Review Focus #5).
- Settings screen displays Audio Quality selector, Cache size + Clear Cache button, Theme selector, and Logout button.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/screens_test.dart` (in `mobile/`)
Expected: FAIL.

- [ ] **Step 3: Implement all screens cleanly with responsive mobile layouts**

- `LoginScreen`: starts device flow, displays `user_code`, opens `verification_uri_complete` via `url_launcher`, polls until logged in.
- `HomeScreen`: horizontal section carousels + track rows with pull-to-refresh.
- `SearchScreen`: debounced search input + Tracks/Albums/Artists/Playlists results.
- `LibraryScreen`: Liked Songs card + playlists/albums list.
- `DetailScreen`: shared Playlist / Album / Artist detail screen with Play All / Shuffle header and track list.
- `SettingsScreen`: Account + Logout, Theme (Liquid Glass / Spotify / Apple Music), Audio Quality, Audio Cache stats + Clear Cache.

- [ ] **Step 4: Run tests to verify pass**

Run: `flutter test test/screens_test.dart` (in `mobile/`)
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/screens mobile/test/screens_test.dart
git commit -m "feat(mobile): add Login, Home, Search, Library, Detail, and Settings screens"
```

---

### Task 6: Flutter Player Experience (Mini Player, Now Playing, Lyrics, 6-Band EQ, Queue) & Background Audio

**Files:**
- Create: `mobile/lib/widgets/mini_player.dart`
- Create: `mobile/lib/screens/now_playing_sheet.dart`
- Create: `mobile/lib/audio/rustify_audio_handler.dart`
- Modify: `mobile/lib/screens/main_shell.dart` (mount `MiniPlayer` + open `NowPlayingSheet`)
- Modify: `mobile/lib/main.dart` (initialize `AudioService` + `RustifyController`)
- Create: `mobile/test/player_ui_test.dart`

**Interfaces:**
- Consumes: `RustifyController` from Task 4, `MainShell` from Task 5.
- Produces: `MiniPlayer`, `NowPlayingSheet` (Player / Synced Lyrics / 6-Band EQ + Presets / Queue), `RustifyAudioHandler` (`BaseAudioHandler` bridging lockscreen/notification controls to `RustifyController`).

- [ ] **Step 1: Write failing widget tests in `mobile/test/player_ui_test.dart`**

Tests asserting:
- `MiniPlayer` renders current track title/artist and toggles play/pause.
- Opening `NowPlayingSheet` switches between Player, Lyrics, EQ 6-Band, and Queue tabs.
- Empty lyrics state renders clean fallback message (Review Focus #5).
- Adjusting an EQ preset updates `RustifyController` EQ bands.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/player_ui_test.dart` (in `mobile/`)
Expected: FAIL.

- [ ] **Step 3: Implement `MiniPlayer`, `NowPlayingSheet`, `RustifyAudioHandler`, and wire `main.dart`**

- `RustifyAudioHandler` extends `BaseAudioHandler` + `SeekHandler`, forwarding `play()`, `pause()`, `skipToNext()`, `skipToPrevious()`, `seek()` to `RustifyController`, and publishing `MediaItem` + `PlaybackState` updates from `PlayerStateSnapshot`.
- `main.dart` initializes `AudioService.init` with `androidNotificationChannelId: 'io.github.davidonchik.rustify.audio'` and `androidNotificationOngoing: true`.

- [ ] **Step 4: Run full Flutter test suite**

Run: `flutter test` (in `mobile/`)
Expected: All tests PASS.

- [ ] **Step 5: Commit**

```bash
git add mobile/lib mobile/test
git commit -m "feat(mobile): add MiniPlayer, NowPlaying (Lyrics, 6-band EQ, Queue), and audio_service background handler"
```

---

### Task 7: Android & iOS Native Config, Cross-Compile Scripts, Android APK Verification & GitHub Actions CI

**Files:**
- Modify: `mobile/android/app/src/main/AndroidManifest.xml`
- Modify: `mobile/android/app/build.gradle.kts` (or `build.gradle`) — ensure `minSdk = 24`, `applicationId = "io.github.davidonchik.rustify"`
- Modify: `mobile/ios/Runner/Info.plist` — add `UIBackgroundModes` (`audio`)
- Create: `scripts/build-android-ffi.sh`
- Create: `scripts/build-ios-ffi.sh`
- Create: `.github/workflows/mobile.yml`

**Interfaces:**
- Consumes: `crates/rustify-ffi` (Tasks 2–3), `mobile/` (Tasks 4–6).
- Produces: Buildable Android APK with bundled `librustify_ffi.so`, iOS `RustifyFFI.xcframework` build script, and automated GitHub Actions CI for Android & iOS.

- [ ] **Step 1: Update Android Manifest & Gradle config and iOS `Info.plist`**

- `AndroidManifest.xml`: `INTERNET`, `WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `android:allowBackup="false"`, `com.ryanheise.audioservice.AudioService` service & media button receiver.
- `Info.plist`: `UIBackgroundModes` array with `audio`.

- [ ] **Step 2: Create `scripts/build-android-ffi.sh`, `scripts/build-ios-ffi.sh`, and `.github/workflows/mobile.yml`**

- `scripts/build-android-ffi.sh`: builds `rustify-ffi` for `aarch64-linux-android` (and optional ABIs) into `mobile/android/app/src/main/jniLibs/arm64-v8a/librustify_ffi.so`.
- `scripts/build-ios-ffi.sh`: builds `rustify-ffi` for `aarch64-apple-ios` and `aarch64-apple-ios-sim` and packages `mobile/ios/Frameworks/RustifyFFI.xcframework`.
- `.github/workflows/mobile.yml`: Android (`ubuntu-latest`: Rust tests + `librustify_ffi.so` + Flutter tests + `app-release.apk`) and iOS (`macos-latest`: `RustifyFFI.xcframework` + `flutter build ios --release --no-codesign` + unsigned `.ipa` artifact).

- [ ] **Step 3: Verify everything end-to-end**

Run:
1. `cargo test --workspace` (confirms Desktop + Core + FFI all pass with zero regressions).
2. `flutter test` in `mobile/` (confirms all Flutter unit & widget tests pass).
3. Cross-compile `librustify_ffi.so` for `aarch64-linux-android` (installing NDK via `sdkmanager` + `rustup target add aarch64-linux-android` if available) and run `flutter build apk --debug` in `mobile/`.

- [ ] **Step 4: Commit**

```bash
git add mobile/android mobile/ios scripts/build-android-ffi.sh scripts/build-ios-ffi.sh .github/workflows/mobile.yml
git commit -m "feat(mobile): configure Android/iOS native audio, FFI build scripts, and mobile CI workflow"
```
