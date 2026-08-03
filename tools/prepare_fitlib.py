#!/usr/bin/env python3
"""Prepare the FitnessOnline exercise dataset for bundling into Spotter.

Reads the raw FitnessOnline library export, slims/cleans each record and
writes a compact JSON array to assets/fitlib/exercises.json.

Deterministic and re-runnable: same input -> byte-identical output.

Usage:  python tools/prepare_fitlib.py
"""

import io
import json
import os
import re
import sys
from collections import Counter, defaultdict

SRC_DIR = r"C:\Users\Jono\Documents\FitnessOnline Library"
REPO_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_EXERCISES = os.path.join(SRC_DIR, "exercises.json")
SRC_SECTIONS = os.path.join(SRC_DIR, "reference-sections.json")
OUT_PATH = os.path.join(REPO_DIR, "assets", "fitlib", "exercises.json")

CYRILLIC = re.compile(r"[\u0400-\u04FF]")

MIN_MUSCLE_PCT = 20
MAX_MUSCLES = 8

# --- rule 5a: concrete equipment tag -> equipment class -------------------
# Keys are the exact `title` values of type-3 filter_tags in
# reference-sections.json (verified at runtime by check_tag_map()).
TAG_EQUIPMENT = {
    "Dumbbells": "dumbbell",
    "Barbell": "barbell",
    "Lower block": "cable",
    "Upper block": "cable",
    "Crossover": "cable",
    "Smith machine": "smith machine",
    "Kettlebells": "kettlebell",
    "Band": "band",
    "TRX": "trx",
    "Pull-up bar": "pull-up bar",
    "Parallel bars": "dip bars",
    "Multifunctional bench": "bench",
    "Gravitron": "assisted machine",
    "Hack machine": "hack squat machine",
    "Leg press machine": "leg press",
    "Medicine ball": "medicine ball",
    "Stability ball": "stability ball",
    "Plyobox/platform": "plyo box",
    "Jumping rope": "jump rope",
    "Ab wheel": "ab wheel",
    "Ankle (wrist) weights": "ankle weights",
    "Cardio machine": "cardio machine",
}

# "Ankle (wrist) weights" is used in the source data as an OPTIONAL loading hint,
# not a requirement -- it is tagged on pull-ups, dips, hyperextensions and
# dumbbell work. Since `equipment` means REQUIRED kit, it is demoted: only used
# when nothing else resolves (ids 850/851/852, the "...with weights" moves).
SECONDARY_TAGS = {"Ankle (wrist) weights"}

# type-3 tags that are flags, not concrete equipment
FLAG_WITH = "With equipment"
FLAG_WITHOUT = "Without equipment"

# --- rule 5b: equipment_type int -> equipment class -----------------------
EQUIPMENT_TYPE_MAP = {}
for _codes, _cls in [
    ((4, 5, 21, 24, 32, 34, 49), "machine"),
    ((6, 22), "leg press"),
    ((14, 25), "hack squat machine"),
    ((13,), "assisted machine"),
    ((17,), "hyperextension bench"),
    ((16,), "pull-up bar"),
    ((10, 30, 60), "smith machine"),
    ((2, 7, 8), "barbell"),
    ((1, 12, 15, 23, 27, 50), "dumbbell"),
    ((18, 19, 20), "cable"),
    ((26, 28, 29, 42, 58), "kettlebell"),
    ((36,), "band"),
]:
    for _c in _codes:
        EQUIPMENT_TYPE_MAP[_c] = _cls

# --- rule 5 stragglers: exact title -> equipment (applied last) ----------
TITLE_OVERRIDES = {
    "Captain's chair leg raise": ["captain's chair"],
    "Knee raises on dip station": ["dip bars"],
    "Barbell pull-up": ["pull-up bar", "barbell"],
    "Push-up bar exercise": ["push-up bars"],
    "Goblet Squat": ["dumbbell"],
    "Hanging side leg raise": ["pull-up bar"],
    # further stragglers found in the data: no concrete type-3 tag and an
    # equipment_type outside the mapped set, so they would otherwise fall
    # through to the generic ["machine"] bucket.
    "Sledgehammer slam": ["sledgehammer"],
    "Hand gripper wrist squeeze": ["hand gripper"],
    "Bosu squat": ["bosu"],
    "Outdoor cycling": ["bicycle"],
}
# substring (case-insensitive) overrides
SUBSTRING_OVERRIDES = [
    ("battle rope", ["battle ropes"]),
]

# Late rule: 4 "Banded ..." records (791, 811, 813, 817) are missing the Band
# tag that the other 45 band exercises carry. Applied only if unresolved.
BAND_TITLE = re.compile(r"\bbanded\b|resistance band", re.IGNORECASE)

