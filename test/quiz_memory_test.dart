import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/data/appointments/firestore_appointment_repository.dart';
import 'package:blood_connect/features/appointments/appointment_feed.dart';
import 'package:blood_connect/features/appointments/screens/book_appointment_screen.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/eligibility/quiz_memory.dart';

/// The offline test donor that AuthProvider.loginWithMockUser makes.
const _id = 'dev-001';

DateTime _day(int daysFromNow) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day + daysFromNow);
}

QuizMemory _quiz({
  bool eligible = false,
  DateTime? tryAgainOn,
  bool lasting = false,
  DateTime? takenAt,
}) => QuizMemory(
  donorId: _id,
  takenAt: takenAt ?? DateTime.now(),
  eligible: eligible,
  tryAgainOn: tryAgainOn,
  lasting: lasting,
);

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
  });

  tearDown(() => QuizMemory.forget(_id));

  group('what the quiz result means', () {
    final now = DateTime(2026, 12, 1, 10);

    test('eligible: nothing holds the donor back', () {
      final q = _quiz(eligible: true, takenAt: now);
      expect(q.holdUntil(now), isNull);
      expect(q.answeredRecently(now), isTrue);
    });

    test('a pass is only believed for two days', () {
      final q = _quiz(eligible: true, takenAt: now);
      expect(q.answeredRecently(now.add(const Duration(days: 1))), isTrue);
      expect(q.answeredRecently(now.add(const Duration(days: 3))), isFalse);
    });

    test('told to wait: held until that day, then free', () {
      final day = DateTime(2027, 5, 29);
      final q = _quiz(tryAgainOn: day, takenAt: now);
      expect(q.holdUntil(now), day);
      expect(q.holdUntil(day), isNull);
      expect(q.answeredRecently(now), isTrue);
    });

    test('a lasting reason holds for a week only', () {
      final q = _quiz(lasting: true, takenAt: now);
      expect(q.holdUntil(now), isNotNull);
      expect(q.holdUntil(now.add(const Duration(days: 8))), isNull);
    });

    test('it is remembered and recalled for the same donor', () async {
      await QuizMemory.remember(_quiz(tryAgainOn: _day(30)));
      final back = await QuizMemory.recall(_id);
      expect(back, isNotNull);
      expect(back!.tryAgainOn, _day(30));
      expect(await QuizMemory.recall('someone-else'), isNull);
    });
  });

  group('on the Book screen', () {
    late FakeFirebaseFirestore db;
    late FirestoreAppointmentRepository repo;

    setUp(() {
      db = FakeFirebaseFirestore();
      repo = FirestoreAppointmentRepository(firestore: db);
    });

    Future<AppointmentFeed> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final auth = AuthProvider();
      await tester.runAsync(auth.loginWithMockUser);
      final feed = AppointmentFeed(repo)..attach(auth.user);
      await tester.runAsync(_settle);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<AppointmentFeed>.value(value: feed),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const BookAppointmentScreen(),
            onGenerateRoute: (s) => MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('booked')),
              settings: s,
            ),
          ),
        ),
      );
      await tester.runAsync(_settle);
      await tester.pumpAndSettle();
      return feed;
    }

    testWidgets('a lasting reason: notice, no questions, no booking', (
      tester,
    ) async {
      await tester.runAsync(() => QuizMemory.remember(_quiz(lasting: true)));
      final feed = await open(tester);
      expect(find.text('Your quiz says to wait'), findsOneWidget);
      expect(find.text('You are eligible to donate'), findsNothing);

      await tester.tap(find.text('Confirm Booking'));
      await tester.pumpAndSettle();
      expect(find.text('Quick health check'), findsNothing);
      expect(find.byType(SnackBar), findsOneWidget);
      expect((await db.collection('appointments').get()).docs, isEmpty);
      feed.dispose();
    });

    testWidgets('told to wait: starts on that day, and no questions again', (
      tester,
    ) async {
      final day = _day(60);
      await tester.runAsync(() => QuizMemory.remember(_quiz(tryAgainOn: day)));
      final feed = await open(tester);
      expect(find.text('Your quiz says to wait'), findsOneWidget);
      expect(find.textContaining('${day.day} '), findsWidgets);

      await tester.tap(find.text('Confirm Booking'));
      await tester.runAsync(_settle);
      await tester.pumpAndSettle();
      expect(find.text('Quick health check'), findsNothing);
      final saved = (await db.collection('appointments').get()).docs;
      expect(saved.single['dateTime'].toDate().isBefore(day), isFalse);
      feed.dispose();
    });

    testWidgets('a quiz that said yes: the questions are not asked again', (
      tester,
    ) async {
      await tester.runAsync(() => QuizMemory.remember(_quiz(eligible: true)));
      final feed = await open(tester);
      await tester.tap(find.text('Confirm Booking'));
      await tester.runAsync(_settle);
      await tester.pumpAndSettle();
      expect(find.text('Quick health check'), findsNothing);
      final saved = (await db.collection('appointments').get()).docs;
      expect(saved.length, 1);
      expect(saved.single['healthChecked'], isTrue);
      feed.dispose();
    });

    testWidgets('no quiz taken: the questions are asked, as before', (
      tester,
    ) async {
      final feed = await open(tester);
      await tester.tap(find.text('Confirm Booking'));
      await tester.pumpAndSettle();
      expect(find.text('Quick health check'), findsOneWidget);
      feed.dispose();
    });
  });
}
