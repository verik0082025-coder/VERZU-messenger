# VERZU Messenger

A cross-platform messaging app for Android and iOS, with desktop support planned.

## Product direction
- Flutter client shared across Android, iOS, and desktop.
- Dark graphite interface with VERZU violet accents.
- Supabase planned for authentication, PostgreSQL data, and file storage.
- Realtime messaging and push notifications will be added in later milestones.
- WebRTC voice/video calling is planned after the messaging MVP.

## Current status
**Milestone 0 — UI foundation.** This repository currently contains the Flutter app source and a local demo interface. It does not yet send messages or provide real accounts.

## Requirements
- Flutter stable SDK
- Dart SDK compatible with Flutter

## Run
```bash
flutter pub get
flutter run
```

To generate native platform folders if needed:
```bash
flutter create --platforms=android,ios,windows .
```

## Security
Never commit Supabase service-role keys, signing keys, passwords, or other secrets. Use environment-specific configuration and keep privileged keys on the server.
