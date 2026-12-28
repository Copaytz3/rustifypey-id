# Rustify Multi-Platform Design (Desktop + Android + iOS)

Date: 2026-12-28
Status: Draft (awaiting approval)
Approach: **Approach A — Shared Rust Core + FFI Bridge (`rustify-ffi`) + Flutter Mobile App (Android & iOS), keeping Native Rust Desktop (`rustify`) intact**

---

## 1. Intent & Why

Rustify (`v0.2.2`) is currently a desktop-only native Spotify client (Windows, Linux, macOS) with a well-separated Rust engine (`rustify-core`, `rustify-player`, `rustify-audio`, `rustify-proto`). The user wants Rustify to work across **all three targets simultaneously: Desktop, Android, and iOS**, inside one cohesive repository, without throwing away the mature desktop app.

---

## 2. Goals, Non-Goals, and Anti-Goals

### Goals
- **Preserve Desktop 100%**: Existing desktop crates (`rustify`, `rustify-cli`, `rust-glass`) continue to build and pass tests without regressions.
- **Mobile-ready Shared Core**: Adapt `rustify-core` (configurable `data_dir`, mobile-friendly TLS) and `rustify-audio` (Android/iOS `cpal` compatibility) so the exact same Rust engine powers Desktop, Android, and iOS.
- **Clean FFI Bridge (`crates/rustify-ffi`)**: Expose a thread-safe, panic-safe C ABI (`cdylib` for Android/Linux, `staticlib` for iOS) wrapping `AuthSession`, `ApiClient`/`Pathfinder`/`SpClient` catalog operations, `Player` service (`rustify-player`), lyrics, and EQ controls.
- **Flutter Mobile App (`mobile/`)**: Single Flutter codebase targeting **Android** and **iOS** with:
  - Spotify OAuth Device-Flow login (code + open browser to `spotify.com/pair` + session persistence).
  - Core listening experience: Home feed, Search, Library (Playlists, Liked Songs, Albums, Artists), Playlist/Album/Artist detail views.
  - Full Playback controls: Play/Pause, Next/Previous, Seek bar, Shuffle, Repeat, Queue view, Like/Unlike, Volume, and basic 6-band Equalizer + presets.
  - Synced Lyrics view (from `rustify-core::lyrics`).
  - Now Playing full-screen sheet + persistent mini-player bar.
  - Mobile-adapted Liquid Glass / Spotify / Apple Music dark theme aesthetics.
  - Background audio & lockscreen/notification media controls (`audio_service` on Android Foreground Service + MediaSession, and iOS `AVAudioSession` + `MPNowPlayingInfoCenter`).
- **Build & CI Automation**:
  - Scripts to cross-compile `librustify_ffi` for Android (`.so` via Android NDK) and iOS (`.xcframework` via macOS Xcode).
  - GitHub Actions workflow (`.github/workflows/mobile.yml`) that builds Android APK (Linux runner) and unsigned iOS IPA / Simulator build (macOS runner), alongside existing Desktop CI.

### Non-Goals (for Initial Milestone v1)
- Rewriting the Desktop GUI in Flutter (Desktop stays native `rust-glass`).
- Porting desktop-only features to mobile v1: Mix beat-transition curve editor, Discord Rich Presence, Custom CSS live editor, Spotify DJ, local file scanner, or desktop auto-updater.
- App Store / Google Play Store submission & code signing certificates (user manages their own signing/sideloading).

### Anti-Goals
- Breaking existing Desktop builds or tests (`cargo test --workspace` must stay green).
- Duplicating Spotify protocol/decryption/audio logic in Dart (all Spotify API, PlayPlay decryption, caching, decoding, and DSP stay in Rust).
- Requiring OpenSSL native cross-compilation on Android/iOS (must use `rustls` on mobile targets).

---

## 3. Constraints & Environment Realities

1. **Linux Build Host**: This development environment runs Linux with Rust 1.100, Flutter, and Android SDK (`cmdline-tools`).
   - We can compile and run Rust unit/integration tests (`cargo test`), Flutter unit/widget tests (`flutter test`), and Android builds (`.so` + `.apk`) directly here once Android NDK + Rust Android targets are installed.
   - **iOS compilation** (`aarch64-apple-ios` + Xcode `.ipa`) requires macOS; therefore iOS native scaffolding (`mobile/ios/`), `Info.plist` background audio modes, static library linkage, and a macOS GitHub Actions workflow will be authored and validated structurally here, ready to build on macOS/GitHub Actions.
