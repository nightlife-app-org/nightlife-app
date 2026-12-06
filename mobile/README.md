# Nightlife mobile app

Flutter 3.50 (Dart 3.14). Dark-first design system in `lib/core/theme/`.

```
lib/
  core/       config, API client (auth + token refresh), auth state, theme tokens, shared widgets
  features/   events (Tonight, event page), venues (Explore, venue page), tickets, saved, profile, shell
  router.dart go_router with a 5-tab shell and deep-linkable detail pages
```

Run against a local API: `flutter run` (Android emulator reaches the host at 10.0.2.2). Point elsewhere with `--dart-define=API_BASE_URL=...`.

Release signing on Android reads `android/key.properties` (not committed).
