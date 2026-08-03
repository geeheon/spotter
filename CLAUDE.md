# CLAUDE.md — Spotter

Voice-first Android (Flutter) strength-training app. The repo owner is user zero. See
`SPOTTER_PROJECT_BRIEF.md` for the full brief, `BUILD_RUNBOOK.md` for the build plan, and
`DESIGN_NOTES.md` for visual/UX direction.

## Hard constraints (do not violate)
- Android only. Flutter (latest stable). No iOS/web/desktop work.
- Cost ceiling: free. Firebase Spark tier only — Firestore + Auth. NO Cloud Functions, NO server.
- The LLM is called directly from the device with a user-supplied API key (BYOK), stored encrypted
  on-device (`flutter_secure_storage`). First provider: DeepSeek (`deepseek-chat`, OpenAI-compatible,
  base URL https://api.deepseek.com) behind a `CoachingProvider` interface.
- Graceful degradation: with NO API key, the app is a full logger + rule-based coach. LLM features
  light up only when a key is present.
- Minimalism: build only what's specified. Ask before adding deps, screens, or abstractions.

## Architecture — rules first, LLM as a thin layer
- Layer A (deterministic engine): pure Dart, no I/O, unit-tested. Double-progression, rest-time
  guidance, set tempo, fatigue flags, volume, Epley 1RM. The load-bearing core — must stay correct.
  Do NOT route set-logging or weight recommendations through the LLM.
- Layer B (LLM, only when key present): weekly narrative report, free-form Q&A, program adaptation,
  low-confidence voice-transcript fallback.

## Tech choices (locked)
- State: Riverpod (`flutter_riverpod`). Charts: `fl_chart`. Voice: `speech_to_text`. Secure storage:
  `flutter_secure_storage`. HTTP: `http`. Firebase: `firebase_core`/`firebase_auth`/`cloud_firestore`
  (offline persistence ON).

## Firebase
- Project ID `spotter-f669f` (number 389755507883), Spark tier. applicationId `com.geeheon.spotter`.
- Auth: anonymous (default) + email/password. Firestore offline persistence ON.

## Data model (Firestore, under `users/{uid}/...`)
profile, equipment, exercises, programs + program_days, workouts, sets (subcollection of a workout),
weekly_reports. Rest time is DERIVED from consecutive set timestamps, not stored.

## Project layout
- `lib/models/` — data models
- `lib/engine/` — Layer A pure-Dart engine (unit tests in `test/engine/`)
- `lib/data/` — Firestore repositories + seed data
- `lib/state/` — Riverpod providers
- `lib/screens/` — UI (today, active_workout, history, settings)
- `lib/main.dart` — app entry
- `assets/library/` — bundled home/bodyweight reference library (845 exercises,
  muscle-map images, 365 Lottie animations).
- `assets/fitlib/` — bundled gym library (787 exercises, looping video demos,
  execution steps + warnings, weighted muscle data, equipment classes driving
  the my-equipment filter). Data prepared by `tools/prepare_fitlib.py`; videos
  re-encoded once via `.github/workflows/encode_media.yml`. Both libraries load
  via `lib/data/exercise_library.dart`; hand-written guides for the seeded lifts
  live in `lib/data/exercise_guides.dart`, rendered by
  `lib/widgets/exercise_info_sheet.dart`; browse/add UI in
  `lib/screens/library_screen.dart`.

## Guardrails
- Print `✅ [step]` after each major step. Stop + ask before deleting files, schema changes, or
  anything needing the owner's credentials/cost. Conventional commits (`feat`/`fix`/`test`/`chore`).
  Layer A unit tests must pass. No runaway loops — stop after 3 same-cause failures on one root
  cause. Smallest correct change; no speculative architecture.

## Commands
- Run: `flutter run` (Android emulator `Medium_Phone_API_36.1`)
- Test: `flutter test`
- Analyze: `flutter analyze`
- Release APK: `flutter build apk --release`
