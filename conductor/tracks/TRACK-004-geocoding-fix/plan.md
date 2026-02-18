# TRACK-004 Execution Plan: Geocoding Fix — Nominatim → Here API

## Pre-Analysis Findings

Read all affected files before writing this plan. Key findings:

- `map_location_picker_screen.dart`: `_reverseGeocode` uses `dart:io` `HttpClient` directly. It sets a `User-Agent` header via `HttpHeaders.userAgentHeader`. The Here API does not require this — the `import 'dart:io'` stays (needed for `HttpClient`) but `HttpHeaders` import usage must be verified (it's only used for the User-Agent — if removed, the import can be narrowed or the `dart:io` import kept as-is since `HttpClient` lives there too).
- `dart:io` is used for both `HttpClient` and `HttpHeaders` — after removing the `HttpHeaders.userAgentHeader` call, `HttpHeaders` reference disappears but `dart:io` import remains (needed for `HttpClient`). No import change needed.
- `String.fromEnvironment` is a compile-time constant — declare `const _hereApiKey = String.fromEnvironment('HERE_API_KEY', defaultValue: '');` at file top level (outside any class). This is evaluated at build time when `--dart-define=HERE_API_KEY=xxx` is passed.
- `scripts/run_customer.sh`: Currently loads `SUPABASE_URL` and `SUPABASE_ANON_KEY` from `backend/.env`. The `HERE_API_KEY` follows the same pattern. `EXTRA_DEFINES` variable already exists for optional defines — extend it with `HERE_API_KEY` if set.
- `backend/.env`: Not directly readable in sandbox (credentials), but the pattern is clear from the run script.
- `.firstOrNull` is available in Dart 3.x (dart:core `List` extension) — no import needed.
- The `request.close()` returns a `Future<HttpClientResponse>`. Adding `.timeout()` requires wrapping: `final response = await request.close().timeout(const Duration(seconds: 5));` — if timeout throws `TimeoutException`, it's caught by the existing `catch (e)` block (no additional import needed, `dart:async` TimeoutException is raised but caught generically).
- No new pubspec dependencies required.
- **Migration note**: After this change, the Nominatim URL `nominatim.openstreetmap.org` will no longer be called from the app. The `userAgentPackageName` in `TileLayer` is unaffected (that's for OSM tile display, not geocoding).

---

## Phase 1 — Lint Baseline

- [x] Run `flutter analyze apps/customer_app` — confirm 0 issues before making changes <!-- baseline: 0 issues -->

---

## Phase 2 — Replace Nominatim with Here API

**Target file**: `apps/customer_app/lib/screens/map_location_picker_screen.dart`

- [x] Add top-level constant (before the class declaration): `const _hereApiKey = String.fromEnvironment('HERE_API_KEY', defaultValue: '');` <!-- 238b2f8 -->
- [x] In `_reverseGeocode(LatLng latLng)`: replace the entire try body with: <!-- 238b2f8 -->
  ```dart
  // Graceful degradation when API key is not configured
  if (_hereApiKey.isEmpty) {
    setState(() {
      _address =
          '${latLng.latitude.toStringAsFixed(5)}, '
          '${latLng.longitude.toStringAsFixed(5)}';
      _loading = false;
    });
    return;
  }

  final uri = Uri.parse(
    'https://revgeocode.search.hereapi.com/v1/revgeocode'
    '?at=${latLng.latitude},${latLng.longitude}'
    '&lang=he'
    '&apiKey=$_hereApiKey',
  );
  final client = HttpClient();
  final request = await client.getUrl(uri);
  final response = await request.close().timeout(const Duration(seconds: 5));
  final body = await response.transform(utf8.decoder).join();
  client.close();

  if (!context.mounted) return;

  final json = jsonDecode(body) as Map<String, dynamic>?;
  final items = json?['items'] as List?;
  final title = items?.firstOrNull?['title'] as String?;

  setState(() {
    _address = title ??
        '${latLng.latitude.toStringAsFixed(5)}, '
            '${latLng.longitude.toStringAsFixed(5)}';
    _loading = false;
  });
  ```
- [x] Remove the Nominatim User-Agent header line: `request.headers.set(HttpHeaders.userAgentHeader, 'DeliveryApp/1.0 (israel-delivery-platform)');` — delete this line only. Keep `import 'dart:io'` (still needed for `HttpClient`). <!-- 238b2f8 -->
- [x] Verify `catch (e)` block remains unchanged — it already handles all errors gracefully (debugPrint + fallback to raw coordinates). <!-- 238b2f8 -->
- [x] Run `flutter analyze apps/customer_app` — fix any issues <!-- 0 issues -->

---

## Phase 3 — Dev Script Update

**Target file**: `scripts/run_customer.sh`

- [x] In the `backend/.env` loading block (the `while IFS= read -r line` loop), add a branch for `HERE_API_KEY`: <!-- c98ad5b -->
  ```bash
  elif [[ $line =~ ^HERE_API_KEY=(.*)$ ]]; then
    export HERE_API_KEY="${BASH_REMATCH[1]//\"}"
  fi
  ```
  (Insert after the `SUPABASE_ANON_KEY` branch, before the `done` line)
- [x] Modify the `EXTRA_DEFINES` section to also include `HERE_API_KEY` when set: <!-- c98ad5b -->
  Replace:
  ```bash
  EXTRA_DEFINES=""
  [ -n "$BACKEND_URL" ] && EXTRA_DEFINES="--dart-define=BACKEND_URL=$BACKEND_URL"
  ```
  With:
  ```bash
  EXTRA_DEFINES=""
  [ -n "$BACKEND_URL" ] && EXTRA_DEFINES="$EXTRA_DEFINES --dart-define=BACKEND_URL=$BACKEND_URL"
  [ -n "$HERE_API_KEY" ] && EXTRA_DEFINES="$EXTRA_DEFINES --dart-define=HERE_API_KEY=$HERE_API_KEY"
  ```
  Note: the initial `EXTRA_DEFINES=""` initialization and trailing `$EXTRA_DEFINES` in the flutter run command remain — no change to the flutter run invocation itself.

---

## Phase 4 — Document Key + Backend Env Placeholder

**Target file**: `CREDENTIALS.md`

- [x] Add a section "## Here Geocoding API" documenting: <!-- 400607b -->
  - Purpose: reverse geocoding in MapLocationPickerScreen
  - Registration: https://developer.here.com (free tier: 250K req/month)
  - How to set: add `HERE_API_KEY=your_key_here` to `backend/.env`
  - What happens without key: app shows raw coordinates (graceful degradation)

**Target file**: `backend/.env` — note: since this file has credentials we cannot read it, the user should add the placeholder manually. Instead, add a comment to `CREDENTIALS.md` telling the user to add `HERE_API_KEY=` to their `backend/.env`.

---

## Phase 5 — Final Lint + Evaluation

- [x] Run `flutter analyze apps/customer_app` — confirm 0 issues <!-- 0 issues -->
- [x] Verify success criteria:
  - [x] 1. `flutter analyze apps/customer_app` → 0 issues ✓
  - [x] 2. `_reverseGeocode` calls `revgeocode.search.hereapi.com`, not `nominatim.openstreetmap.org` ✓
  - [x] 3. `_hereApiKey` constant declared using `String.fromEnvironment` ✓
  - [x] 4. `scripts/run_customer.sh` passes `HERE_API_KEY` dart-define when env var is set ✓
  - [x] 5. Empty `HERE_API_KEY` gracefully shows raw coordinates (no crash, no error SnackBar) ✓
  - [x] 6. `CREDENTIALS.md` has Here API key documentation ✓
  - [x] 7. No Nominatim User-Agent header in code ✓
  - [x] 8. No regressions to TRACK-003 map picker flow ✓ (only _reverseGeocode changed; map, pin, confirm, GPS, debounce untouched)

---

## Critical Implementation Notes

- **`const` at top-level**: `const _hereApiKey = String.fromEnvironment('HERE_API_KEY', defaultValue: '');` must be a top-level `const` (not inside a class or method) to be a valid compile-time constant.
- **`firstOrNull` availability**: Available on `Iterable` via `dart:core` in Dart 3.x — no import needed.
- **`client.close()`**: Call in the try block BEFORE checking `context.mounted` to avoid resource leak. If `context.mounted` is false, we still close the client and return.
- **`TimeoutException`**: Caught by existing `catch (e)` — no special handling needed.
- **RTL**: No UI changes in this track — no RTL considerations.
- **No `backend/.env` edit**: The actual `.env` file with real credentials is not edited by the executor. The user adds `HERE_API_KEY=<their_key>` to `backend/.env` manually after reading `CREDENTIALS.md`.
