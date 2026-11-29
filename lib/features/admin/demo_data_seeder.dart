/// Whether the demo tools are in this build. They are on while developing
/// (flutter run) and off in a release build, so the live website has no Demo
/// data menu and no demo password inside it. To keep them in a release build,
/// build with --dart-define=DEMO_TOOLS=true.
const bool kDemoTools = bool.fromEnvironment(
  'DEMO_TOOLS',
  defaultValue: !bool.fromEnvironment('dart.vm.product'),
);

/// What happened when demo data was loaded or removed.
class DemoSeedResult {
  /// Donors made (or removed) now.
  final int done;

  /// Donors already there from an earlier time (or not found), left alone.
  final int skipped;

  /// Donors that could not be made. The first reason is kept to show.
  final int failed;
  final String? firstProblem;

  /// One line for each other thing that was done, like "7 requests".
  final List<String> notes;

  const DemoSeedResult({
    this.done = 0,
    this.skipped = 0,
    this.failed = 0,
    this.firstProblem,
    this.notes = const [],
  });
}

/// Fills the real database with pretend people and activity, and takes it
/// away again. Only an admin can do this; the Firestore rules check that too.
///
/// [onProgress] gets what is happening now, and (done, total).
abstract class DemoDataSeeder {
  /// False when there is no real database (tests, offline work).
  bool get isAvailable;

  /// How many pretend donors [load] makes, and the password they all use.
  /// The menu shows them, so the web code need not hold them itself.
  int get donorCount;
  String get password;

  /// Makes the donors (with logins and photos), hospitals, blood stock,
  /// emergency requests with replies, campaigns with covers, and appointments.
  Future<DemoSeedResult> load({void Function(String, int, int)? onProgress});

  /// Deletes all of it. Real accounts and real data are not touched.
  Future<DemoSeedResult> remove({void Function(String, int, int)? onProgress});
}

/// Does nothing. The Demo data menu stays hidden.
class NoDemoDataSeeder implements DemoDataSeeder {
  const NoDemoDataSeeder();

  @override
  bool get isAvailable => false;

  @override
  int get donorCount => 0;

  @override
  String get password => '';

  @override
  Future<DemoSeedResult> load({
    void Function(String, int, int)? onProgress,
  }) async => const DemoSeedResult();

  @override
  Future<DemoSeedResult> remove({
    void Function(String, int, int)? onProgress,
  }) async => const DemoSeedResult();
}
