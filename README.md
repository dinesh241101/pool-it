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
