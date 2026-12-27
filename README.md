# VERZU Messenger

Cross-platform messenger built with Flutter for Android and iOS. Desktop targets are planned.

## Current milestone
- Flutter UI foundation with dark graphite / violet VERZU branding.
- Email/password registration and sign-in via Supabase Auth.
- Dedicated PostgreSQL schema and Row Level Security policies for profiles, conversations, members, and messages.
- Local demo mode remains available when Supabase build settings are not supplied.

## Supabase setup
1. Create a **separate Supabase project** for VERZU Messenger. Do not reuse the unrelated `verzu-music` project.
2. Open the new project's SQL Editor and run `supabase/migrations/0001_initial_schema.sql`.
3. Copy the Project URL and publishable key from the project's Connect panel.
4. Run the app with build-time values:

```bash
flutter pub get
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

For release builds, pass the same values through your build pipeline. Never put a Supabase service-role/secret key in a mobile app or GitHub.

## Platforms
Flutter supports Android and iOS from this codebase. iOS builds and signing require macOS with Xcode. Windows/macOS/Linux desktop targets can be enabled later.

## Important
The current sign-in flow is real when configured with a Supabase project. The chat list and message screen are still demo UI; live cross-device messaging is the next implementation milestone. Enable email confirmation and configure Auth redirect URLs before public testing.
