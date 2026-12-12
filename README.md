# Driver Score Card

An offline-first Android app (Flutter) that shows a Klan Logistics driver how they are performing against the targets the business sets for them.

> Drivers use low-cost phones on poor or no network. The app is built for that: it opens instantly from saved data, refreshes in the background, uses ETags so an unchanged scorecard costs almost no data, and keeps working when the signal drops or the session ends.

**Install:** grab the latest APK from [Releases](../../releases) (built and signed by this repo's CI). It installs on any Android phone or tablet running Android 7.0 or newer (API 24+, about 99% of phones in use), on every screen size and density, and on 32-bit and 64-bit ARM processors (every Android phone): `driver-scorecard-<version>.apk`, about 17 MB, the only file on the release. To check the download, compare `shasum -a 256 driver-scorecard-<version>.apk` (Windows: `certutil -hashfile driver-scorecard-<version>.apk SHA256`) with the SHA-256 GitHub shows next to the file. Smaller per-processor builds can be made from source: see [Build a smaller APK](#build-a-smaller-apk).

### Screenshots

**Launch**: the Klan logo, from the moment the app is tapped (Android emulator).

<img src="docs/screenshots/splash.png" alt="Launch screen with the Klan Logistics logo" width="260">

**Every screen, light then dark**

| Screen | Light | Dark |
|---|---|---|
| Sign in <br><sub>The top-right icon switches light and dark</sub> | <img src="docs/screenshots/app/sign_in_light.png" alt="Sign in, light" width="260"> | <img src="docs/screenshots/app/sign_in_dark.png" alt="Sign in, dark" width="260"> |
| Sign-in errors, shown on top | <img src="docs/screenshots/app/sign_in_errors_light.png" alt="Sign-in errors, shown on top, light" width="260"> | <img src="docs/screenshots/app/sign_in_errors_dark.png" alt="Sign-in errors, shown on top, dark" width="260"> |
| Score Card | <img src="docs/screenshots/app/score_card_light.png" alt="Score Card, light" width="260"> | <img src="docs/screenshots/app/score_card_dark.png" alt="Score Card, dark" width="260"> |
| Score Card: area cards | <img src="docs/screenshots/app/score_card_areas_light.png" alt="Score Card: area cards, light" width="260"> | <img src="docs/screenshots/app/score_card_areas_dark.png" alt="Score Card: area cards, dark" width="260"> |
| Offline: *You are offline*, saved data still shown | <img src="docs/screenshots/app/score_card_offline_light.png" alt="Offline: You are offline bar over the saved Score Card, light" width="260"> | <img src="docs/screenshots/app/score_card_offline_dark.png" alt="Offline: You are offline bar over the saved Score Card, dark" width="260"> |
| Back online: *Connection restored*, then a refresh | <img src="docs/screenshots/app/connection_restored_light.png" alt="Connection restored bar, light" width="260"> | <img src="docs/screenshots/app/connection_restored_dark.png" alt="Connection restored bar, dark" width="260"> |
| Sidebar, Records open | <img src="docs/screenshots/app/sidebar_light.png" alt="Sidebar, Records open, light" width="260"> | <img src="docs/screenshots/app/sidebar_dark.png" alt="Sidebar, Records open, dark" width="260"> |
| Records | <img src="docs/screenshots/app/records_light.png" alt="Records, light" width="260"> | <img src="docs/screenshots/app/records_dark.png" alt="Records, dark" width="260"> |
| A record opened | <img src="docs/screenshots/app/record_details_light.png" alt="A record opened, light" width="260"> | <img src="docs/screenshots/app/record_details_dark.png" alt="A record opened, dark" width="260"> |
| Profile | <img src="docs/screenshots/app/profile_light.png" alt="Profile, light" width="260"> | <img src="docs/screenshots/app/profile_dark.png" alt="Profile, dark" width="260"> |
| Settings | <img src="docs/screenshots/app/settings_light.png" alt="Settings, light" width="260"> | <img src="docs/screenshots/app/settings_dark.png" alt="Settings, dark" width="260"> |
| Sign Out | <img src="docs/screenshots/app/sign_out_light.png" alt="Sign Out, light" width="260"> | <img src="docs/screenshots/app/sign_out_dark.png" alt="Sign Out, dark" width="260"> |
| Back on the Score Card: leave or stay | <img src="docs/screenshots/app/leave_light.png" alt="Leave Driver Score Card sheet, light" width="260"> | <img src="docs/screenshots/app/leave_dark.png" alt="Leave Driver Score Card sheet, dark" width="260"> |

<sub>Real screenshots of the release build on an Android emulator (1080 × 2340), signed in with the interview account against the test API. Light and dark follow the phone's theme; offline is airplane mode. `flutter test --update-goldens tool/screenshots` renders the same screens from sample data, for checking layout without an account.</sub>

---

## Build and run

Requirements: Flutter 3.47.9 (pinned in `pubspec.yaml`), Android SDK, JDK 17.

### Platforms

| Platform | Status | Notes |
|---|---|---|
| **Android** | Shipped (signed APK on Releases) | The target device for drivers |
| iOS | Builds in CI (`--no-codesign`) | Needs an Apple team to sign and install |
| macOS | Builds in CI, runs locally | Uses the legacy Keychain, so no provisioning profile is needed |
| Windows | Builds in CI | Tokens in Windows Credential Manager |
| Linux | Builds in CI | Needs `libsecret-1-dev`, `libgtk-3-dev`, `libcurl4-openssl-dev` (Sentry's native SDK), `ninja-build` |
| Web | **Not supported** | The API sends no CORS headers (a preflight `OPTIONS` returns 405), so browsers block every call. It would also need drift's WASM setup, and browser storage is weaker for tokens. |

```bash
flutter run -d macos        # or windows / linux / an iOS simulator
```

```bash
flutter pub get
flutter run                       # debug, against the test API
flutter test                      # unit, bloc, interceptor and widget tests
flutter analyze --fatal-infos
```

| `--dart-define` | Default | Purpose |
|---|---|---|
| `API_BASE_URL` | `https://cms.klanlogistics.com:8443/test/v1` | API root |
| `UNSTABLE_API=true` | off | Uses `/me/performance/unstable` (slow, fails on purpose) to show timeouts, retries and offline fallback |

```bash
flutter run --dart-define=UNSTABLE_API=true
```

Regenerate the database code after changing `lib/core/db/`:

```bash
dart run build_runner build -d
```

Sign-in credentials are never in this repository.

### Build a smaller APK

The release has one APK for every phone. One processor type alone is about half the size; build it from source with the [Flutter version in `pubspec.yaml`](pubspec.yaml):

```sh
flutter build apk --release --split-per-abi
# build/app/outputs/flutter-apk/
#   app-arm64-v8a-release.apk     ~9.9 MB  64-bit phones (most phones from 2017 on)
#   app-armeabi-v7a-release.apk   ~9.4 MB  32-bit phones (older and Android Go)
#   app-x86_64-release.apk       ~10.2 MB  Intel emulators and some Chromebooks
shasum -a 256 build/app/outputs/flutter-apk/*.apk   # checksums to share with them
```

Not sure which one a phone needs? `adb shell getprop ro.product.cpu.abi` prints it. Without `android/key.properties` these are signed with the debug key, so they cannot update an installed release build (uninstall it first).

---

## Architecture

```
lib/
  core/
    auth/        SessionManager (tokens, single-flight refresh), SecureVault (Keystore)
    network/     Dio client + AuthInterceptor, EtagInterceptor, RetryInterceptor, ApiFailure
    db/          drift (SQLite) response cache
    format/      unit formatting, Kampala time, "5 min ago"
    layout/      window size classes, masonry columns
    theme/       Klan brand colours, light and dark themes, status colours
    widgets/     status pill, banners, loading skeletons, brand mark
  features/
    auth/        sign-in, AuthCubit
    home/        HomeShell (sidebar + sections), Profile, Settings
    dashboard/   models, DashboardRepository (cache first), DashboardCubit, UI
    records/     paged records per area, RecordsRepository, RecordsCubit, RecordsHub
```

**Request pipeline:** `AuthInterceptor → EtagInterceptor → RetryInterceptor → network`, with a drift cache underneath.

**Data flow:** the dashboard emits the cached snapshot from disk immediately, then refreshes. A failed refresh keeps the snapshot and shows why (offline, slow network, server down, session ended) with a retry. Records work the same way, one page at a time.

---

## Decisions and why

### Offline and unreliable networks
- **Cache first.** Every successful GET is stored in SQLite (drift) with its ETag. The app shows saved data straight away and refreshes in the background.
- **ETags / 304.** Every GET sends `If-None-Match`. A 304 is served from the cache. This saves a lot of data on a slow, metered connection.
- **Two timestamps.** "Data as of" (the server's `data_as_of`) and "Updated on this phone" are shown separately, so old data never looks current.
- **Retries:** only GETs. Timeouts and 503 get exponential backoff with jitter; 429 waits for `Retry-After` (up to 30 s). A "no connection" error gets **one** retry after 0.6 s, because the first call after the app opens often fails while the radio or DNS wakes up. That retry is what stops an "Offline" banner flashing on a phone that is online. After that it fails fast, so saved data shows instead of a long spinner.
- **No false "offline" at startup.** Screens start in a loading state (skeleton), so the first frame never shows an empty or offline screen while saved data is read from disk.
- **Timeouts:** 10 s to connect, 20 s to receive.
- **"You are offline" / "Connection restored".** When the phone loses its connection, a slim bar along the bottom of every screen (sign-in included) says *You are offline*. When the connection returns it turns green, says *Connection restored* for 3 s and goes away, and the Score Card refreshes itself. The bar takes its own space, so it never covers content. (`connectivity_plus`; the request-level offline handling above still applies, because "connected" doesn't always mean the server can be reached.)
- **Background refresh (Android WorkManager).** While the driver is signed in, the Score Card (`/me` and `/me/performance`) and then page 1 of the records for each of the driver's areas are refreshed every 2 hours, only when the phone has a network connection and the battery isn't low. Opening the app then shows recent numbers and records at once, even if the phone is offline by then; ETags make an unchanged page cost a few hundred bytes. The Score Card decides the outcome: a failure caused by the network (offline, timeout, 503, 429) is retried with exponential backoff, one that retrying can't fix (session over) is not, and a records failure never triggers a retry. Records fetching stops at the first network failure, as it does in the app. The schedule starts at sign-in and is cancelled at sign-out or when the session ends. Because refresh tokens are single-use, the background run never refreshes while the app itself is open, and the app reads the refresh token from the Keystore (not memory) before every refresh, so it always uses the latest one. *Build note:* `flutter run` prints a warning that `workmanager_android` applies the Kotlin Gradle Plugin. That comes from the plugin (0.10.9, the latest, still does) and only warns about future Flutter versions; the build is unaffected. Upgrade the plugin when a version with built-in Kotlin is out.

### Sessions and tokens
- **A sign-in lasts 4 days.** The API issues a 10-minute access token and a 4-day session (`refresh_expires_in`). The app refreshes the access token on its own, so the driver signs in at most once every 4 days. Refreshing does not extend the session. This short-token, long-session split is the usual OAuth 2.0 pattern: a stolen access token is useful for minutes, and a lost phone stops getting data within 4 days.
- The **access token** is kept in memory only. The **refresh token** and the session's end time are stored in the Android Keystore (`flutter_secure_storage`). The password is never stored.
- **Refresh tokens rotate, and reusing one ends the session.** Only one refresh can run at a time: concurrent 401s share it, then replay. The new refresh token is saved before it is used. (Test: *five concurrent 401s cause exactly one refresh*.)
- The token is refreshed ahead of time, 30 s before the access token expires.
- **A refresh that fails on the network keeps the session.** A refresh rejected with 400/401 ends it.
- **When the session ends, the driver keeps their data.** The dashboard stays readable with a "Sign in again" banner. Fresh data needs a new sign-in.
- **Sign Out** calls `/auth/logout` (best effort) and wipes the tokens and the cache (the cache's encryption key stays, so the next driver's data is encrypted too). Signing in also clears the cache, in case a different driver uses the phone.

### Security
- HTTPS only: a network security config with cleartext disabled.
- `allowBackup=false` and data-extraction rules keep tokens and cached driver data out of cloud backup and device transfer.
- **One small APK for every phone: about 17 MB** (it was 66.5 MB). Release builds are shrunk with R8, Dart is obfuscated and stripped, native libraries are stored compressed (Android's default keeps them uncompressed, which doubled the size), the unused Cupertino icon font is gone, and only ARM is built: 64-bit and 32-bit, which covers every Android phone. x86_64 (Intel emulators, a few Chromebooks) would add about 8 MB for devices that are not phones, so it is left out (it can be built from source, see [Build a smaller APK](#build-a-smaller-apk)), and the APK also leaves out the x86_64 libraries plugins bring along (alone, they would make an x86_64 device pick that folder and fail to start). The encrypted database is SQLite3 Multiple Ciphers rather than SQLCipher: the same kind of encryption without bundling OpenSSL, half the size (1 MB instead of 1.9 MB per processor type). Sentry's native C crash module is left out (the app has no C code of its own; Dart and Java crashes are still reported). What remains is about 9 MB per processor type: the Flutter engine (5.5 MB, the same in every Flutter app), the app with Flutter's framework (2.2 MB, of which this app's own code is about 0.25 MB) and the encrypted SQLite (1 MB). Going lower would mean dropping 32-bit phones (about 10 MB) or the encryption. Debug builds still include every ABI for emulators. Symbols are kept as a CI artifact so stack traces can still be read.
- **The cache is encrypted (SQLite3 Multiple Ciphers, ChaCha20-Poly1305).** The SQLite file holding the driver's scorecard and records is encrypted with a random 256-bit key, made on first launch and kept in the Android Keystore. Copied off the phone, the file is unreadable. The encrypted build is selected through `package:sqlite3`'s build hook (`hooks: user_defines: sqlite3: source: sqlite3mc` in `pubspec.yaml`, prebuilt and hash-checked); it was SQLCipher, which does the same job but bundles OpenSSL and is twice the size. Password stretching is set to one round, because the key is already 256 random bits and stretching would only slow start-up. The app refuses to open the cache if the encrypted build isn't linked, rather than silently storing it in the clear. A cache from before encryption, or one whose key is lost, is deleted and rebuilt from the server on the next sync: it is only a copy.
- **Certificate pinning on the ISRG roots, with a backup pin.** The app trusts only Let's Encrypt's root certificates for the API, not every CA on the phone, so a compromised CA or a company proxy certificate installed on the phone can't read or change the driver's traffic. The API's chain today is `cms.klanlogistics.com` ← YE2 ← Root YE, cross-signed by ISRG Root X2, itself cross-signed by ISRG Root X1. Pinned: **ISRG Root X2 and Root YE** (the ECDSA roots this chain uses) and, as the **backup, ISRG Root X1 and Root YR** (the RSA roots), so the app keeps working if the server switches key type or Let's Encrypt stops sending the cross-signs. Pinning roots, not the leaf, means the 90-day certificate renewals never break the app. If the API ever leaves Let's Encrypt, the new root must ship in an app update *before* the server switches. (Checked: the API connects; a site with another CA is refused at the TLS handshake.)
- **Crash reporting with Sentry, using the uploaded symbols.** Release builds report crashes to Sentry when the `SENTRY_DSN` secret is set (crash reporting is off without it). Reports carry no driver data: no screenshots, no widget tree, no IP or user details, no performance tracing. The release workflow saves the Dart obfuscation map and uploads it with the split debug symbols (`sentry_dart_plugin`, needs `SENTRY_AUTH_TOKEN`, `SENTRY_ORG`, `SENTRY_PROJECT`; skipped when they are missing), so stack traces from obfuscated builds are readable. Sentry's native C crash module (`sentry-android-ndk`) is excluded to keep the APK small: the app has no C code of its own.
- Signing keys live only in GitHub Secrets. CI refuses to publish a debug-signed APK.

### Showing performance
- **No thresholds in the app.** Status comes from each measure's own `band` and its position in `bands` (highest first). The app shows the business's `label`, or the `level` when there is no label.
- `direction: lower_is_better` flips the target check.
- When a target or band is null, the API's `notice` is shown.
- Status is never shown by colour alone: colour, icon and word are always used together.
- Units are formatted for people: percentages are fractions (0.86 → 86%), `hour_of_day` 7.5 → 07:30, `ugx` → UGX 12,500.
- Dates are shifted per driver, so the app uses the `period` from `/me` and never compares with today's date. Times are shown on Kampala's clock (UTC+3), whatever the phone's timezone.
- Only the areas listed in `/me` are shown, in that order.
- **Tolerant parsing:** nulls everywhere are expected, and an unknown enum value maps to `unknown` instead of crashing.

### Records and scalability
- **Record rows:** an area icon tinted by the API's status (brand purple when there is none), what and when, the status chip, and the value on the right. Tapping opens every field in an inset panel.
- **Data is shown as the API sends it.** Values, statuses and words come straight from the response; a status chip appears only where the API gives a status, and missing fields show as "—" rather than being guessed. API codes are only made readable (`tank_balance` → *Tank balance*, `truck_small` → *Truck small*).
- **Each area opens its records** (`/me/{area}/records`), newest first. The seven record types are mapped into one shape (title, time, headline value, status, details), so a single list shows them all, and a new area needs only a mapping.
- **Paged, never all at once.** 20 records per page, about two phone screens: small on a slow network, and scrolling rarely waits. The next page is fetched about a screen before the end. The phone only ever holds the pages the driver has scrolled to, however long the history gets.
- **Every page is cached on its own** (the cache key is the path plus the query), so pages seen before still open offline, and an unchanged page costs only a 304.
- **Date filter** limited to the driver's own `period`. Dates are shifted per driver, so the picker never offers or highlights the real "today".
- A slow answer for an old filter is dropped instead of being mixed into a new list.

### Click and go, not click and wait
- **Sections switch in place.** After sign-in, a sidebar switches between Score Card, Records, Profile and Settings. They are views in one shell, not routes: switching takes no network round-trip and no page load, and each section keeps its scroll position. Android back returns to the scorecard before leaving the app.
- **Records are fetched before they are asked for.** After every successful scorecard refresh, page 1 of each area is fetched in the background, one area at a time, and saved. Opening Records, or tapping an area on the scorecard, shows saved records in the first frame, online or not. ETags make the warm-up cheap: an unchanged page is a 304 of a few hundred bytes. It stops at the first sign of no network, an ended session or rate limiting.
- **Area switches have no wait.** Each area's list stays in memory while Records is open.
- **Opens straight onto the Score Card.** The launch screen stays up while the app reads the saved session and the saved Score Card (in parallel), so the first frame is the real Score Card: no skeleton, no blank screen, no second splash. The network refresh then runs behind it.
- **Smooth and fast by design.** Everything on screen at the start is drawn on the first frame, with no fade-in or stagger; only cards that scroll into view animate, in 220 ms. Charts and bars animate in 350 ms and scale rather than resize, so they repaint without relaying out the page; each card has its own repaint layer; switching sections takes 120 ms and keeps each section's state.
- **Judge speed on a release build.** `flutter run` builds in debug mode, which is several times slower (no ahead-of-time compilation). Use `flutter run --release` or the APK from Releases.
- **Nothing blocks the screen.** Refreshes show a thin bar over data already on screen; spinners appear only where nothing can be shown yet.

### Sidebar
- On phones it is a drawer; from 1000 dp wide (landscape tablets) it stays open beside the content.
- **Header:** the driver's avatar (initials), name and vehicle, and a live status: *Updated 5 min ago*, *Offline · saved 2 h ago*, *Session ended*.
- **Links:** Score Card; Records, a dropdown listing the driver's areas (it closes by itself when the driver goes to another section); Profile (tapping the avatar opens it too); Settings.
- **Refresh** is in the app bar's ⋮ menu (pull to refresh works too).
- **Sign Out** is pinned at the bottom and confirms in a short bottom sheet first (*Sign Out?*, one line on what happens, *Cancel* or *Sign Out*), because it deletes the saved data.

### Profile and settings
- **Profile** is a profile card: a cover band, the avatar overlapping it, name and vehicle. Under it, every `/me` field (vehicle, class, contract, period) plus both freshness timestamps, exactly as sent.
- **Settings:** theme is *Default* (follows the phone), *Light* or *Dark*, each with a small preview. The choice is saved on the phone and applied before the first frame, so the app never flashes the wrong theme.

### Brand and sign-in
- **Klan Logistics logo**, cut from the same artwork everywhere: the launcher icon is the purple Klan tile from the logo on white (an adaptive icon, plus PNGs for older launchers; no monochrome layer, so Android 13+ themed icons can't recolour it), and the launch screen, sidebar and sign-in show the full logo. On Android 12+ the system launch screen shows the whole logo sized to fit its round icon area, so nothing is clipped. The app holds that launch screen until it knows whether to open sign-in or the Score Card, so the logo appears once and the next screen is the real one. The app is named *Driver Score Card* on the launcher and in the app.
- **Sign-in** follows the familiar chat-app pattern, in Klan colours: plain labels (*Username*, *Password*) above filled fields with hints (*Enter your username*, dots for the password), every error (empty fields or the server's answer) in one box at the top of the form with the field outlined in red, and a solid full-width button with a three-dot loader. It follows the app's theme, and a sun/moon icon at the top right switches light and dark before signing in. Nothing else on the screen: the full Klan Logistics logo, the title *Driver Score Card*, two fields and the button.

### UI and accessibility
- **A greeting, then the numbers.** The header says only "Good morning, *Name*" (from the phone's clock); vehicle and contract live on the Profile.
- **One card style everywhere:** flat, thin border, an icon, title and muted subtitle, then the content, and a full-width *Show all … records →* footer. Each measure is one compact row: name and target on the left, value and status on the right, a thin bar under it.
- **At a glance** is one card of charts with one row style throughout (a semibold label on the left, its value on the right): the overall score with its target and status on the left, the score in brand purple on the right and a bar with the target marked, a donut of all measures by status, and a stacked bar per area (tap one to open its records). Side by side on tablets, stacked on phones. Status fills are a fixed traffic-light set and are never used alone: the legend pairs each with its icon, word and count.
- **On-scroll animation:** cards below the fold fade and rise into place the first time they scroll into view; cards on screen at the start appear at once. Skipped when the phone asks for fewer animations.
- **Each measure has a bar** showing the value with a tick at the target. Text gives the value, the target and which direction is better; a bar is left out where it would mislead (times of day).
- **Responsive:** Material window size classes. One column on phones, two on large phones in landscape and small tablets, three on tablets and desktops, with content width capped so lines stay readable. On wide displays sign-in is a centred card.
- **Every phone size, and large text:** widget tests render every screen on ten device classes (a tiny 320×568 phone, 320×640, the common 360×640 Android, 390×844, a large 412×915 phone, an open foldable, small and large phones in landscape, a tablet and a desktop) at 100%, 130% and 200% text, and fail on any overflow. This caught real bugs.
- **Screen readers:** each measure is read as one sentence ("On-time deliveries: 93%, target 90%, Excellent"); banners announce themselves; headers are marked.
- **Dark theme** follows the phone by default or can be chosen in Settings, with its own status colours that keep AA contrast.
- **Loading** shows the shape of the page (skeletons) instead of a lone spinner, and respects the phone's "remove animations" setting.
- Tap targets are at least 48 dp; the main button is 52 dp.
- The native launch screen uses the sign-in background with the Klan logo, so there is no white flash before the app draws.

### Brand
Colours come from the Klan Logistics brand theme: purple `#522870` (primary) and cyan `#00BDFD` (accent). Cyan is never used behind text, because white on cyan fails WCAG contrast.

---

## API observations

| Observation | How the app handles it |
|---|---|
| `/me/performance` rejects `from`/`to` (400) | Only records are filtered by date |
| Refresh tokens are single-use, and reuse ends the session | Single-flight refresh, token saved before use |
| Tokens: access 10 min (`expires_in: 600`), session 4 days from sign-in (`refresh_expires_in: 345600`), treated as an absolute limit | Access token refreshed silently 30 s early; session end time stored and not extended by refreshes; data kept readable after it, then the driver signs in again |
| No CORS headers (`OPTIONS` → 405, no `Access-Control-Allow-Origin`) | No web build; native platforms only |
| Dates are shifted per driver | Date picker limited to the driver's `period`; "today" is never used |
| A delivery's `score` has no documented unit or range | Shown as a plain number ("Score 0.5"), not as a percentage |
| Records' `meta.total` is not marked as required | When missing, a full page is taken to mean there may be more |
| Times of day (`clock_in`, `time`) are plain `HH:MM` strings | Shown as given: they are already on Kampala's clock |
| A failed sign-in never says which field is wrong: a username that doesn't exist gets exactly the same answer as any other failed sign-in, `401 invalid_credentials`, "The username or password is not correct." The driver can't tell whether to fix the username or the password | The message is shown as sent, in the error box above the fields (below). Not naming the field is common practice, since it stops anyone finding out which usernames exist, but the API gives the driver no further hint |

**Wrong username or wrong password: the same message.** Here the username doesn't exist, yet the error can't say which field to check:

<img src="docs/screenshots/login_wrong_credentials.png" alt="Sign-in with a made-up username shows 'The username or password is not correct.'" width="300">

---

## Testing

| Test | What it proves |
|---|---|
| `auth_interceptor_test` | One refresh for many 401s; a rejected refresh ends the session; a refresh that fails on the network keeps it |
| `etag_and_retry_test` | 304 is served from the cache; 503 backoff; 429 `Retry-After`; one quick retry on a lost connection, then offline; gives up cleanly |
| `dashboard_cubit_test` | Offline with saved data; offline on first launch; the network fills the cache |
| `models_test` | Band tone from the API's order; `lower_is_better`; nulls and unknown enum values |
| `measure_format_test` | Every unit, including fractions and `hour_of_day` |
| `records_cubit_test` | Pages through every record and stops; offline falls back to saved pages; a never-seen page fails cleanly; a date filter restarts from page 1 |
| `record_item_test` | Each of the seven record types maps correctly; odd or missing fields never crash |
| `widgets/screens_test` | Every screen on ten device sizes (320×568 to desktop, foldable and landscape) at 100%, 130% and 200% text without overflow; dark theme; offline, session-ended and empty states; sign-in validation; infinite scroll; record details; sidebar contents; the sign-out bottom sheet; switching theme in Settings; the profile showing `/me` as sent; the greeting by name only; an area opening its saved records in one frame; back returning to the scorecard; the sidebar staying open on wide screens |
| `theme_cubit_test` | The theme choice is saved and restored; a bad saved value falls back to Default |
| `records_cubit_test` (prefetch) | Page 1 of every area is warmed and then opens offline; prefetch stops at the first network failure |
| `security_and_background_test` | The encrypted cache file is unreadable without its key and reads back with it; a file the key can't open is dropped, not fatal; the 256-bit key is made once and kept; signing out keeps the key; refresh uses the token a background run rotated; the background refresh fills the cache with the Score Card and page 1 of each area's records, does not retry because of a records failure, does nothing while the app is open or signed out, and asks to retry when offline; the four ISRG roots load as the only trust |
| `widgets/connection_alert_test` | *You are offline* at launch and on losing the connection, *Connection restored* then gone, never covering content, fits at 200% text |
| `widgets/scroll_reveal_test` | Cards on screen show on the first frame; a card brought into view by one jump or a drag is revealed |
| `dashboard_cubit_test` (reconnect) | The Score Card refreshes by itself when the connection comes back |
| `connection_monitor_test` | A stale "still connected" event (seen on Android when airplane mode turns on) is corrected by a re-check 1.5 s later; cancelling stops the re-check |
| `words_test` | API codes read as words (`tank_balance` → *Tank balance*); fuel and safety record titles use them |

## CI/CD

- **`ci.yml`** (push/PR): checks generated code is up to date, formatting, `analyze --fatal-infos`, tests with a coverage summary.
- **`release.yml`** (tag `v*.*.*`): tests, signs with the release key from Secrets, builds one obfuscated APK for every phone (32-bit and 64-bit ARM), verifies its signature with `apksigner`, publishes it as the only asset of a GitHub Release (GitHub shows its SHA-256; the release notes say how to check it), and uploads the debug symbols and Dart obfuscation map to Sentry (when the Sentry secrets are set).

Setting up signing (once). Keep the keystore outside the repository; `*.jks` is also git-ignored:

```bash
keytool -genkey -v -keystore ~/keys/driver_scorecard-release.jks -keyalg RSA -keysize 4096 -validity 10000 -alias driver_scorecard
base64 -i ~/keys/driver_scorecard-release.jks | gh secret set ANDROID_KEYSTORE_BASE64
```

Secrets: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`. Optional, for crash reporting: `SENTRY_DSN`, `SENTRY_AUTH_TOKEN`, `SENTRY_ORG`, `SENTRY_PROJECT`.

Release: `git tag v1.0.0 && git push origin v1.0.0`.

---

## With more time

- Luganda and Swahili translations (strings are plain and short, ready for `intl`)
- Trends: compare this period with the last, once the API offers past periods
- Move to a WorkManager plugin built with Kotlin built into the Android Gradle Plugin once one is released, to drop the KGP build warning
- Upload the R8 mapping to Sentry as well, so Java/Kotlin frames in native crashes are readable
- A written process for rotating the pinned roots before Let's Encrypt changes them, plus a remote kill switch for pinning
- Measure start-up on a real low-end phone in CI (Firebase Test Lab) and keep a budget for it; the emulator numbers are too noisy to trust
- Cap the records cache (oldest pages first) for drivers with very long histories
- Play Store internal testing track; iOS background refresh with `BGTaskScheduler` and an iOS build
