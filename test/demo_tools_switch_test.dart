import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blood_connect/data/demo/demo_donors.dart';
import 'package:blood_connect/data/demo/firebase_demo_seeder.dart';
import 'package:blood_connect/features/admin/demo_data_seeder.dart';

void main() {
  test('the empty seeder holds no demo facts, so the menu stays hidden', () {
    const s = NoDemoDataSeeder();
    expect(s.isAvailable, false);
    expect(s.donorCount, 0);
    expect(s.password, isEmpty);
  });

  test('the real seeder tells the menu what it needs', () {
    final s = FirebaseDemoSeeder(adminFirestore: FakeFirebaseFirestore());
    expect(s.donorCount, demoDonors.length);
    expect(s.password, demoPassword);
  });

  test('demo tools are on in a test run, as in flutter run', () {
    expect(kDemoTools, isTrue);
  });
}
