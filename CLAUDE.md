# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Wolt-style delivery platform for the Israeli market. Four Flutter apps sharing two packages, backed by Supabase (PostgreSQL, Auth, Realtime, Edge Functions). Hebrew RTL UI throughout. No backend server — only Supabase (DB, Auth, Edge Functions). Migrations are applied via Supabase MCP (apply_migration / execute_sql), Dashboard SQL Editor, or supabase db push.

## Build & Run Commands

```bash
# Analyze (lint) — run on each app/package individually
flutter analyze apps/customer_app
flutter analyze apps/partner_app
flutter analyze apps/courier_app
flutter analyze apps/admin_app
flutter analyze packages/delivery_ui

# Build iOS (CI, no codesign)
cd apps/customer_app && flutter build ios --no-codesign

# Run locally (loads Supabase creds from backend/.env automatically)
./scripts/run_customer.sh    # customer on Chrome
./scripts/run_partner.sh
./scripts/run_courier.sh
./scripts/run_admin.sh

# Run manually with env vars
cd apps/customer_app && flutter run -d chrome \
  --dart-define=SUPABASE_URL=$SUPABASE_URL \
  --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY

# Install dependencies (each app/package separately)
cd packages/delivery_common && flutter pub get
cd packages/delivery_ui && flutter pub get
cd apps/customer_app && flutter pub get
# ... repeat for other apps

# Deploy Edge Functions (requires supabase CLI + login)
./scripts/deploy-edge-functions.sh

# Apply a migration (Supabase only – no backend)
# Option A: Supabase MCP — apply_migration (name: snake_case, query: file contents) or execute_sql
# Option B: Supabase Dashboard → SQL Editor: open the .sql file, paste, Run.
# Option C: supabase link && supabase db push
```

**No Flutter tests exist yet.** There are no `test/` directories in apps or packages.

## Architecture

### Monorepo Structure

```
apps/
  customer_app/    — Browse restaurants, order, track delivery, loyalty
  partner_app/     — Menu editor, order management (KDS), opening hours
  courier_app/     — Available orders, online/offline toggle, background location tracking
  admin_app/       — All orders, courier assignment, status management, disputes
packages/
  delivery_common/ — Models, Supabase client, Dio client, auth helpers, strings, cache
  delivery_ui/     — Theme (Material 3), design tokens, shared widgets
supabase/
  migrations/      — PostgreSQL migrations (schema, RLS, triggers, functions). Apply via Supabase MCP, SQL Editor, or supabase db push.
  functions/       — Edge Functions (ETA, payments, promo validation)
```

### Tech Stack
- **State management**: Riverpod 3.x (`ConsumerWidget`, `ConsumerStatefulWidget`, `FutureProvider.autoDispose`)
- **Navigation**: GoRouter
- **UI**: Material 3, Google Fonts (Heebo headings, Assistant body), RTL Hebrew
- **Backend**: Supabase PostgREST + RLS + Realtime + Edge Functions (Deno)
- **Error handling**: `fpdart` Either type for critical paths; SnackBars for user-facing errors
- **Network**: Dio with interceptors for auth and retry with exponential backoff (critical for couriers in weak connectivity)
- **Themes**: customer=green, courier=orange, admin=indigo, partner=green

### Data Flow
- All DB access via Supabase client with RLS enforced — never raw SQL from Flutter
- Checkout goes through `create_order_from_cart` RPC (server-side price calculation, prevents client manipulation)
- Payments via `sign-payment-request` Edge Function (Hyp integration) — never client-side card handling
- Auto-assignment of couriers via DB trigger (`trg_order_auto_assign`) when order reaches READY_FOR_PICKUP
- Courier location tracked in background via `flutter_foreground_task`, written to both `courier_locations` and `profiles.last_lat/lng`

### Order Status Machine
```
CREATED → CONFIRMED → PREPARING → READY_FOR_PICKUP → OUT_FOR_DELIVERY → DELIVERED
       ↘ REJECTED                                                     ↗ CANCELLED
```
Do not skip or reorder states. Terminal states: DELIVERED, REJECTED, CANCELLED.

### Key Models (delivery_common/models.dart)
Profile, Restaurant (with `openingHours` JSONB and `isCurrentlyOpen` getter), MenuItem (with modifiers JSONB), Order, OrderItem, CourierLocation, PromoCode, OrderReview, UserAddress, Dispute

### Clean Architecture
New complex features should follow Domain (entities, use cases) / Data (repositories, data sources) / Presentation (screens, widgets) layers. Adopt gradually — existing screens don't all follow this pattern yet.

## Code Conventions

- **RTL-first**: Use `EdgeInsetsDirectional`, `AlignmentDirectional`, `Directionality` — never absolute Left/Right
- **ShaderMask exception**: In paint callbacks (`shaderCallback`, `CustomPaint.paint`) use `Alignment` not `AlignmentDirectional` — no `Directionality` available in paint context. Shimmer/gradient effects don't need to flip for RTL.
- **Accessibility**: Minimum 48×48 dp touch targets; Hebrew `semanticLabel` on all interactive icons
- **Async safety**: Use `context.mounted` (not `mounted`) after async gaps in StatefulWidget
- **Lint rules**: Always wrap `if` bodies in `{}` (`curly_braces_in_flow_control_structures`)
- **DropdownButtonFormField**: Use `initialValue` not `value` (deprecated since Flutter 3.33)
- **Error handling**: Never use silent `catch (_) {}` — show SnackBar or at minimum `debugPrint`
- **Type safety**: Avoid `dynamic`/`any` unless explicitly required
- **Dartdoc**: Required on functions that handle payment or financial data
- **Performance**: Run heavy work (large menu JSON parsing, financial calculations) in `Isolate.run` to avoid UI jank
- **Riverpod**: `ref.invalidate()` to refresh after mutations; `FutureProvider.autoDispose` for screen-level data
- **PostgREST**: `.select('nonexistent_column')` causes the entire query to fail — verify column exists before adding to select
- **Layout**: An `InkWell` (or any widget) containing `Row > Expanded` must itself be wrapped in `Expanded` when inside another `Row`

## Supabase & Migrations

- **Project ref**: `sxbqadziceeivwsttbjr`
- Migrations in `supabase/migrations/` — naming: `YYYYMMDD00000N_description.sql`
- **Apply migrations:** Supabase MCP (`apply_migration` / `execute_sql`), Dashboard SQL Editor, or `supabase db push`
- Always use `IF NOT EXISTS` / `CREATE OR REPLACE` for idempotent migrations
- Never edit already-applied migrations; create new ones
- `SECURITY DEFINER` + `SET search_path = public` on functions that bypass RLS
- Edge Functions with `verify_jwt = false` in `supabase/config.toml` for public endpoints (ETA functions)
- `config.toml`: `project_id` must be at top level (not under `[project]` section)
- JSONB pattern: use for flexible structures (opening hours, modifiers) rather than junction tables

## Environment Variables

Passed to Flutter apps via `--dart-define`:
- `SUPABASE_URL` — Supabase project URL
- `SUPABASE_ANON_KEY` — Supabase anonymous key
- `SENTRY_DSN` — (optional) Sentry error tracking
- `BACKEND_URL` — (optional) Node backend URL

Stored in `backend/.env`:
- `DATABASE_URL` — PostgreSQL connection string
- `SUPABASE_SERVICE_ROLE_KEY` — admin access (never expose to client)
