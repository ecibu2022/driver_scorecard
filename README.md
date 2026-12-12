# Driver Scorecard

An offline-first Android app (Flutter) that shows a Klan Logistics driver how they are performing against the targets the business sets for them.

> Drivers use low-cost phones on poor or no network. The app is built for that: it opens instantly from saved data, refreshes in the background, uses ETags so an unchanged scorecard costs almost no data, and keeps working when the signal drops or the session ends.

**Install:** grab the latest APK from [Releases](../../releases) (built and signed by this repo's CI).

<!-- TODO: screenshots + GIF (offline mode, unstable endpoint) -->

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
| Linux | Builds in CI | Needs `libsecret-1-dev`, `libgtk-3-dev`, `ninja-build` |
| Web | **Not supported** | The API sends no CORS headers (a preflight `OPTIONS` returns 405), so browsers block every call. It would also need drift's WASM setup, and browser storage is weaker for tokens. |

```bash
flutter run -d macos        # or windows / linux / an iOS simulator
```

```bash
flutter pub get
flutter run                       # debug, against the test API
flutter test                      # unit, bloc and interceptor tests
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

---

## Architecture

```
lib/
  core/
    auth/        SessionManager (tokens, single-flight refresh), SecureVault (Keystore)
    network/     Dio client + AuthInterceptor, EtagInterceptor, RetryInterceptor, ApiFailure
    db/          drift (SQLite) response cache
    format/      unit formatting, Kampala time
    theme/       Klan brand colours
  features/
    auth/        sign-in, AuthCubit
    dashboard/   models, DashboardRepository (cache first), DashboardCubit, UI
```

**Request pipeline:** `AuthInterceptor → EtagInterceptor → RetryInterceptor → network`, with a drift cache underneath.

**Data flow:** the dashboard emits the cached snapshot from disk immediately, then refreshes. A failed refresh keeps the snapshot and shows why (offline, slow network, server down, session ended) with a retry.

---

## Decisions and why

### Offline and unreliable networks
- **Cache first.** Every successful GET is stored in SQLite (drift) with its ETag. The app shows saved data straight away and refreshes in the background.
- **ETags / 304.** Every GET sends `If-None-Match`. A 304 is served from the cache. This saves a lot of data on a slow, metered connection.
- **Two timestamps.** "Data as of" (the server's `data_as_of`) and "Updated on this phone" are shown separately, so old data never looks current.
- **Retries:** only GETs, only for timeouts, 503 and 429. Exponential backoff with jitter. 429 waits for `Retry-After` (up to 30 s). A plain "no connection" error **fails fast** so the cached data shows at once instead of after a spinner.
- **Timeouts:** 10 s to connect, 20 s to receive.

### Sessions and tokens
- The **access token** is kept in memory only. The **refresh token** and the session's end time are stored in the Android Keystore (`flutter_secure_storage`). The password is never stored.
- **Refresh tokens rotate, and reusing one ends the session.** Only one refresh can run at a time: concurrent 401s share it, then replay. The new refresh token is saved before it is used. (Test: *five concurrent 401s cause exactly one refresh*.)
- The token is refreshed ahead of time, 30 s before the access token expires.
- **A refresh that fails on the network keeps the session.** A refresh rejected with 400/401 ends it.
- **When the session ends, the driver keeps their data.** The dashboard stays readable with a "Sign in again" banner. Fresh data needs a new sign-in.
- **Sign out** calls `/auth/logout` (best effort) and wipes the tokens and the cache. Signing in also clears the cache, in case a different driver uses the phone.

### Security
- HTTPS only: a network security config with cleartext disabled.
- `allowBackup=false` and data-extraction rules keep tokens and cached driver data out of cloud backup and device transfer.
- Release builds are shrunk with R8, and Dart is obfuscated and stripped. APK size: about 16 MB (armeabi-v7a) and 19 MB (arm64-v8a), compared with 55 MB for the universal build. Low-cost phones should install the per-ABI file. Symbols are kept as a CI artifact so stack traces can still be read.
- **Certificate pinning: deliberately not done.** The API uses Let's Encrypt, which reissues the leaf certificate every 90 days, so pinning it would break the app in the field. Pinning the ISRG root keys with a backup pin is the next step. It needs an agreed rotation plan with the backend team.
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

### Brand
Colours come from the Klan Logistics brand theme: purple `#522870` (primary) and cyan `#00BDFD` (accent). Cyan is never used behind text, because white on cyan fails WCAG contrast.

---

## API observations

<!-- TODO: fill in from exploring the real data. For each: what you saw, how the app handles it. -->

| Observation | How the app handles it |
|---|---|
| `/me/performance` rejects `from`/`to` (400) | Only records are filtered by date |
| Refresh tokens are single-use, and reuse ends the session | Single-flight refresh, token saved before use |
| `refresh_expires_in` is an absolute session limit | Session end time stored; data kept readable after it |
| No CORS headers (`OPTIONS` → 405, no `Access-Control-Allow-Origin`) | No web build; native platforms only |
| … | … |

---

## Testing

| Test | What it proves |
|---|---|
| `auth_interceptor_test` | One refresh for many 401s; a rejected refresh ends the session; a refresh that fails on the network keeps it |
| `etag_and_retry_test` | 304 is served from the cache; 503 backoff; 429 `Retry-After`; no retry when offline; gives up cleanly |
| `dashboard_cubit_test` | Offline with saved data; offline on first launch; the network fills the cache |
| `models_test` | Band tone from the API's order; `lower_is_better`; nulls and unknown enum values |
| `measure_format_test` | Every unit, including fractions and `hour_of_day` |

## CI/CD

- **`ci.yml`** (push/PR): checks generated code is up to date, formatting, `analyze --fatal-infos`, tests with a coverage summary.
- **`release.yml`** (tag `v*.*.*`): tests, signs with the release key from Secrets, builds a universal APK plus per-ABI APKs (obfuscated), verifies the signature with `apksigner`, and publishes a GitHub Release with SHA-256 checksums.

Setting up signing (once):

```bash
keytool -genkey -v -keystore release.jks -keyalg RSA -keysize 4096 -validity 10000 -alias driver_scorecard
base64 -i release.jks | pbcopy   # paste into the ANDROID_KEYSTORE_BASE64 secret
```

Secrets: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.

Release: `git tag v1.0.0 && git push origin v1.0.0`.

---

## With more time

- Records screens: paged history per area with a date filter (cached per page)
- Background refresh with WorkManager when the phone has a connection
- Encrypt the cache with SQLCipher
- Certificate pinning on the ISRG roots with a backup pin
- Crash reporting (Sentry or Crashlytics) using the uploaded symbols
- Luganda and Swahili translations, and a dark theme
- Play Store internal testing track, iOS build
