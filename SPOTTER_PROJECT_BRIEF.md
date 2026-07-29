# Spotter — Project Brief & Claude Code Kickoff

> Working name: **Spotter** (a spotter watches your lift, tracks how it's going, and steps in only when needed — exactly what this app does). Trivially renameable; if the Play Store name is taken, change one string. GitHub owner: **geeheon**. Suggested repo: `spotter`. **Firebase project already created — project ID `389755507883`** (Spark/free tier); register the Android app into it via the Firebase agent skill (Section 7).

This document is both the kickoff prompt for Claude Code **and** the seed for `CLAUDE.md`. Paste it into Claude Code to start, then commit it to the repo.

---

## 0. How to use this with Claude Code

- Read this entire brief before writing any code.
- **Do not build the whole app in one session.** Execute **Session 1** only (Section 7), then stop and report. The roadmap (Section 8) is for later sessions.
- This is a personal project for the repo owner, who is the first user. Optimise for *something that runs and is genuinely useful to one real lifter*, not for hypothetical scale.

---

## 1. What this is

A voice-first Android strength-training app that understands **how** you trained, not just what you lifted. The owner is returning to training after 2 years off, trains in a home garage gym, and wants minimal phone interaction mid-workout.

The core insight that separates this from Hevy/Strong/Fitbod/Vora: **rest time, set tempo, and fatigue are inferred automatically from timestamps and logged effort**, and most coaching is *deterministic* — math on the logged sets — with an LLM layered on top only for natural-language synthesis and free-form questions.

---

## 2. Hard constraints (do not violate)

- **Platform:** Android only. Flutter (latest stable). No iOS work.
- **Cost ceiling: free.** No service that requires a billing account.
  - Firebase **Spark (free) tier only**: Firestore + Auth. **Do NOT use Cloud Functions** (requires Blaze/billing). **Do NOT add any server/proxy backend.**
  - The app calls the LLM **directly from the device** using a **user-supplied API key** (BYOK), stored encrypted on-device.
- **First LLM provider: DeepSeek** (`deepseek-chat`, OpenAI-compatible API, base URL `https://api.deepseek.com`). Build the provider behind an interface so other providers can be added later, but only implement DeepSeek now.
- **Graceful degradation is mandatory:** with **no API key entered**, the app must still fully work as a logger + rule-based progression coach. LLM features light up only when a key is present.
- **Opus, keep it minimal.** Only build what this brief specifies for the current session. Do not add extra abstractions, packages, screens, auth providers, theming systems, or "nice to have" features that aren't listed. If you think something is missing, **ask before adding it.**

---

## 3. Architecture: rules first, LLM as a thin layer

This is the most important design decision. Split coaching into two layers:

### Layer A — Deterministic engine (no network, instant, free, unit-tested)
Pure Dart, no I/O. This is the load-bearing core and **must have unit tests**.

- **Progression (double-progression model):** for a given exercise with a target rep range (e.g. 5–8):
  - If every working set hit the **top** of the range at the current weight → recommend **+ smallest available increment** next session.
  - If sets fell **within** the range → repeat the same weight, aim for more reps.
  - If sets fell **below** the bottom of the range (or failed) → hold weight; if it happens 2 sessions running, recommend a ~10% deload.
  - "Smallest available increment" comes from the user's equipment (e.g. adjustable dumbbells in 2.5 kg steps; barbell in plate-pair steps). Configurable per exercise.
- **Rest-time guidance:** computed from set timestamps. Compare avg rest to the goal target (strength 2.5–4 min, hypertrophy 1–2 min). Flag "rushing" or "stalling".
- **Set tempo / duration signal:** time between "set started" and "set logged" as a rough proxy for set duration; flag large drift across sets within a session.
- **Fatigue flags:** rising reported RPE at a fixed load across sessions; lengthening rest times within a session; dropping reps set-over-set. These produce simple boolean/severity flags.
- **Volume & est. 1RM:** session volume (Σ weight×reps); Epley 1RM estimate per top set.

### Layer B — LLM layer (DeepSeek, only when key present)
Used **only** where natural language or cross-session synthesis genuinely helps:
- Weekly coaching report (narrative synthesis of Layer A's numbers/flags).
- Free-form Q&A ("my shoulder's tight on incline, what do I sub in?").
- Program adaptation when life happens ("only have 30 min today").
- Optional: turning a messy voice transcript into a structured set when the local parser is unsure (fallback only — see §4).

**Do not** route routine set-logging or weight recommendations through the LLM. Those are Layer A.

---

## 4. Voice logging (push-to-talk, not always-listening)

- Use the `speech_to_text` package (Android `SpeechRecognizer`, free).
- **Push-to-talk**, not continuous recording: a large mic button (and/or a configurable wake action) records a short utterance, transcribes, and logs. No ambient recording, no stored audio — this keeps battery, privacy, and the Play Store data-safety form clean.
- **Parse locally first.** Phrases like "five by five sixty five kilos rpe seven", "135 for 8", "8 reps 60 kilos felt easy" → parse with a local NLU/regex layer that handles number-words, "x by y", "for", "at", "kg/kilos", and optional "rpe N". Always show the parsed result for one-tap confirm/edit before saving.
- **LLM fallback (only if key present and local parse confidence is low):** send just the short transcript to `deepseek-chat` with a strict "return JSON only" instruction to extract `{exercise?, reps, weight, rpe?}`. Keep this rare and cheap.
- Manual entry must always be available as a first-class path (voice can fail in a noisy gym).

---

## 5. Data model (Firestore, with offline persistence ON)

Enable Firestore **offline persistence** so the garage-with-no-signal case works and syncs later. Firestore is the single source of truth; rely on its local cache rather than maintaining a second local DB.

Collections (per authenticated user, under `users/{uid}/...`):

- `profile` (doc): name, sex, height_cm, weight_kg, goal (`strength|hypertrophy|both`), days_per_week, units (`kg`), created_at.
- `equipment` (doc): structured list of available stations/implements and their increments. Seed with the owner's gear (Section 9).
- `exercises` (collection): library + custom. Fields: name, primary_muscle, equipment_ref, rep_range_low, rep_range_high, increment_kg.
- `programs` (collection) + `program_days`: the routine. Seed with the owner's 3-day full-body program (Section 9).
- `workouts` (collection): one per session. Fields: date, program_day_ref, started_at, ended_at, notes.
- `sets` (subcollection of a workout): exercise_ref, set_index, reps, weight_kg, rpe?, started_at, logged_at. (Rest time is **derived** from consecutive `logged_at`/`started_at`, not stored redundantly.)
- `weekly_reports` (collection): generated narrative + the Layer-A metrics snapshot it was built from.

Auth: Firebase Auth with **email/password** and **anonymous** sign-in (both free). Default to anonymous so the owner can start instantly; allow upgrading to email later.

---

## 6. Screens (MVP scope — minimal, fast, voice-first)

1. **Today** — what this session is (from the program), with each exercise's last-time numbers and the Layer-A recommended weight shown inline. Big "Start workout".
2. **Active workout** — current exercise, set list, the mic button, a one-tap confirm/edit sheet for the parsed set, an auto rest timer that starts on set-log. After each exercise, show the Layer-A summary (progression call, rest feedback, any fatigue flag).
3. **History / progress** — per-lift line charts over time (use `fl_chart`), est. 1RM, session volume.
4. **Weekly report** — generated narrative (Layer B if key present; otherwise a clean rule-based summary). Manual "generate" button; do not auto-spend.
5. **Settings** — profile, equipment, goal/days, **API key entry** (encrypted via `flutter_secure_storage`, with a one-line note that the key stays on-device and that DeepSeek processes requests on its own servers), provider selector (only DeepSeek active now).

Keep the UI clean and fast — minimise taps between sets. No gamification, no social feed, no dark-mode toggle unless asked.

---

## 7. Session 1 objective (build ONLY this, then stop)

**Goal: a running app the owner can log a real workout into, with rule-based coaching, local-first, no LLM yet.**

Deliverables:
1. Create the GitHub repo `spotter` under `geeheon` (private). Initialise Flutter project, Android-only.
2. Add `CLAUDE.md` (seed it from this brief's constraints + architecture sections).
3. Implement the **data model** (Section 5) and Firebase wiring **using the Firebase agent-skills plugin** (see "Firebase setup" below). The Firebase project already exists (ID `389755507883`); use the skill to register the Android app *with the `applicationId` you just scaffolded* and generate the config — this removes any package-name mismatch and means no manual `google-services.json` copy is needed. If the skill flow fails for any reason, fall back to: stop, tell the owner the exact package name, and let them register the Android app manually in the console and hand over `google-services.json`.
4. Implement **Layer A** (Section 3) as pure Dart **with unit tests** for the progression and fatigue logic. This is the part that must be correct.
5. Build screens **1, 2 (manual entry path only — no voice yet), 3, and 5 (without the API-key field yet)**.
6. Seed the owner's **equipment + 3-day program** (Section 9).
7. Make it build and run on an Android emulator/device. Output run instructions.

**Firebase setup (part of step 3 — you are authorised to add this plugin despite the usual "ask before adding dependencies" guardrail):**

Install the Firebase agent skill, then let the skill perform registration and wiring:

```
claude plugin marketplace add firebase/agent-skills
claude plugin install firebase@firebase
```

- Always prefer the **Firebase agent skills** for Firebase tasks rather than hand-editing config.
- Use the **existing project `389755507883`**. Register the Android app *in that project* using the scaffolded `applicationId` (this is what makes the package name match automatically).
- Enable **Email/password** auth (plus anonymous, per Section 5) and **Firestore** with offline persistence ON.
- The owner can also run the two `claude plugin` commands above themselves at the start of the session if you cannot.

**Explicitly NOT in Session 1:** voice, DeepSeek, weekly LLM report, Play Store work, multi-provider. Those are Section 8.

---

## 8. Roadmap (later sessions — do not start without being asked)

- **S2 — Voice:** push-to-talk logging + local parser + confirm sheet (Section 4). LLM fallback stubbed.
- **S3 — DeepSeek layer:** API-key entry (encrypted), provider interface + DeepSeek impl, weekly report generation, free-form Q&A, transcript-parse fallback. Add per-call cost display.
- **S4 — Polish & deploy prep:** app icon, signing config (upload key + Play App Signing), build a release **AAB**, generate the **privacy policy** (Section 10) and Play Store listing copy + the data-safety form answers. List the human steps for submission.

---

## 8b. Deferred — captured but explicitly NOT to be built (do not implement)

Recorded so the ideas aren't lost **and** so the agent does not build them as scope creep. Do not implement any of these without an explicit new instruction.

- **Photo → calorie/macro analysis (nutrition).** (1) It's a *vision* task — DeepSeek's standard text API may not accept image input, so it would need a multimodal provider (Claude / GPT-4o / Gemini) via the `CoachingProvider` interface. (2) Photo calorie estimation is inherently low-accuracy (portion, oils, density are guesswork) — even dedicated apps are rough; an LLM from a photo is rougher. For a lean-gain goal (eat *enough*, consistently, with adequate protein in a surplus), a trivial manual protein + meals checklist serves better than fragile AI calorie math. If nutrition is ever added, start with a dumb manual log, **not** photo AI.
- **Smartwatch / Garmin / heart rate.** Direct Garmin Health API access needs partner approval, not a user key. The only realistic free Android path is **Health Connect** (read recorded data with permission; Garmin syncs into it; use the `health` package — no backend). Even then: live HR during sets is a much harder low-latency BLE problem, and HR is a weak signal for lifting. The genuinely useful version is *recovery* data — resting HR, HRV, sleep — read from Health Connect to feed the Layer-A readiness/fatigue logic. Consider only once the core app is in daily use.

---

## 9. Seed data — reference setup (user zero)

A generic starting profile so first run isn't empty; the user overwrites all of it in Settings. Goal: **both** strength & hypertrophy. **2–3 days/week.** Units: kg. Design driver: consistency — so keep friction near zero and surface progress prominently.

**Reference rig** (fold-out squat rack, modified) supports: tricep pulldown, bench press (flat/incline/decline), squats, dips, pull-ups, lat pulldown, cable flys (high/mid/low), seated row, roman chair. Plus: Olympic bar + deadlift pads; a bench with a leg-extension/curl (quad/glute) attachment; an isolated bicep-curl attachment; **adjustable dumbbells up to 12.5 kg each (2.5 kg steps)**. This drives the seeded equipment list in `lib/data/seed.dart`.

**Program — 3-day full-body (rotate A → B → A → C, rest day between):**

*Workout A (lower-emphasis):* Squat 4×5–6 · Seated Row 3×8 · Leg-extension/curl combo 3×10–12 · Dips 3×6–8 · Iso Bicep Curl 2×10–12 · Roman Chair 2×12–15.

*Workout B (upper-emphasis):* Bench (flat) 4×5–6 · Lat Pulldown 3×8 · Incline DB Press 3×8–10 · Cable Fly (mid) 3×12–15 · Tricep Pulldown 3×10–12 · Iso Bicep Curl 2×10–12.

*Workout C (balanced):* Deadlift 3×5–6 · Pull-ups 3×5–8 (assisted as needed) · DB Row 3×8–10/arm · Decline Bench or Leg Curl 3×10–12 · DB Lateral Raise 3×12–15 · Roman Chair 2×12–15.

Weeks 1–2: lighter, groove the movements. Week 3+: apply the Layer-A progression rules.

---

## 10. Privacy policy (draft — for the Play Store data-safety form)

The app: (a) stores workout data in the user's own Firebase/Firestore; (b) requests **microphone** access solely for on-device speech-to-text to log sets — **no audio is recorded or stored**; (c) if the user enters an LLM API key, short text prompts (workout summaries, questions) are sent to that provider (**DeepSeek**, whose servers are operated by DeepSeek and may be located in China) to generate coaching; the key is stored only on the device. No ads, no third-party analytics/tracking, no selling of data. Claude Code should expand this into a hostable HTML page and a filled-in data-safety mapping during S4.

---

## 11. Agentic guardrails (apply every session)

- **Checkpoint output:** after each major step, print `✅ [what was completed]`.
- **Stop and ask before:** deleting any file, adding any new dependency/package, changing the Firestore schema, or anything that would incur cost or require the owner's credentials (Firebase project, API keys, Play Console).
- **Scope lock:** only touch files within the `spotter` repo. Do not modify global config, other repos, or CI you weren't asked to add.
- **Commits:** small, conventional-commit messages (`feat:`, `fix:`, `test:`, `chore:`). Pushing to `main` is fine for this solo repo; use a feature branch if a step is large or risky.
- **Tests:** Layer A (progression, fatigue, rest math) must have passing unit tests before Session 1 is considered done.
- **No runaway loops:** if a build or test fails 3 times on the same root cause, stop and report what you've tried rather than continuing to retry.
- **Minimalism reminder:** prefer the smallest correct change. No speculative architecture.

---

## 12. Tech choices (locked — don't re-litigate)

- Flutter (latest stable), Android only.
- State management: **Riverpod** (or Provider) — pick one, keep it consistent, don't mix.
- Charts: `fl_chart`. Voice: `speech_to_text`. Secure storage: `flutter_secure_storage`. HTTP: `dio` or `http` (pick one).
- Firebase: `firebase_core`, `firebase_auth`, `cloud_firestore` (Spark tier; offline persistence ON).
- LLM: direct HTTPS to DeepSeek's OpenAI-compatible endpoint behind a `CoachingProvider` interface.
