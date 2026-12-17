# pool-it

## Layout

- `frontend/` — Flutter app (`pubspec.yaml` lives here, **not** in this repo root)
- `backend/` — backend service
- `database/` — database scripts/seeds

## Building the Android app

Flutter commands must be run from the Flutter project root (`frontend/`),
where `pubspec.yaml` is. Running them from this repo root fails with
`Error: No pubspec.yaml file found.`

```bash
cd frontend
flutter pub get
flutter build apk --release   # APK: frontend/build/app/outputs/flutter-apk/app-release.apk
```

## Auth setup checklist

Google sign-in needs three things aligned:

1. Firebase console: Google sign-in provider enabled and the Android
   debug + release SHA-1/SHA-256 fingerprints registered.
2. Android build: `GOOGLE_WEB_CLIENT_ID` (Web OAuth client) passed via
   `--dart-define`; it is used as `serverClientId` to obtain an ID token.
3. Backend environment (Vercel): `FIREBASE_PROJECT_ID`,
   `FIREBASE_CLIENT_EMAIL`, `FIREBASE_PRIVATE_KEY` (or
   `GOOGLE_APPLICATION_CREDENTIALS`). `firebase-admin@14` also requires the
   Node 22.x runtime (`engines.node` in `backend/package.json`).

Check the deployed backend at `GET /api/health`; the `firebase` field reports
`ready`, `not_configured` (missing service-account env vars), or
`module_load_failed` (wrong Node runtime / dependency missing).

## Database migrations

- `database/migrations/001_create_otp_requests.sql` — `otp_requests` table.
  `code` stores the plain 6-digit OTP; `code_hash` keeps the SHA-256 copy.
  **Plaintext OTP storage is a security trade-off** — use it only while
  testing/with a delivery provider you control, then move back to hash-only.
- `database/migrations/002_store_google_user.sql` — adds `email`,
  `auth_provider`, `firebase_uid` to `profiles` so Google users are stored
  in a queryable table in addition to `auth.users` metadata.

Note: the backend currently generates and verifies OTPs but does not deliver
them (WhatsApp delivery was removed in favour of client Firebase phone auth,
which is not wired up yet). Read the code from `otp_requests.code` while
testing, or add an SMS/WhatsApp provider before enabling phone login publicly.
