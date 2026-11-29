import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/app/routes.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/eligibility/eligibility_quiz.dart';
import 'package:blood_connect/features/eligibility/screens/eligibility_quiz_screen.dart';
import 'package:blood_connect/features/history/donation_record_model.dart';
import 'package:blood_connect/features/home/donor_progress.dart';
import 'package:blood_connect/features/home/screens/home_tab.dart';

DonationRecord _donation(
  DateTime when, [
  DonationType t = DonationType.wholeBlood,
]) => DonationRecord(
  id: 'x',
  centreName: 'HKL',
  centreAddress: 'KL',
  dateTime: when,
  donationType: t,
  volumeMl: 450,
  bloodGroup: 'O+',
);

void main() {
  final today = DateTime(2026, 11, 29);
  final rested = EligibilityStatus(const [], now: today);

  QuizResult run({
    String dob = '2000-01-01',
    double weight = 60,
    EligibilityStatus? rest,
    Set<String> yes = const {},
  }) => EligibilityQuiz.evaluate(
    dateOfBirth: dob,
    weightKg: weight,
    rest: rest ?? rested,
    yes: yes,
    today: today,
  );

  group('age', () {
    test('counts whole years, and the birthday itself', () {
      expect(EligibilityQuiz.ageOn('2000-11-29', today), 26); // today
      expect(EligibilityQuiz.ageOn('2000-11-30', today), 25); // tomorrow
      expect(EligibilityQuiz.ageOn('2000-01-01', today), 26);
    });

    test('is null when there is no real date', () {
      expect(EligibilityQuiz.ageOn('', today), isNull);
      expect(EligibilityQuiz.ageOn('soon', today), isNull);
    });

    test('the limits match the rules the admin page uses', () {
      expect(EligibilityQuiz.minAge, AdminProvider.minAge);
      expect(EligibilityQuiz.maxAge, AdminProvider.maxAge);
    });
  });

  group('weight', () {
    test('words for each mistake', () {
      expect(EligibilityQuiz.weightProblem(''), 'Type your weight in kg.');
      expect(EligibilityQuiz.weightProblem('  '), 'Type your weight in kg.');
      expect(EligibilityQuiz.weightProblem('abc'), 'Type a number, like 62.');
      expect(EligibilityQuiz.weightProblem('5'), contains('between 20 and'));
      expect(EligibilityQuiz.weightProblem('999'), contains('between 20 and'));
      expect(EligibilityQuiz.weightProblem('62'), isNull);
      expect(EligibilityQuiz.weightProblem('62.5'), isNull);
    });

    test('a comma works as a decimal point', () {
      expect(EligibilityQuiz.parseWeight('62,5'), 62.5);
      expect(EligibilityQuiz.parseWeight('x'), isNull);
    });
  });

  group('the verdict', () {
    test('nothing in the way: eligible', () {
      final r = run();
      expect(r.eligible, isTrue);
      expect(r.reasons, isEmpty);
      expect(r.tryAgainOn, isNull);
    });

    test('under 18: waits until the 18th birthday', () {
      final r = run(dob: '2010-03-15');
      expect(r.eligible, isFalse);
      expect(r.reasons.single.text, contains('at least 18'));
      expect(r.reasons.single.text, contains('15 Mar 2028'));
      expect(r.tryAgainOn, DateTime(2028, 3, 15));
    });

    test('exactly 18 today is fine; 65 is fine; 66 is not', () {
      expect(run(dob: '2008-11-29').eligible, isTrue);
      expect(run(dob: '1961-11-29').eligible, isTrue); // 65
      final old = run(dob: '1960-11-28'); // 66
      expect(old.eligible, isFalse);
      expect(old.reasons.single.text, contains('upper age limit'));
      expect(old.hasLastingReason, isTrue);
      expect(old.tryAgainOn, isNull);
    });

    test('weight: 45 kg is the least', () {
      expect(run(weight: 45).eligible, isTrue);
      final r = run(weight: 44.9);
      expect(r.eligible, isFalse);
      expect(r.reasons.single.text, contains('at least 45 kg'));
      expect(r.hasLastingReason, isTrue);
    });

    test('still resting: says the day', () {
      final rest = EligibilityStatus(
        [_donation(DateTime(2026, 11, 19))], // whole blood: 56 days
        now: today,
      );
      final r = run(rest: rest);
      expect(r.eligible, isFalse);
      expect(r.reasons.single.text, contains('still resting'));
      expect(r.reasons.single.text, contains('14 Jan 2027'));
      expect(r.tryAgainOn, DateTime(2027, 1, 14));
    });

    test('a rest that is over does not count', () {
      final rest = EligibilityStatus([
        _donation(DateTime(2026, 9, 3)),
      ], now: today);
      expect(run(rest: rest).eligible, isTrue);
    });

    test('each health answer of yes is a reason, with its wait', () {
      final r = run(yes: {'dental'});
      expect(r.reasons.single.text, contains('dental work'));
      expect(r.tryAgainOn, DateTime(2026, 12, 6)); // 7 days
    });

    test('the latest day wins when several things make you wait', () {
      final r = run(yes: {'dental', 'tattoo'}); // 7 and 180 days
      expect(r.reasons.length, 2);
      expect(r.tryAgainOn, DateTime(2027, 5, 28));
    });

    test('rest and health together: the later day', () {
      final rest = EligibilityStatus(
        [_donation(DateTime(2026, 11, 19))], // ready 14 Jan 2027
        now: today,
      );
      final r = run(rest: rest, yes: {'vaccine'}); // 28 days: 27 Dec
      expect(r.tryAgainOn, DateTime(2027, 1, 14));
    });

    test('something lasting means there is no day to try again', () {
      final r = run(weight: 40, yes: {'dental'});
      expect(r.reasons.length, 2);
      expect(r.hasLastingReason, isTrue);
      expect(r.tryAgainOn, isNull);
    });

    test('a profile with no real birth date skips the age check', () {
      expect(run(dob: '').eligible, isTrue);
    });

    test('every health question has plain words for its reason', () {
      for (final id in [
        'unwell',
        'medicine',
        'dental',
        'vaccine',
        'travel',
        'tattoo',
        'pregnant',
      ]) {
        final r = run(yes: {id});
        expect(r.reasons.single.text.length, greaterThan(20), reason: id);
        expect(r.tryAgainOn, isNotNull, reason: id);
      }
    });
  });

  group('the screen', () {
    setUpAll(() async {
      final loader = FontLoader('Inter')
        ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
      await loader.load();
    });

    /// The mock donor was born 2000-12-31 and has donated whole blood on
    /// 2026-09-03 (offline data), so ready from 2026-10-29.
    Future<List<Object?>> pump(WidgetTester tester, {DateTime? now}) async {
      tester.view.physicalSize = const Size(900, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      FlutterSecureStorage.setMockInitialValues({});
      final auth = AuthProvider();
      await auth.loginWithMockUser();
      final booked = <Object?>[];
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: auth,
          child: MaterialApp(
            theme: AppTheme.light,
            home: EligibilityQuizScreen(now: now ?? DateTime(2026, 11, 29)),
            onGenerateRoute: (s) {
              if (s.name == AppRoutes.bookAppointment) {
                booked.add(s.arguments ?? 'no day');
                return MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: Text('booking screen')),
                  settings: s,
                );
              }
              return null;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      return booked;
    }

    Future<void> weigh(WidgetTester tester, String text) async {
      await tester.enterText(find.byKey(const Key('quizWeight')), text);
    }

    Future<void> check(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('quizCheck')));
      await tester.pumpAndSettle();
    }

    testWidgets('shows what the app already knows, and every question', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text('Am I eligible?'), findsOneWidget);
      expect(find.text('25 years old'), findsOneWidget);
      expect(find.textContaining('Your rest is over'), findsOneWidget);
      expect(find.byKey(const Key('quizWeight')), findsOneWidget);
      expect(find.byType(SwitchListTile), findsNWidgets(7));
    });

    testWidgets('a weight is needed first, and says what is wrong', (
      tester,
    ) async {
      await pump(tester);
      await check(tester);
      expect(find.text('Type your weight in kg.'), findsOneWidget);
      expect(find.byKey(const Key('quizVerdict')), findsNothing);

      await weigh(tester, 'lots');
      await check(tester);
      expect(find.text('Type a number, like 62.'), findsOneWidget);

      await weigh(tester, '62'); // typing clears the old message
      await tester.pump();
      expect(find.text('Type a number, like 62.'), findsNothing);
    });

    testWidgets('all fine: you can donate, and Book goes to the booking form', (
      tester,
    ) async {
      final booked = await pump(tester);
      await weigh(tester, '62');
      await check(tester);
      expect(find.text('You can donate!'), findsOneWidget);
      expect(find.text('Why'), findsNothing);

      await tester.tap(find.byKey(const Key('quizBook')));
      await tester.pumpAndSettle();
      expect(find.text('booking screen'), findsOneWidget);
      expect(booked.single, 'no day'); // any day is fine
    });

    testWidgets('a health answer of yes: not now, with the day', (
      tester,
    ) async {
      final booked = await pump(tester);
      await weigh(tester, '62');
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('quiz_dental')),
          matching: find.byType(Switch),
        ),
      );
      await tester.pump();
      expect(find.text('Yes'), findsOneWidget);
      await check(tester);

      expect(find.text('Not right now'), findsOneWidget);
      expect(find.textContaining('try again on 6 Dec 2026'), findsOneWidget);
      expect(find.textContaining('dental work'), findsOneWidget);
      expect(find.byKey(const Key('quizBook')), findsNothing);

      await tester.tap(find.byKey(const Key('quizBookLater')));
      await tester.pumpAndSettle();
      expect(booked.single, DateTime(2026, 12, 6));
    });

    testWidgets(
      'too light: nothing waiting will change it, so no Book button',
      (tester) async {
        await pump(tester);
        await weigh(tester, '40');
        await check(tester);
        expect(find.text('Not right now'), findsOneWidget);
        expect(
          find.textContaining('Waiting a few days will not change this'),
          findsOneWidget,
        );
        expect(find.textContaining('at least 45 kg'), findsWidgets);
        expect(find.byKey(const Key('quizBook')), findsNothing);
        expect(find.byKey(const Key('quizBookLater')), findsNothing);
      },
    );

    testWidgets('resting after a donation: says the rest, from the history', (
      tester,
    ) async {
      await pump(tester, now: DateTime(2026, 9, 10));
      expect(find.textContaining('more days of rest'), findsOneWidget);
      await weigh(tester, '62');
      await check(tester);
      expect(find.textContaining('still resting'), findsOneWidget);
      expect(find.textContaining('29 Oct 2026'), findsWidgets);
    });

    testWidgets('too young: waits for the 18th birthday', (tester) async {
      await pump(tester, now: DateTime(2015, 1, 1));
      expect(find.text('14 years old'), findsOneWidget);
      await weigh(tester, '50');
      await check(tester);
      expect(find.textContaining('at least 18'), findsOneWidget);
      expect(find.byKey(const Key('quizBookLater')), findsOneWidget);
    });

    testWidgets('Change my answers goes back to the questions', (tester) async {
      await pump(tester);
      await weigh(tester, '62');
      await check(tester);
      await tester.tap(find.byKey(const Key('quizAgain')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('quizCheck')), findsOneWidget);
      expect(find.byKey(const Key('quizVerdict')), findsNothing);
      // The weight is still there.
      expect(find.text('62'), findsOneWidget);
    });

    testWidgets('the Home tab has a link that opens the quiz', (tester) async {
      tester.view.physicalSize = const Size(900, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      FlutterSecureStorage.setMockInitialValues({});
      final auth = AuthProvider();
      await auth.loginWithMockUser();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: auth,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: HomeTab()),
            routes: {
              AppRoutes.eligibilityQuiz: (_) => const EligibilityQuizScreen(),
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const Key('openEligibilityQuiz')));
      await tester.pumpAndSettle();
      expect(find.text('Am I eligible?'), findsOneWidget);
      expect(find.byKey(const Key('quizCheck')), findsOneWidget);
    });

    testWidgets('no overflow in a narrow window', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      FlutterSecureStorage.setMockInitialValues({});
      final auth = AuthProvider();
      await auth.loginWithMockUser();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: auth,
          child: MaterialApp(
            theme: AppTheme.light,
            home: EligibilityQuizScreen(now: DateTime(2026, 11, 29)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.enterText(find.byKey(const Key('quizWeight')), '40');
      await tester.ensureVisible(find.byKey(const Key('quizCheck')));
      await tester.tap(find.byKey(const Key('quizCheck')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
