// FYP Chapter 4 section 4.5 unit test cases, run as REAL automated tests.
//
// Each test below maps to one numbered case in the report (tag in the test
// name). Where the app behaves differently from the report's expectation, the
// test asserts the REAL behaviour and a comment records the difference; lib/ is
// never edited.
import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/services/location_service.dart';
import 'package:blood_connect/core/services/routing_service.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/core/utils/validators.dart';
import 'package:blood_connect/data/admin/firestore_bank_order_repository.dart';
import 'package:blood_connect/data/admin/firestore_stock_repository.dart';
import 'package:blood_connect/data/auth/firebase_staff_creator.dart';
import 'package:blood_connect/data/appointments/firestore_appointment_repository.dart';
import 'package:blood_connect/features/admin/admin_models.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';
import 'package:blood_connect/features/appointments/appointment_feed.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:blood_connect/features/appointments/screens/cancel_appointment_screen.dart';
import 'package:blood_connect/features/auth/auth_backend.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/auth/user_model.dart';
import 'package:blood_connect/features/campaigns/campaign_model.dart';
import 'package:blood_connect/features/campaigns/widgets/campaign_widgets.dart';
import 'package:blood_connect/features/emergency/emergency_feed.dart';
import 'package:blood_connect/features/history/screens/history_screen.dart';
import 'package:blood_connect/features/hospital/hospital_models.dart';
import 'package:blood_connect/features/hospital/hospital_provider.dart';
import 'package:blood_connect/features/map/screens/directions_screen.dart';
import 'package:blood_connect/features/profile/screens/edit_profile_screen.dart';
import 'package:blood_connect/data/requests/firestore_request_repository.dart';
import 'package:blood_connect/features/home/screens/home_screen.dart';
import 'package:blood_connect/web/new_request_dialog.dart';
import 'package:blood_connect/web/request_detail_panel.dart';

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 100));

const _donor = UserModel(
  id: 'donor-1',
  name: 'Ali',
  email: 'ali@x.com',
  phone: '0123456789',
  icNumber: '000101101234',
  bloodGroup: 'O+',
  dateOfBirth: '2000-01-01',
  role: 'donor',
);

