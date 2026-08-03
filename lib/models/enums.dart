enum Goal { strength, hypertrophy, both, fatLoss }

Goal goalFromName(String? s) =>
    Goal.values.firstWhere((g) => g.name == s, orElse: () => Goal.both);

String goalLabel(Goal g) => switch (g) {
      Goal.strength => 'Strength',
      Goal.hypertrophy => 'Hypertrophy',
      Goal.both => 'Strength & hypertrophy',
      Goal.fatLoss => 'Fat loss / fitness',
    };

/// How an exercise is loaded — drives the "smallest available increment".
enum LoadType { barbell, dumbbell, machine, cable, bodyweight, assisted }

LoadType loadTypeFromName(String? s) => LoadType.values
    .firstWhere((t) => t.name == s, orElse: () => LoadType.machine);

/// What kind of set was logged. Warm-ups are excluded from volume, 1RM and
/// progression; drop sets count toward volume ONLY (their high reps would
/// Epley-inflate 1RM/PRs, and their short rests would skew rest analysis);
/// failure marks a working set deliberately taken to failure.
enum SetType { normal, warmup, drop, failure }

SetType setTypeFromName(String? s) =>
    SetType.values.firstWhere((t) => t.name == s, orElse: () => SetType.normal);

String setTypeLabel(SetType t) => switch (t) {
      SetType.normal => 'Normal',
      SetType.warmup => 'Warm-up',
      SetType.drop => 'Drop set',
      SetType.failure => 'To failure',
    };
