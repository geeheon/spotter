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
