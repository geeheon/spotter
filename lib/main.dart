import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import 'data/db.dart';
import 'data/seed.dart';
import 'firebase_options.dart';
import 'screens/home_shell.dart';
import 'state/providers.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  // Default to anonymous so the owner can start instantly. Fall back to a local
  // namespace if sign-in is unavailable (Firestore test rules still allow it).
  // Whatever uid this install uses first is pinned forever ('active_uid') so an
  // offline first launch can never orphan data under a namespace that a later
  // successful sign-in silently abandons.
  const storage = FlutterSecureStorage();
  final pinnedUid = await storage.read(key: 'active_uid');

  // Wait for the persisted session to restore before deciding to sign in:
  // signInAnonymously() signs OUT any existing non-anonymous user, so calling
  // it unconditionally would undo "Secure your account" (email linking) on the
  // very next launch and strand the lifter on a fresh uid the Firestore rules
  // reject for the pinned namespace.
  String uid;
  try {
    var user = await FirebaseAuth.instance
        .authStateChanges()
        .first
        .timeout(const Duration(seconds: 8));
    user ??= (await FirebaseAuth.instance
            .signInAnonymously()
            .timeout(const Duration(seconds: 8)))
        .user;
    uid = user?.uid ?? await _localUid();
  } catch (_) {
    uid = FirebaseAuth.instance.currentUser?.uid ?? await _localUid();
  }

  if (pinnedUid != null && pinnedUid.isNotEmpty) {
    // Whichever namespace this install wrote to first wins forever — an
    // offline first launch must not orphan its data under a local- uid that a
    // later successful sign-in silently abandons.
    uid = pinnedUid;
  } else {
    await storage.write(key: 'active_uid', value: uid);
  }

  try {
    await SeedService(Db(FirebaseFirestore.instance, uid))
        .ensureSeeded()
        .timeout(const Duration(seconds: 10));
  } catch (_) {
    // Never block startup on seeding; it retries on next launch.
  }

  runApp(ProviderScope(
    overrides: [uidProvider.overrideWithValue(uid)],
    child: const SpotterApp(),
  ));
}

/// Stable per-install fallback namespace when anonymous auth is unavailable —
/// never a shared constant, so two installs can't collide.
Future<String> _localUid() async {
  const storage = FlutterSecureStorage();
  const key = 'local_uid';
  final existing = await storage.read(key: key);
  if (existing != null && existing.isNotEmpty) return existing;
  final id = 'local-${const Uuid().v4()}';
  await storage.write(key: key, value: id);
  return id;
}

class SpotterApp extends StatelessWidget {
  const SpotterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Spotter',
      debugShowCheckedModeBanner: false,
      theme: spotterTheme(Brightness.light),
      darkTheme: spotterTheme(Brightness.dark),
      home: const HomeShell(),
    );
  }
}
