# TRACK-003: Map Location Picker — Drop a Pin on the Map

## Goal

Allow customers to select their delivery address by dropping a pin on an interactive map, instead of only typing a manual address or using GPS auto-detect.

## Context

- **Customer app** — cart_screen.dart address section
- **Stack**: FlutterMap + OpenStreetMap tiles (already used in order_track_screen.dart for courier tracking)
- **Geocoding**: Nominatim reverse geocoding (already used in location_service.dart for GPS detect)
- **No backend changes** — coordinates and address text saved the same way as existing address flow
- **RTL Hebrew UI** throughout

## User Flow

**Current flow (cart_screen.dart address section):**
1. GPS auto-detect → shows address text
2. Manual text field for custom address

**New flow (addition, not replacement):**
1. GPS auto-detect → shows address text  *(unchanged)*
2. **[NEW] "בחר על המפה" button** → opens `MapLocationPickerScreen`
3. User sees map centered on current location
4. User drags the map (pin stays centered) — or taps to drop pin
5. Address text auto-updates via reverse geocoding as pin moves (debounced 500ms)
6. User taps "אישור" → address + lat/lng saved → returns to cart
7. Manual text field still available as fallback  *(unchanged)*

## Requirements

### R1 — Map Location Picker Screen (new file)
**File**: `apps/customer_app/lib/screens/map_location_picker_screen.dart`

**UI structure:**
```
Scaffold
├── AppBar: "בחר מיקום" + close button
├── Stack
│   ├── FlutterMap (full screen)
│   │   ├── TileLayer (OSM)
│   │   └── MarkerLayer: single center pin (static, always centered)
│   ├── Center: pin icon (pinned to screen center, not map) — `Icon(Icons.location_pin, size: 48, color: primaryGreen)`
│   ├── PositionedDirectional(bottom): address display card
│   │   ├── Loading spinner OR address text (from reverse geocoding)
│   │   └── "אישור — [address]" FilledButton
│   └── PositionedDirectional(top-end): "My Location" FAB
```

**Map interaction:**
- Map starts centered on: `deliveryLocationProvider` lat/lng, OR last known location, OR Tel Aviv (32.0853, 34.7818) as fallback
- `MapController` tracks camera position
- `onPositionChanged` callback → debounce 500ms → call `_reverseGeocode(lat, lng)`
- Reverse geocoding: `GET https://nominatim.openstreetmap.org/reverse?lat={lat}&lon={lon}&format=json&accept-language=he`
- Parse `display_name` from response → show as address text
- "My Location" FAB: call GPS, animate map to user location

**State:**
- `_currentLatLng` — current center of map
- `_address` — reverse-geocoded address string (null while loading)
- `_loading` — bool for geocoding in progress
- `MapController _mapController`
- `Timer? _debounce` — 500ms debounce for geocoding calls

**Return value:**
- `Navigator.pop(context, MapPickResult(address: _address, lat: lat, lng: lng))`
- `MapPickResult` is a simple data class

### R2 — MapPickResult Data Class
**File**: same file or separate `map_pick_result.dart` — small class:
```dart
class MapPickResult {
  final String address;
  final double lat;
  final double lng;
}
```

### R3 — Cart Screen Integration
**File**: `apps/customer_app/lib/screens/cart_screen.dart`

In `_buildAddressSection`:
- Add a "בחר על המפה" `OutlinedButton.icon(Icons.map)` below the address display
- On tap: `final result = await context.push<MapPickResult>('/map-picker')`
- If result != null: update `_manualAddress = result.address`, store lat/lng in local state (`_pickedLat`, `_pickedLng`)
- Show the picked address in the address display
- Pass lat/lng to `fetchPreCheckoutEta()` call (if currently using manual address, use picked coords)

### R4 — GoRouter Route
**File**: `apps/customer_app/lib/app_router.dart`

Add route: `GoRoute(path: '/map-picker', builder: (_, __) => const MapLocationPickerScreen())`

### R5 — Nominatim Rate Limiting & User Agent
Nominatim usage policy requires a User-Agent header. Add to the reverse geocoding HTTP call:
```
headers: {'User-Agent': 'DeliveryApp/1.0 (israel-delivery-platform)'}
```
Add a minimum 1 second between geocoding calls (the debounce handles this).

## Out of Scope

- Saved addresses — the picked address is only for the current order (not saved to `user_addresses`)
- Search/autocomplete on the map (type an address to jump) — future track
- Custom map tiles / paid map service — use existing OSM

## Success Criteria

1. `flutter analyze apps/customer_app` → 0 issues
2. "בחר על המפה" button visible in cart screen address section
3. Tapping it opens a full-screen map centered on current GPS location
4. Dragging map updates address text (with 500ms debounce)
5. Tapping "אישור" returns address to cart and uses it for ETA
6. "My Location" FAB re-centers map to GPS
7. All RTL/Hebrew conventions maintained
8. No regressions in cart checkout flow
