# Spotter — Build Runbook (for the 2pm autonomous session)

> Companion to `SPOTTER_PROJECT_BRIEF.md`. Read the brief first, then this. This file
> captures the locked decisions, the verified environment state, and the ordered plan so a
> fresh (multi-agent) session can execute start-to-finish without re-deriving context.

## Locked decisions (2026-06-23)
- **Distribution: sideload / emulator only.** No Play Store, no $25 fee, no AAB-for-Play, no
  Play Console work. Deliverable = a debug (or owner-signed release) **APK** the owner installs
  directly, or `flutter run`. Keep everything 100% free. (Play Store can be revisited later.)
- **Build scope: go as far as possible** in one autonomous run — **S1** (logger + Layer A +
  Firebase) → **S2** (voice) → **S3** (DeepSeek layer). Verify each layer actually runs on the
  emulator before starting the next; if a layer can't be verified, STOP at the last verified
  checkpoint and report rather than stacking unverified work.
- **Owner = user zero.** Optimise for one real lifter, minimal mid-workout friction.

## Environment (verified 2026-06-23 — all ✅ unless noted)
- Flutter 3.41.2 / Dart 3.11.0 (stable)
- Android SDK 36.1.0, licenses accepted
- Android emulator: `Medium_Phone_API_36.1` → launch with
  `flutter emulators --launch Medium_Phone_API_36.1`
- git 2.47, gh 2.88, Node 22.11
- Visual Studio absent → **irrelevant** (Android-only build)
- `java` not on PATH → fine; Gradle uses Android Studio's bundled JDK

## Owner to-do BEFORE the build (these are blockers)
- [ ] `gh auth login`  (GitHub.com → HTTPS → browser)
- [ ] `npm install -g firebase-tools` && `firebase login`  (as the project owner)
- [ ] `dart pub global activate flutterfire_cli`
- [ ] `claude plugin marketplace add firebase/agent-skills` && `claude plugin install firebase@firebase`
- [x] `gh auth login` (done), `firebase login` (done),
      firebase-tools + flutterfire_cli installed, PATH fixed
- [ ] Firebase Console (project ID **`spotter-f669f`**): enable **Email/Password** + **Anonymous**
      auth; create **Firestore** database (start in test mode; rules locked later)

## Secrets
- `deepseek.txt` holds your DeepSeek key — **gitignored, never commit.**
  Used only in S3 via in-app BYOK: the owner pastes it into Settings at runtime where it's
  stored encrypted (`flutter_secure_storage`). The app does **not** read this file.

## Recommended applicationId
- `com.geeheon.spotter` — use when scaffolding so the Firebase Android registration matches
  automatically (brief §7).

## Ordered plan
**S1 — runnable logger + deterministic coaching**
1. Scaffold: `flutter create` (org `com.geeheon`, project `spotter`), strip non-Android platforms.
2. GitHub repo `spotter` (private) under `geeheon`; push scaffold. Add `CLAUDE.md` (seed from
   brief §2/§3/§11). Conventional commits.
3. Firebase wiring **via the Firebase agent skill**: register Android app (applicationId above)
   in project **`spotter-f669f`** (number 389755507883), generate `firebase_options.dart`; add `firebase_core` /
   `firebase_auth` / `cloud_firestore`; Firestore **offline persistence ON**; anonymous sign-in
   default.
4. Data model (brief §5) as typed Dart models + Firestore repositories.
5. **Layer A pure-Dart engine + unit tests** — progression (double-progression), rest-time,
   set-tempo, fatigue flags, volume, Epley 1RM. **Tests must pass before S1 is "done".**
6. Riverpod state. Screens **1** (Today), **2** (Active workout — manual entry only, rest timer),
   **3** (History/progress, `fl_chart`), **5** (Settings — NO API-key field yet).
   Follow **`DESIGN_NOTES.md`** for visual direction (Material 3, one-thumb, quiet inline coaching).
7. Seed equipment + 3-day program (brief §9).
8. Run on `Medium_Phone_API_36.1`; confirm a real workout logs + Layer-A coaching shows. ✅

**S2 — voice (brief §4)**
9. `speech_to_text` push-to-talk; local NLU/regex parser (number-words, "x by y", "for", "at",
   kg, optional "rpe N"); one-tap confirm/edit sheet; manual entry stays first-class. Verify. ✅

**S3 — DeepSeek (brief §3B / §12)**
10. API-key entry in Settings (`flutter_secure_storage`); `CoachingProvider` interface + DeepSeek
    impl (`https://api.deepseek.com`, model `deepseek-chat`, OpenAI-compatible); weekly report
    generation; free-form Q&A; low-confidence transcript-parse fallback; per-call cost display.
    **Graceful degradation with no key must still work.** Verify. ✅

## Guardrails (brief §11)
Print `✅ [step]` after each major step. Stop + ask before deleting files, schema changes, or
anything needing owner credentials. Layer A tests green before S1 done. No runaway loops (stop
after 3 same-cause failures). Smallest correct change — no speculative architecture.

## Distribution (today's actual goal)
After S1 (or whatever's verified): `flutter run` on the emulator/owner's phone, and/or
`flutter build apk --release` → hand the APK path to the owner to sideload. **No Play Store.**
