# AGENTS.md

## Cursor Cloud specific instructions

### Overview

Wolt-style food delivery platform for the Israeli market. Four Flutter web apps (customer, partner, courier, admin) sharing two packages (`delivery_common`, `delivery_ui`), backed by hosted Supabase. Hebrew RTL UI throughout.

### Flutter SDK

Flutter 3.41.2 (Dart 3.11.0) is installed at `/home/ubuntu/flutter/bin`. The PATH is configured in `~/.bashrc`. If `flutter` is not found, run:
```
export PATH="/home/ubuntu/flutter/bin:$PATH"
```

### Running apps

All apps target Chrome for web development. Each has a run script in `scripts/`:
- `./scripts/run_customer.sh` (port 8080)
- `./scripts/run_partner.sh`
- `./scripts/run_courier.sh`
- `./scripts/run_admin.sh`

These scripts load `SUPABASE_URL` and `SUPABASE_ANON_KEY` from `backend/.env`. If that file is missing, set the env vars directly or pass `--dart-define` flags. See `CLAUDE.md` for manual run commands.

**Gotcha**: The `backend/.env` file is gitignored and does not exist in the repo. You must create it from `backend/.env.example` or set `SUPABASE_URL` and `SUPABASE_ANON_KEY` environment variables before running any app.

### Dependency installation order

Packages must be resolved before apps (path dependencies):
1. `packages/delivery_common` then `packages/delivery_ui`
2. Then the four apps in `apps/`

### Lint / Analyze

```
flutter analyze apps/customer_app
flutter analyze apps/partner_app
flutter analyze apps/courier_app
flutter analyze apps/admin_app
flutter analyze packages/delivery_ui
```

All five targets should pass with zero issues.

### Tests

No automated tests exist yet (`test/` directories are absent).

### Supabase credentials

The project uses a Supabase publishable key (`sb_publishable_...`, 46 chars). This newer key format works for Auth but **not** for the PostgREST Data API. The `supabase_flutter` SDK handles this transparently for normal app operations.

A test user exists: `testflow-1771159396720@gmail.com` / `TestPass123!` (confirmed working).

The Supabase project has `mailer_autoconfirm: false` — new signups require email confirmation. Use existing test accounts or the Supabase Dashboard to confirm new users.

### Key caveats

- **Compile-time `--dart-define`**: The app uses `String.fromEnvironment` for Supabase creds. These are compile-time constants — changing env vars requires killing the dev server and restarting (hot reload does **not** pick up new values).
- **Browser cache after restart**: After restarting the dev server with new `--dart-define` values, hard-refresh the browser (`Ctrl+Shift+R`) to load the freshly compiled JS. Stale cached JS will still contain the old values.
- `flutter run -d web-server` starts a headless web server (no browser launch); use `-d chrome` to auto-launch Chrome.
- The Node.js `backend/` is legacy/optional. The Flutter apps connect directly to hosted Supabase.
- Google Fonts are fetched at runtime over the network; first load may be slow.
