# VERZU Messenger

Cross-platform messenger built with Flutter for Android and iOS. Desktop targets are planned.

## Current milestone
- Dark graphite / violet VERZU interface.
- Email/password registration and sign-in via Supabase Auth.
- Unique VERZU usernames displayed in the profile.
- Direct conversations created by username.
- Group conversations with a title and multiple VERZU username participants.
- Messages stored in PostgreSQL and delivered to open chat screens through Supabase Realtime.
- Row Level Security protects profiles, conversations, memberships, and messages.

## Supabase project
The dedicated VERZU project is already provisioned and the SQL migrations are applied:
- `supabase/migrations/0001_initial_schema.sql` — core tables, RLS, triggers, Realtime publication.
- `supabase/migrations/0002_usernames_and_direct_chats.sql` — username generation and direct-chat RPC.
- `supabase/migrations/0003_profile_relationship_and_backfill.sql` — profile relationship for chat member lookups and profile backfill.
- `supabase/migrations/0004_group_conversations.sql` — authenticated group creation by username.

The app contains the project URL and public publishable key. Start it with:

```bash
flutter pub get
flutter run
```

The publishable key is intended for client apps. Never put a Supabase service-role/secret key in a mobile app or GitHub.

## How to start a conversation
1. Create an account with email and password.
2. Open Profile and copy the displayed VERZU username.
3. Give that username to another VERZU user.
4. In Chats, tap the new-chat button and enter their username.
5. Messages are persisted in the database and synced to the other participant while the chat is open.
6. To create a group, tap the `+` button, choose `Создать группу`, enter a title, and list participant usernames separated by commas or spaces.

Email confirmation may be required depending on the Supabase Auth settings.

## Platforms and status
Flutter supports Android and iOS from this codebase. iOS builds and signing require macOS with Xcode. Windows/macOS/Linux desktop targets can be enabled later.

Live text messaging is implemented in the app code. A Flutter CI workflow runs static analysis and widget tests on pushes to main. Audio/video call buttons, contacts discovery, attachments, push notifications, message editing/deletion, and end-to-end encryption are not implemented yet. Run the GitHub Actions Flutter analysis and tests before treating a build as release-ready.