2. **Mobile Sandboxed Storage**: Android and iOS apps cannot rely on desktop `$HOME` / `XDG_DATA_HOME` / `LOCALAPPDATA`. `rustify-core::user_data::data_dir()` must support an explicit runtime override set by the mobile host at startup (`set_data_dir(path)`).
3. **Android Audio (`cpal` + Oboe)**: `cpal 0.18` on Android uses Oboe/AAudio and requires `ndk-context` initialization (via `JNI_OnLoad` or `android_activity` / Flutter JNI bridge) and `RECORD_AUDIO` is NOT needed, only `INTERNET`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, and `WAKE_LOCK`.
4. **TLS on Mobile**: `reqwest` defaults to `native-tls` (OpenSSL on Linux/Android). Enabling `rustls-tls` for mobile targets (`cfg(any(target_os = "android", target_os = "ios"))`) avoids OpenSSL cross-build failures while keeping Desktop unchanged.

---

## 4. Approaches Considered

| Approach | Summary | Trade-offs | Decision |
|---|---|---|---|
| **A. Shared Rust Core + `rustify-ffi` + Flutter Mobile, Native Rust Desktop** | Add C-ABI bridge crate and Flutter `mobile/` app for Android & iOS; keep `crates/rustify` desktop untouched. | Two UI codebases (Rust desktop, Flutter mobile), but preserves 100% of mature desktop features and shares 100% of Spotify/audio engine. | **Selected by user** |
| **B. Unified Flutter UI for Desktop + Android + iOS** | Replace desktop UI with Flutter. | Single UI codebase, but requires rewriting mature desktop features (Liquid Glass GPU shaders, Mix editor, custom CSS, tray, taskbar) from scratch. | Rejected |
| **C. Native UI per platform (Rust + Kotlin + Swift via UniFFI)** | Separate Kotlin/Compose and SwiftUI apps. | Maximum OS-native feel, but 3 UI codebases to build and maintain. | Rejected |

---

## 5. System Architecture

```
┌────────────────────────────────────────────────────────────────────┐
│                        rustify Workspace                           │
├─────────────────────────────┬──────────────────────────────────────┤
│   Desktop App (existing)    │      Mobile App (new: mobile/)       │
│   crates/rustify            │      Flutter (Android + iOS)         │
│   (rust-glass native GUI)   │      ├── UI (Home, Search, Library,  │
│                             │      │       Player, Lyrics, EQ)     │
│                             │      ├── audio_service (lockscreen)  │
│                             │      └── RustifyBridge (dart:ffi)    │
├─────────────────────────────┴──────────────────┬───────────────────┤
│                                                │ C ABI (JSON+FFI)  │
│                                     crates/rustify-ffi (new)       │
│                                     (cdylib + staticlib)           │
├────────────────────────────────────────────────┴───────────────────┤
│                    Shared Rust Engine (existing)                   │
│   rustify-player  │  rustify-core  │  rustify-audio  │  -proto     │
└────────────────────────────────────────────────────────────────────┘
```

### 5.1 Core Engine Adaptations (Minimal, Non-Breaking)
1. **`crates/rustify-core/src/user_data.rs`**:
   - Add `pub fn set_data_dir(path: PathBuf)` backed by `OnceLock<PathBuf>` (or `RwLock<Option<PathBuf>>`).
   - `data_dir()` checks the override first; if unset, falls back to existing Windows/macOS/Linux logic unchanged.
2. **Mobile TLS (`Cargo.toml` / `crates/rustify-core/Cargo.toml`)**:
   - Add target-specific dependency for `android` and `ios` enabling `reqwest` with `rustls-tls` (`default-features = false`), or verify clean workspace feature unification so desktop builds remain unaffected.
3. **`crates/rustify-audio`**:
   - Verify `cpal` builds cleanly for `aarch64-linux-android` (with `oboe-shared-stdcxx` if needed by `cpal 0.18`). No desktop behavior changes.

