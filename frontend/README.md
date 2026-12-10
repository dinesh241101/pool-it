# Pool-It Flutter app

Pool-It Flutter app. Authentication uses Google (Firebase Auth) as the primary
option and WhatsApp OTP as an alternative. Google handles both first-time
sign-up and returning sign-in.

## Firebase / Google sign-up setup

The Firebase project (`pool-it-ee50d`) is already wired up:

- `android/app/google-services.json` registers the Android app
  (`com.example.ridemate.ridemate`) with Firebase.
- `lib/firebase_options.dart` falls back to the same public project config
  (API key, project ID, sender ID, storage bucket, Android app ID), so it can
  be overridden with `--dart-define` when needed.
- Google sign-up uses Firebase Auth and then exchanges the Firebase ID token
  with the backend (`POST /auth/firebase`) for a Supabase session, so the
  existing profile/RLS data keeps working.

One manual step is still required in the Firebase / Google Cloud console:

1. Enable **Authentication > Sign-in method > Google**.
2. Create a **Web** OAuth client in Google Cloud Console for this project.
3. Register the Android signing certificate SHA-1/SHA-256 in Firebase
   (Project settings > Your apps > Android). Both debug and release keystores
   need to be registered, or Google sign-in fails on release builds.
4. Build with the Web OAuth client ID as `GOOGLE_WEB_CLIENT_ID` (required as
   `serverClientId` on Android to obtain an ID token):

```bash
flutter run \
  --dart-define=GOOGLE_WEB_CLIENT_ID=YOUR_WEB_CLIENT_ID.apps.googleusercontent.com
```

All Firebase values can be overridden at build time:

```bash
flutter run \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
  --dart-define=FIREBASE_ANDROID_APP_ID=... \
  --dart-define=FIREBASE_IOS_APP_ID=... \
  --dart-define=GOOGLE_WEB_CLIENT_ID=... \
  --dart-define=GOOGLE_IOS_CLIENT_ID=...
```

For iOS, add the reversed client ID URL scheme to `ios/Runner/Info.plist`
(`CFBundleURLTypes` > `CFBundleURLSchemes`).

Google sign-in is optional at runtime: if Firebase is not configured, or
initialization fails, the app keeps running, the Google button reports the
problem, and phone OTP continues to work.

The backend must also have Firebase Admin credentials configured (see
`backend/.env.example`).

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