# --- rule 6: split the generic "machine" class into per-machine classes ---
# The source data cannot distinguish a seated row from a leg curl (its
# equipment_type codes mix them), but the 59 machine-tagged titles are
# descriptive enough to classify by name. Ordered: first match wins. A few
# rules reroute misfiled records to existing non-machine classes.
MACHINE_SUBTYPES = [
    (r"leg press", "leg press"),                     # misfiled: own class exists
    (r"reverse hyperextension", "hyperextension bench"),
    (r"sled push", "sled"),
    (r"pec fly|machine fly|fly on the machine|chest fly|reverse fly|rear delt seated fly",
     "fly machine"),
    (r"t-bar row|row machine|machine one arm row|lever seated row", "row machine"),
    (r"chest press|chest bench press", "chest press machine"),
    (r"pulldown|pull-down|pullover", "lat pulldown machine"),
    (r"shoulder press|lateral raise", "shoulder machine"),
    (r"bicep curl|triceps|rotating bar weightlifting|seated dips", "arm machine"),
    (r"leg extension", "leg extension machine"),
    (r"leg curl|lying curl", "leg curl machine"),
    (r"calf", "calf machine"),
    (r"abduct|adduct", "hip abduction machine"),
    (r"glute|hip.thrust|hip extension machine", "glute machine"),
    (r"crunch", "ab machine"),
    (r"back extension", "back extension machine"),
    (r"belt squat|pendulum", "squat machine"),
]
MACHINE_SUBTYPES = [(re.compile(p, re.IGNORECASE), c) for p, c in MACHINE_SUBTYPES]


def split_machine(title, equipment):
    """Replace the generic 'machine' class with a per-machine class."""
    if "machine" not in equipment:
        return equipment, False
    for pat, cls in MACHINE_SUBTYPES:
        if pat.search(title):
            return sorted((set(equipment) - {"machine"}) | {cls}), False
    return equipment, True  # unmatched: keep generic class, report it


def load_json(path):
    with io.open(path, "r", encoding="utf-8") as fh:
        return json.load(fh)


def check_tag_map(filter_tags):
    """Verify every TAG_EQUIPMENT key is a real type-3 tag; report drift."""
    by_title = {t["title"]: t for t in filter_tags}
    type3 = {t["title"] for t in filter_tags if t.get("type") == 3}
    problems = []
    for key in TAG_EQUIPMENT:
        if key not in by_title:
            problems.append("missing tag: %r" % key)
        elif key not in type3:
            problems.append("tag %r is type %s, not 3" % (key, by_title[key]["type"]))
    unmapped = sorted(type3 - set(TAG_EQUIPMENT) - {FLAG_WITH, FLAG_WITHOUT})
    return problems, unmapped


def clean_lines(values):
    """Strip each line, drop Cyrillic-bearing lines and empties."""
    out = []
    for raw in values or []:
        if not isinstance(raw, str):
            continue
        line = raw.strip()
        if not line:
            continue
        if CYRILLIC.search(line):
            continue
        out.append(line)
    return out


def count_source_lines(values):
    return sum(1 for v in (values or []) if isinstance(v, str) and v.strip())


def build_muscles(raw):
    out = []
    for m in raw or []:
        pct = m.get("percentage")
        if pct is None or pct < MIN_MUSCLE_PCT:
            continue
        out.append({
            "name": (m.get("muscle") or "").strip(),
            "group": (m.get("group") or "").strip(),
            "pct": int(pct),
        })
        if len(out) >= MAX_MUSCLES:
            break
    return out


def resolve_equipment(rec, type1_tags, type3_tags):
    title = rec["title"].strip()
    low = title.lower()

    # stragglers win outright
    if title in TITLE_OVERRIDES:
        return sorted(set(TITLE_OVERRIDES[title])), "override"
    for needle, eq in SUBSTRING_OVERRIDES:
        if needle in low:
            return sorted(set(eq)), "override"

    # a. concrete type-3 tags (secondary/optional tags held back)
    eq = {TAG_EQUIPMENT[t] for t in type3_tags
          if t in TAG_EQUIPMENT and t not in SECONDARY_TAGS}
    if eq:
        return sorted(eq), "tag"

    # b. equipment_type fallback
    et = rec.get("equipment_type")
    if isinstance(et, int) and et in EQUIPMENT_TYPE_MAP:
        return [EQUIPMENT_TYPE_MAP[et]], "equipment_type"

    # b2. nothing else resolved -- now the secondary tags do count
    eq = {TAG_EQUIPMENT[t] for t in type3_tags if t in TAG_EQUIPMENT}
    if eq:
        return sorted(eq), "secondary-tag"

    # b3. band exercises missing their Band tag
    if BAND_TITLE.search(title):
        return ["band"], "band-title"

    # c. bodyweight
    tagset = set(rec.get("tags") or [])
    if FLAG_WITHOUT in tagset or FLAG_WITH not in tagset:
        return [], "bodyweight"

    # d. flagged as needing equipment but nothing identified
    return ["machine"], "fallback-machine"