### 5.2 FFI Bridge Crate (`crates/rustify-ffi`)
- **Why C ABI + JSON (`extern "C"`) over `flutter_rust_bridge` (my call)**: Avoids heavy external codegen CLI/version coupling and keeps Desktop compile times fast. All request/response payloads are strongly typed `serde` structs in Rust and mirrored in Dart models.
- **Crate type**: `crate-type = ["cdylib", "staticlib", "rlib"]` (`cdylib` for Android `.so` & Linux tests, `staticlib` for iOS `.a`, `rlib` for Rust unit tests).
- **Lifecycle & Concurrency**:
  - Global singleton `AppRuntime` holding a multi-threaded `tokio::runtime::Runtime`, `Option<AuthSession>`, `Option<ApiClient>`, and `Option<PlayerHandle>` (wrapping `rustify-player`'s background service).
  - Every `extern "C"` entry point wraps its body in `std::panic::catch_unwind` so Rust panics never crash the JVM/iOS process and instead return `{"ok": false, "error": "..."}`.
  - Memory ownership: Rust allocates C strings via `CString::into_raw`; Dart frees them via `rustify_free_string(*mut c_char)`.
- **FFI Surface (v1)**:
  - `rustify_init(data_dir: *const c_char) -> *mut c_char` — sets `data_dir`, boots Tokio runtime, attempts to restore stored session (`load_stored_session` + `refresh_stored_session`).
  - `rustify_start_login() -> *mut c_char` — starts Spotify OAuth device flow, returns `{ user_code, verification_uri, verification_uri_complete, device_code, interval_secs, expires_in }`.
  - `rustify_poll_login(device_code_json: *const c_char) -> *mut c_char` — awaits/polls device login approval, saves session, initializes `ApiClient` & `Player`.
  - `rustify_logout() -> *mut c_char` — clears stored session and stops playback.
  - `rustify_auth_status() -> *mut c_char` — returns `{ logged_in, username, display_name }`.
  - `rustify_command(json_cmd: *const c_char) -> *mut c_char` — unified typed command dispatcher (async executed on Tokio or non-blocking player command) for:
    - **Catalog**: `get_home`, `search(query)`, `get_library`, `get_liked_songs`, `get_playlist(uri)`, `get_album(uri)`, `get_artist(uri)`, `get_lyrics(track_uri)`, `toggle_like(uri, liked)`.
    - **Playback**: `play_context(context_uri, context_label, tracks, start_index)`, `toggle_play_pause`, `pause`, `resume`, `next`, `previous`, `seek(position_ms)`, `set_volume(volume)`, `set_shuffle(enabled)`, `set_repeat(mode)`, `add_to_queue(track)`, `set_eq(enabled, bands_db, preset)`.
    - **Settings / Storage (my call)**: `get_cache_stats`, `clear_audio_cache`, `set_audio_quality(quality)`.
  - `rustify_get_player_state() -> *mut c_char` — fast, lock-free/non-blocking snapshot of `PlayerState` (now playing track, position_ms, duration_ms, playing, paused, audio_loading, shuffle, repeat, volume, upcoming queue, error).
  - `rustify_free_string(ptr: *mut c_char)`.

### 5.3 Flutter Mobile App (`mobile/`)
- **State Management (my call)**: `ChangeNotifier` / `ValueNotifier` controllers (lightweight, zero boilerplate, built into Flutter) with a `RustifyService` singleton that wraps `dart:ffi` calls in `Isolate.run` / `compute` for network calls so the UI thread never janks, and polls `rustify_get_player_state()` at 250ms intervals while playing.
- **Navigation & Screens**:
  - **Login Screen**: Shows Rustify branding, device code, "Open Spotify Pair" button (`url_launcher`), and live polling status.
  - **Main Shell**: Bottom navigation bar (`Home`, `Search`, `Library`) + persistent **Mini Player** above the nav bar (tapping opens **Now Playing** sheet) + header gear button for **Settings**.
  - **Home**: Horizontal carousels & sections from `get_home`.
  - **Search**: Debounced search bar with Tracks, Albums, Artists, Playlists results.
  - **Library**: Liked Songs shortcut + user playlists/albums.
  - **Detail Views**: Playlist, Album, and Artist pages with track list and Play / Shuffle buttons.
  - **Now Playing Sheet**: Album artwork, track/artist info, Like button, seek slider, Play/Pause/Prev/Next/Shuffle/Repeat controls, plus tabs/modals for **Queue**, **Synced Lyrics**, and **Equalizer (6-band + presets)**.
  - **Settings Screen (my call)**: Account info + **Logout**, **Audio Quality** selector (helpful for mobile data), and **Audio Cache** size + Clear Cache button.
- **Token Storage Security (my call)**: Uses OS app-sandbox private storage via `set_data_dir()` (matching Linux desktop's `0600` session storage) with `android:allowBackup="false"` in `AndroidManifest.xml` so tokens are never backed up to cloud storage. Hardware-backed Keystore/Keychain encryption is deferred to v2.
- **Background Audio & Lockscreen Controls**:
  - Uses `audio_service` (`BaseAudioHandler`) bridged to `RustifyService` so lockscreen/notification Play, Pause, Next, Previous, and Seek commands invoke `rustify_command`, and `PlayerState` snapshots push updated `MediaItem` + `PlaybackState` to Android MediaSession and iOS `MPNowPlayingInfoCenter`.
  - Android `AndroidManifest.xml`: `INTERNET`, `WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `android:allowBackup="false"`, and `AudioService` declaration.
  - iOS `Info.plist`: `UIBackgroundModes` -> `audio`.
- **Theming**: Dark Liquid Glass / Spotify-inspired theme with accent color matching Rustify desktop.

### 5.4 Build Scripts & CI
- `scripts/build-android-ffi.sh`: Uses `cargo-ndk` (or NDK toolchain) to compile `rustify-ffi` for `arm64-v8a` (and optionally `armeabi-v7a`, `x86_64`) into `mobile/android/app/src/main/jniLibs/<abi>/librustify_ffi.so`.
- `scripts/build-ios-ffi.sh`: Compiles `rustify-ffi` for `aarch64-apple-ios` & `aarch64-apple-ios-sim` and packages `RustifyFFI.xcframework` into `mobile/ios/Frameworks/`.
- `.github/workflows/mobile.yml`:
  - `android` job (`ubuntu-latest`): builds `librustify_ffi.so`, runs `cargo test -p rustify-ffi`, runs `flutter test`, builds release `app-release.apk`.
  - `ios` job (`macos-latest`): builds `RustifyFFI.xcframework`, builds unsigned iOS app (`flutter build ios --release --no-codesign`) and packages `.ipa` artifact.

---

## 6. Decisions Made by Agent (for User Review)

1. **C ABI + JSON FFI (`rustify-ffi`)** instead of `flutter_rust_bridge` to avoid external codegen toolchain fragility and keep workspace compile times lean.
2. **Mobile v1 Scope**: Core streaming experience (Login, Home, Search, Library, Playlist/Album/Artist, Playback, Queue, Lyrics, 6-band EQ, Background/Lockscreen controls, lightweight Settings). Desktop-specific advanced features (Mix editor, Discord RPC, Custom CSS, DJ) stay Desktop-only for v1.
3. **Token Storage (v1)**: Private OS app sandbox via `set_data_dir()` with Android Auto Backup disabled (`allowBackup="false"`), matching Linux desktop behavior without adding JNI Keystore complexity in v1.
4. **Settings Screen (v1)**: Includes Account/Logout, Audio Quality selector, and Clear Audio Cache.
5. **App Identity**: Keeps `Rustify` name and `io.github.davidonchik.rustify` bundle/application ID unless the user wants custom branding.

---

## 7. Verification Strategy

- **Rust Workspace**: `cargo test --workspace` (confirms Desktop & core crates have zero regressions) + `cargo test -p rustify-ffi` (tests FFI init, panic safety, JSON command serialization, state snapshot).
- **Android Cross-Compile**: Build `librustify_ffi.so` for `aarch64-linux-android` and `flutter build apk --debug` (or `--release`) on this VM.
- **Flutter Tests**: `flutter test` covering FFI bridge mock/models, navigation, player state rendering, and EQ controls.
- **iOS Structural Verification**: Verify `Info.plist`, Podfile/Xcode framework linkage, and GitHub Actions macOS workflow syntax.