void _phone(WidgetTester tester, {double h = 2600}) {
  tester.view.physicalSize = Size(1080, h);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
  });

  // ── REG3 / REG7: registration validators ─────────────────────────────────
  group('Register validators', () {
    test('REG3 short name is refused', () {
      expect(Validators.name('A'), 'Name must be at least 2 characters');
    });

    test('REG7 missing blood group is refused', () {
      expect(Validators.bloodGroup(null), 'Please select your blood group');
      expect(Validators.bloodGroup(''), 'Please select your blood group');
    });
  });

  // ── EP3: locked identity/medical fields on Edit Profile ───────────────────
  testWidgets('EP3 IC, blood type and date of birth are locked on Edit Profile',
      (tester) async {
    _phone(tester);
    final auth = AuthProvider();
    await auth.loginWithMockUser();
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const EditProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final user = auth.user!;
    // Only Name and Phone are editable text fields; IC/DoB/Blood Type are
    // plain locked rows (not TextFields) each shown with a lock icon.
    expect(find.text('LOCKED DETAILS'), findsOneWidget);
    expect(find.text('IC Number'), findsOneWidget);
    expect(find.text('Date of Birth'), findsOneWidget);
    expect(find.text('Blood Type'), findsOneWidget);
    expect(find.text(user.icNumber), findsOneWidget);
    expect(find.text(user.bloodGroup), findsWidgets);
    // The two editable fields exist; IC / blood type have none to type into.
    expect(find.byType(TextFormField), findsNWidgets(2)); // Name, Phone
    expect(find.byIcon(Icons.lock_outline), findsNWidgets(4));
    // The exact locked note.
    expect(
      find.text(
        'Blood type is confirmed by hospital staff after a blood test. '
        'To change locked details, contact your blood bank.',
      ),
      findsOneWidget,
    );
  });

  // ── RC5: Cancel confirm disabled until a reason is picked ─────────────────
  testWidgets('RC5 confirm Cancel is disabled until a reason is picked',
      (tester) async {
    _phone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const CancelAppointmentScreen(),
      ),
    );
    await tester.pumpAndSettle();

    OutlinedButton confirmBtn() => tester.widget<OutlinedButton>(
          find.widgetWithText(OutlinedButton, 'Yes, Cancel Appointment'),
        );
    // No reason picked yet → disabled.
    expect(confirmBtn().onPressed, isNull);

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Feeling unwell').last);
    await tester.pumpAndSettle();
    // Reason picked → enabled.
    expect(confirmBtn().onPressed, isNotNull);
  });

  // ── HI2: History stats for two completed donations ────────────────────────
  testWidgets('HI2 History shows count 2, litres total and 6 lives',
      (tester) async {
    _phone(tester);
    final db = FakeFirebaseFirestore();
    final repo = FirestoreAppointmentRepository(firestore: db);
    Future<void> seed(DateTime when) => repo.book(AdminAppointment(
          id: repo.newId(),
          donorId: 'donor-1',
          centreId: 'hkl',
          dateTime: when,
          type: DonationType.wholeBlood,
          status: AppointmentOutcome.completed,
        ));
    await tester.runAsync(() async {
      await seed(DateTime(2026, 3, 1, 10));
      await seed(DateTime(2026, 9, 1, 10));
    });
    final feed = AppointmentFeed(repo)..attach(_donor);
    await tester.runAsync(_settle);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppointmentFeed>.value(
        value: feed,
        child: MaterialApp(theme: AppTheme.light, home: const HistoryScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // Two whole-blood donations: 450 mL each → 0.9 L, 2 × 3 = 6 lives.
    expect(find.text('2'), findsOneWidget); // TOTAL
    expect(find.text('0.9L'), findsOneWidget); // DONATED
    expect(find.text('6'), findsOneWidget); // LIVES
    expect(find.text('TOTAL'), findsOneWidget);
    expect(find.text('DONATED'), findsOneWidget);
    expect(find.text('LIVES'), findsOneWidget);
    feed.dispose();
  });

  // ── CA2: Remind Me on an upcoming campaign ────────────────────────────────
  testWidgets('CA2 Remind Me shows the reminder snackbar', (tester) async {
    addTearDown(() {
      CampaignModel.reminders.value = {};
      CampaignModel.joined.value = {};
    });
    _phone(tester);
    // camp-003 (UTM Campus Drive) is the upcoming one.
    final upcoming =
        CampaignModel.mock.firstWhere((c) => c.status == CampaignStatus.upcoming);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(child: CampaignActionButton(campaign: upcoming)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Remind Me'), findsOneWidget);
    await tester.tap(find.text('Remind Me'));
    await tester.pump(); // show snackbar
    expect(
      find.text('We will remind you before ${upcoming.title}'),
      findsOneWidget,
    );
  });

  // ── CA4: a closed campaign shows no Join button ───────────────────────────
  testWidgets('CA4 closed campaign shows no Join button', (tester) async {
    _phone(tester);
    const closed = CampaignModel(
      id: 'camp-closed',
      title: 'Past Drive',
      category: 'Blood Drive',
      location: 'KLCC, Kuala Lumpur',
      dateRange: '1 Jan 2026',
      timeRange: '9:00 AM – 5:00 PM',
      organiser: 'Pusat Darah Negara',
      description: 'This campaign has ended.',
      bloodGroupsNeeded: ['O+'],
      joinedCount: 10,
      status: CampaignStatus.closed,
      coverImage: 'assets/images/campaigns/camp_drive.jpg',
      coverGradient: [Color(0xFFC62828), Color(0xFFE53935)],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(child: CampaignActionButton(campaign: closed)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Join'), findsNothing);
    expect(find.text('Remind Me'), findsNothing);
    // Instead it shows a disabled 'Closed' button.
    expect(find.text('Closed'), findsOneWidget);
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Closed'),
          )
          .onPressed,
      isNull,
    );
  });

  // ── PS1: Emergency Alerts off hides the bell count ────────────────────────
  testWidgets('PS1 with Emergency Alerts off the bell count is hidden',
      (tester) async {
    _phone(tester);
    final db = FakeFirebaseFirestore();
    final repo = FirestoreRequestRepository(firestore: db);
    final feed = EmergencyFeed(repo, clock: () => DateTime(2026, 11, 14, 10));
    addTearDown(feed.dispose);

    final auth = AuthProvider();
    await auth.loginWithMockUser(); // an O+ donor, alerts on by default
    feed.attach(auth.user);

    await tester.runAsync(() async {
      // An O+ request this donor can answer → one unseen alert.
      await repo.post(HospitalRequest(
        id: 'x',
        hospitalId: 'new-hosp',
        hospitalName: 'Sunway Medical',
        bloodGroup: 'O+',
        donorsNeeded: 2,
        urgency: Urgency.high,
        postedAt: DateTime.now(),
      ));
      await _settle();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<EmergencyFeed>.value(value: feed),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const HomeScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // Alerts ON: an unseen request shows the active bell with a count badge.
    expect(feed.unseenCount, 1);
    expect(find.byIcon(Icons.notifications_active_outlined), findsOneWidget);
    expect(find.byType(Badge), findsWidgets);

    // Turn Emergency Alerts off.
    await auth.setPreferences(alertsOn: false);
    await tester.pump(const Duration(milliseconds: 100));

    // The count is hidden: the bell falls back to the plain (no-count) icon.
    expect(find.byIcon(Icons.notifications_active_outlined), findsNothing);
    expect(find.byIcon(Icons.notifications_none), findsOneWidget);
    expect(find.byType(Badge), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  // ── DR4: routing failure shows 'Try Again' ────────────────────────────────
  testWidgets('DR4 a failed route shows Try Again', (tester) async {
    _phone(tester, h: 4800);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: DirectionsScreen(
          service: _GrantedLocation(),
          routing: _NoRouteRouting(),
          showMap: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No driving route found.'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Try Again'), findsOneWidget);
  });

  // ── PR2 / PR3: hospital New Emergency Request dialog ───────────────────────
  group('New Emergency Request dialog', () {
    Future<void> openDialog(WidgetTester tester, HospitalProvider provider) async {
      tester.view.physicalSize = const Size(1000, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChangeNotifierProvider<HospitalProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    onPressed: () => showNewRequestDialog(context),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('PR2 More donors is disabled at the 20 donor cap',
        (tester) async {
      expect(HospitalProvider.maxDonorsPerRequest, 20);
      final provider = HospitalProvider();
      addTearDown(provider.dispose);
      await openDialog(tester, provider);

      IconButton moreBtn() => tester.widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('More donors'),
              matching: find.byType(IconButton),
            ),
          );
      // Starts at 3, enabled.
      expect(find.text('3'), findsOneWidget);
      expect(moreBtn().onPressed, isNotNull);
      // Tap up to the max (20): 17 more taps.
      for (var i = 0; i < 17; i++) {
        await tester.tap(find.byTooltip('More donors'));
        await tester.pump();
      }
      expect(find.text('20'), findsOneWidget);
      // At the cap the button is disabled.
      expect(moreBtn().onPressed, isNull);
    });

    testWidgets('PR3 the note field stops at 300 characters', (tester) async {
      expect(HospitalProvider.maxNoteLength, 300);
      final provider = HospitalProvider();
      addTearDown(provider.dispose);
      await openDialog(tester, provider);

      final noteField = find.byType(TextField);
      await tester.enterText(noteField, 'a' * 301);
      await tester.pump();
      final controller =
          tester.widget<TextField>(noteField).controller!;
      expect(controller.text.length, 300);
    });
  });

  // ── TR1: request detail with no responses ─────────────────────────────────
  testWidgets('TR1 request detail with no responses reads No one has responded',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final r = HospitalRequest(
      id: 'r1',
      hospitalId: 'hkl',
      hospitalName: 'Hospital Kuala Lumpur',
      bloodGroup: 'O+',
      donorsNeeded: 3,
      urgency: Urgency.high,
      note: 'Surgery',
      postedAt: DateTime(2026, 11, 14, 10),
    );
    final provider = HospitalProvider(requests: [r], donors: const []);
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<HospitalProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: RequestDetailPanel(requestId: 'r1')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The Responses tab is open by default; with no responses it shows this.
    expect(
      find.text(
        'No one has responded yet. Matching donors were alerted.',
      ),
      findsOneWidget,
    );
  });

  // ── AB2: blood bank ask above the limit is refused ────────────────────────
  test('AB2 asking the blood bank for 25 units is refused at the limit of 20',
      () {
    expect(HospitalProvider.maxUnitsPerAsk, 20);
    final provider = HospitalProvider();
    addTearDown(provider.dispose);
    expect(
      () => provider.askBank('O+', 25),
      throwsA(isA<ArgumentError>().having(
        (e) => e.message,
        'message',
        'Must be 1 to 20',
      )),
    );
    // The in-range boundary is accepted.
    final ok = provider.askBank('O+', 20);
    expect(ok.unitsAsked, 20);
  });

  // ── RP2: a waiting bank order and the Admin "Needs attention" list ────────
  test('RP2 a waiting blood order is NOT listed under Needs attention',
      () async {
    final db = FakeFirebaseFirestore();
    final stock = FirestoreStockRepository(firestore: db);
    final orders = FirestoreBankOrderRepository(firestore: db);
    await stock.set('O+', 10);

    // No mock requests or appointments, so attention would be empty unless a
    // bank order put something there.
    final admin = AdminProvider(
      requests: const [],
      appointments: const [],
      stockRepository: stock,
      bankOrderRepository: orders,
    )..connect();
    final hospital = HospitalProvider(
      hospitalId: 'hkl',
      stockRepository: stock,
      bankOrderRepository: orders,
    )..connect(hospitalName: 'Hospital Kuala Lumpur');
    addTearDown(admin.dispose);
    addTearDown(hospital.dispose);
    await _settle();

    // A hospital asks the blood bank: a waiting order now exists.
    hospital.askBank('O+', 5);
    await _settle();
    expect(admin.waitingOrders, isNotEmpty); // the order is tracked...

    // ...but attentionItems only covers requests needing donors and
    // appointments; there is no AttentionKind for a bank order, so the waiting
    // order never appears under "Needs attention". Assert that real behaviour.
    expect(admin.attentionItems, isEmpty);
    final kinds = admin.attentionItems.map((a) => a.kind).toSet();
    expect(kinds.contains(AttentionKind.requestNeedsDonors), isFalse);
  });

  // ── HO3: creating a hospital staff account ────────────────────────────────
  group('Create hospital staff account', () {
    test('HO3 writes an Active profile', () async {
      final db = FakeFirebaseFirestore();
      final secondary = MockFirebaseAuth();
      await FirebaseStaffCreator(secondaryAuth: secondary, firestore: db)
          .createHospitalStaff(
        name: 'Hospital Selayang',
        email: 'staff@selayang.com',
        hospitalId: 'selayang',
      );
      final doc = (await db.collection('users').get()).docs.single.data();
      expect(doc['isActive'], true);
      expect(doc['role'], 'healthcare');
      expect(doc['hospitalId'], 'selayang');
      // Helper app is signed back out afterwards.
      expect(secondary.currentUser, isNull);
    });

    test('HO3 sends the set-password (reset) email', () async {
      // Make sendPasswordResetEmail throw: the creator only reaches the
      // "account was made, but the email ... could not be sent" failure if it
      // actually called sendPasswordResetEmail. That proves the call happens.
      final db = FakeFirebaseFirestore();
      final secondary = MockFirebaseAuth();
      whenCalling(Invocation.method(#sendPasswordResetEmail, null))
          .on(secondary)
          .thenThrow(FirebaseAuthException(code: 'network-request-failed'));
      await expectLater(
        FirebaseStaffCreator(secondaryAuth: secondary, firestore: db)
            .createHospitalStaff(
          name: 'X',
          email: 'x@y.com',
          hospitalId: 'hosp-1',
        ),
        throwsA(isA<AuthFailure>().having(
          (e) => e.message,
          'message',
          contains('email to set a'),
        )),
      );
    });
  });
}

// ─── Test doubles for DR4 ─────────────────────────────────────────────────────
class _GrantedLocation extends LocationService {
  @override
  Future<LocationAccess> check() async => LocationAccess.granted;

  @override
  Future<Position> currentPosition() async => Position(
        latitude: 3.14,
        longitude: 101.7,
        timestamp: DateTime(2026),
        accuracy: 5,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );

  @override
  Stream<Position> positionStream() => const Stream.empty();
}

class _NoRouteRouting extends RoutingService {
  @override
  Future<List<RouteResult>> route(LatLng from, LatLng to) async =>
      throw const RoutingException('No driving route found.');
}