def main():
    exercises = load_json(SRC_EXERCISES)
    sections = load_json(SRC_SECTIONS)
    filter_tags = sections["filter_tags"]

    problems, unmapped = check_tag_map(filter_tags)
    for p in problems:
        print("WARN tag map: %s" % p)
    if unmapped:
        print("NOTE unmapped type-3 tags (treated as non-equipment): %s" % ", ".join(unmapped))

    tag_type = {t["title"]: t.get("type") for t in filter_tags}

    records = []
    stats = Counter()
    equip_freq = Counter()
    source_freq = Counter()
    dropped_steps = []      # ids that lost >=1 step line
    dropped_warnings = []
    zero_steps = []
    zero_warnings = []
    titles = defaultdict(list)
    override_hits = Counter()
    generic_machines = []  # ids that no MACHINE_SUBTYPES rule matched

    for rec in exercises:
        title = (rec.get("title") or "").strip()
        titles[title.lower()].append(rec["id"])

        tags = rec.get("tags") or []
        type1 = [t for t in tags if tag_type.get(t) == 1]
        type3 = [t for t in tags if tag_type.get(t) == 3]

        steps = clean_lines(rec.get("steps"))
        warnings = clean_lines(rec.get("warnings"))
        if len(steps) < count_source_lines(rec.get("steps")):
            dropped_steps.append(rec["id"])
        if len(warnings) < count_source_lines(rec.get("warnings")):
            dropped_warnings.append(rec["id"])
        if not steps:
            zero_steps.append(rec["id"])
        if not warnings:
            zero_warnings.append(rec["id"])

        equipment, source = resolve_equipment(rec, type1, type3)
        equipment, generic = split_machine(title, equipment)
        if generic:
            generic_machines.append((rec["id"], title))
        source_freq[source] += 1
        if source == "override":
            override_hits[title] += 1
        for e in equipment:
            equip_freq[e] += 1
        if not equipment:
            stats["bodyweight"] += 1

        records.append({
            "id": rec["id"],
            "name": title,
            "category": rec.get("category") or "",
            "description": rec.get("description") or "",
            "steps": steps,
            "warnings": warnings,
            "muscles": build_muscles(rec.get("muscles")),
            "equipment": equipment,
            "location": list(type1),
            "alternatives": list(rec.get("alternative_ids") or []),
        })

    records.sort(key=lambda r: r["id"])

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    payload = json.dumps(records, ensure_ascii=False, separators=(",", ":"))
    with io.open(OUT_PATH, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(payload)

    # ---------------- report ----------------
    size = os.path.getsize(OUT_PATH)
    print("OK wrote %s" % OUT_PATH)
    print("records: %d" % len(records))
    print("size: %d bytes (%.2f MB)" % (size, size / 1048576.0))

    print("\nequipment frequency:")
    for k, v in sorted(equip_freq.items(), key=lambda kv: (-kv[1], kv[0])):
        print("  %-22s %4d" % (k, v))
    print("  %-22s %4d" % ("(bodyweight/empty)", stats["bodyweight"]))

    print("\nresolution source:")
    for k, v in sorted(source_freq.items(), key=lambda kv: (-kv[1], kv[0])):
        print("  %-18s %4d" % (k, v))

    print("\ncyrillic filter:")
    print("  records losing step lines:    %d" % len(dropped_steps))
    print("  records losing warning lines: %d" % len(dropped_warnings))
    print("  ids with ZERO steps:    %s" % (zero_steps or "none"))
    print("  ids with ZERO warnings: %s" % (zero_warnings or "none"))

    dupes = {t: ids for t, ids in titles.items() if len(ids) > 1}
    print("\nduplicate titles: %d" % len(dupes))
    for t, ids in sorted(dupes.items()):
        print("  %s -> %s" % (t, ids))

    missing = [t for t in TITLE_OVERRIDES if not override_hits.get(t)]
    print("\noverrides applied: %d records" % sum(override_hits.values()))
    print("  unmatched title overrides: %s" % (missing or "none"))

    print("\nmachine split: %d records left GENERIC" % len(generic_machines))
    for i, t in generic_machines:
        print("  WARN %-4d %s" % (i, t))

    by_id = {r["id"]: r for r in records}
    probe = [216, 8, 246, 243, 32, 174, 10, 85, 4, 26, 29, 156, 15, 11, 27, 277]
    print("\nprobe ids:")
    for i in probe:
        r = by_id.get(i)
        if r is None:
            print("  %-4d MISSING" % i)
        else:
            print("  %-4d %-45s %s" % (i, r["name"][:45], r["equipment"] or "[] bodyweight"))

    print("\nlateral raise candidates:")
    for r in records:
        n = r["name"].lower()
        if ("lateral raise" in n or "side raise" in n or "raises to the side" in n) and "dumbbell" in r["equipment"]:
            print("  %-4d %-50s %s" % (r["id"], r["name"], r["equipment"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
