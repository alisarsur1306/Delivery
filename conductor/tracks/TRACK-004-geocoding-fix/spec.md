# TRACK-004: Geocoding Fix — Nominatim → Here API

## Goal

Replace Nominatim reverse geocoding (OpenStreetMap) in the map location picker with Here Geocoding API. Nominatim prohibits commercial use and enforces a 1 req/sec rate limit. Here API has a free tier of 250K requests/month, permits commercial use, and has no per-second rate limit.

## Context

- **Affected app**: customer_app only
- **Affected file**: `apps/customer_app/lib/screens/map_location_picker_screen.dart`
- **Current state**: TRACK-003 implemented `MapLocationPickerScreen` using Nominatim. The screen, routing, and cart integration are all complete — only the geocoding HTTP call needs to change.
- **No new packages**: Use existing `dart:io` `HttpClient` (same as current implementation)
- **API key distribution**: `String.fromEnvironment('HERE_API_KEY')` at build time, loaded from `backend/.env` in dev scripts

## Here Geocoding API

### Reverse Geocoding Endpoint
```
GET https://revgeocode.search.hereapi.com/v1/revgeocode
    ?at={lat},{lng}
    &lang=he
    &apiKey={HERE_API_KEY}
```

### Response Structure
```json
{
  "items": [
    {
      "title": "58 Hayarkon Street, Tel Aviv-Yafo, 6343222, Israel",
      "address": {
        "label": "58 Hayarkon Street, Tel Aviv-Yafo, 6343222, Israel"
      }
    }
  ]
}
```

Parse: `(json?['items'] as List?)?.firstOrNull?['title'] as String?`

### Rate Limits (Here Free Tier)
- 250,000 requests/month — sufficient for early growth
- No per-second rate limit — the existing 500ms debounce is adequate
- No User-Agent requirement (commercial API, key-authenticated)

## Requirements

### R1 — Replace Nominatim Call in `MapLocationPickerScreen`
**File**: `apps/customer_app/lib/screens/map_location_picker_screen.dart`

Replace the `_reverseGeocode` method:
- **URL**: `https://revgeocode.search.hereapi.com/v1/revgeocode?at={lat},{lng}&lang=he&apiKey={key}`
- **No User-Agent header required** (remove the current Nominatim User-Agent header)
- **API key**: `const String.fromEnvironment('HERE_API_KEY', defaultValue: '')` — declared as a top-level `const` in the file
- **Graceful degradation**: if `_hereApiKey.isEmpty`, skip the HTTP call and set `_address` to raw coordinates `'${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}'` (same as current error fallback)
- **JSON parsing**: `(json?['items'] as List?)?.firstOrNull?['title'] as String?`
- **Timeout**: Add 5-second timeout to the request: `request.close().timeout(const Duration(seconds: 5))`
- **Error handling**: Same pattern as current — log with `debugPrint`, fallback to raw coordinates
- Remove `dart:io` `HttpHeaders` import if no longer needed (User-Agent header removal)

### R2 — Dev Script: Load `HERE_API_KEY`
**File**: `scripts/run_customer.sh`

Add `HERE_API_KEY` to the env-loading block (same pattern as `SUPABASE_URL`):
- Read from `backend/.env` if `HERE_API_KEY` env var is not already set
- Pass as `--dart-define=HERE_API_KEY=$HERE_API_KEY` in the flutter run command
- If `HERE_API_KEY` is empty/unset, the app degrades gracefully (shows raw coordinates) — do NOT exit with error

### R3 — Document in `CREDENTIALS.md`
Add a section documenting:
- Here API key source (https://developer.here.com — free tier)
- How to set `HERE_API_KEY` in `backend/.env`
- What happens without the key (graceful degradation)

### R4 — Document in `backend/.env` pattern
Add `HERE_API_KEY=` line to the `.env` file as an empty placeholder (with comment). The actual value is set by the developer. Do not commit the real key.

## Out of Scope

- Discovery ETA / pre-checkout ETA endpoints — those use a different geocoding path (server-side in Edge Functions)
- Forward geocoding / address search / autocomplete
- Changing the map tile provider (continue using OSM tiles — display-only, ToS-compliant)
- Changing the debounce timing (500ms is adequate)
- Other apps (partner, courier, admin have no user-facing map location picker)

## Success Criteria

1. `flutter analyze apps/customer_app` → 0 issues
2. `_reverseGeocode` calls Here API, not Nominatim
3. Here API key read from `String.fromEnvironment('HERE_API_KEY')`
4. `scripts/run_customer.sh` passes `HERE_API_KEY` dart-define when set in env
5. App gracefully shows raw coordinates when `HERE_API_KEY` is empty
6. No regressions: map drag + address update + "אישור" → returns to cart correctly
7. `CREDENTIALS.md` documents the new key
