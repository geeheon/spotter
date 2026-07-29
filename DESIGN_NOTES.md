# Spotter — Design direction (visual + UX)

> Feeds the build. The UI is minimal, fast, voice-first. Material 3, single accent, light + dark.
> A visual mockup of the two core screens was shared in chat on 2026-06-23 — this file is the
> durable version of that direction.

## Principles
- **One-thumb, mid-set.** The two biggest tap targets are *log a set* and *start/skip rest*.
  Keep primary actions in the bottom half of the screen.
- **Deterministic coaching is always visible, never naggy.** Layer-A calls render as a quiet
  inline line/pill (e.g. "one more set at the top → +2.5 kg next session"), never a modal popup.
- **Numbers first, words second.** Weights / reps / RPE are big and scannable; prose is reserved
  for the weekly report.
- **Voice is the hero input; manual is always one tap away.** S1 ships manual-first (a `+`
  button + confirm sheet). In S2 the mic becomes the hero "hold to log" button; manual stays.

## Visual system
- Material 3, light + dark mode. Single accent colour (a calm blue/teal reads well for a gym
  app). Semantic colours: **green = progression / weight increase**, **amber = high RPE /
  caution**, **neutral = repeat / hold**.
- Flat clean surfaces, generous spacing, no gradients or heavy shadows. System font.
- Numbers in a slightly heavier weight; labels muted/secondary.

## Key screens
- **Today:** header (workout name + focus + rough duration); per-exercise rows =
  name · target reps · Spotter-recommended weight (green ↗ when increasing, with "last X"
  beneath; "repeat" when holding). One big "Start workout" button.
- **Active workout:** current exercise + target range; set list with reps×weight + an RPE pill
  per set; an auto rest-timer banner (elapsed vs the goal target, labelled "on track / rushing /
  stalling"); a quiet Layer-A coaching line; a "next up" hint; bottom bar = mic hero + manual
  `+`. After the last set of an exercise, show its Layer-A summary (progression call, rest
  feedback, any fatigue flag).
- **History / progress:** per-lift line charts (`fl_chart`), est. 1RM, session volume.
- **Settings:** profile, equipment, goal/days. (Encrypted API-key field is added in S3, not S1.)

## Layer-A thresholds the UI surfaces
- Rest targets: strength 2.5–4 min · hypertrophy 1–2 min → flag "rushing" below / "stalling" above.
- Progression (double-progression): all sets at top of range → +smallest increment; within range
  → repeat; below range/failed → hold, and deload ~10% if it repeats two sessions running.
