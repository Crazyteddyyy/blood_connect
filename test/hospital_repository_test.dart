import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blood_connect/data/admin/firestore_hospital_repository.dart';
import 'package:blood_connect/features/admin/admin_models.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';
import 'package:blood_connect/features/admin/hospital_repository.dart';

/// A repository that answers from memory and can be told to fail.
class _MemoryRepo implements HospitalRepository {
  final _controller = StreamController<List<HospitalAccount>>.broadcast();
  final List<HospitalAccount> list = [];
  bool failWrites = false;
  int ids = 0;

  void push() => _controller.add(List.of(list));

  @override
  Stream<List<HospitalAccount>> watch() => _controller.stream;

  @override
  String newId() => 'id-${ids++}';

  @override
  Future<void> add(HospitalAccount h) async {
    if (failWrites) throw StateError('no');
    list.add(h);
    push();
  }

  @override
  Future<void> setActive(String id, bool active) async {
    if (failWrites) throw StateError('no');
    for (var i = 0; i < list.length; i++) {
      if (list[i].id == id) list[i] = list[i].copyWith(isActive: active);
    }
    push();
  }

  @override
  Future<void> remove(String id) async {
    if (failWrites) throw StateError('no');
    list.removeWhere((h) => h.id == id);
    push();
  }
}

void main() {
  group('FirestoreHospitalRepository', () {
    late FakeFirebaseFirestore db;
    late FirestoreHospitalRepository repo;

    setUp(() {
      db = FakeFirebaseFirestore();
      repo = FirestoreHospitalRepository(firestore: db);
    });

    test(
      'add writes exactly the allowed fields, and watch reads them',
      () async {
        final id = repo.newId();
        await repo.add(
          HospitalAccount(id: id, name: 'Sunway', email: 's@x.com'),
        );
        final doc = await db.collection('hospitals').doc(id).get();
        expect(
          doc.data()!.keys.toSet(),
          FirestoreHospitalRepository.fields.toSet(),
        );
        final list = await repo.watch().first;
        expect(list.single.name, 'Sunway');
        expect(list.single.isActive, true);
      },
    );

    test(
      'disabling a hospital switches off its staff and no one else',
      () async {
        await repo.add(
          const HospitalAccount(id: 'h1', name: 'A', email: 'a@x'),
        );
        await db.collection('users').doc('s1').set({
          'role': 'healthcare',
          'hospitalId': 'h1',
          'isActive': true,
        });
        await db.collection('users').doc('s2').set({
          'role': 'healthcare',
          'hospitalId': 'h2',
          'isActive': true,
        });
        await db.collection('users').doc('d1').set({
          'role': 'donor',
          'isActive': true,
        });

        await repo.setActive('h1', false);
        expect(
          (await db.collection('hospitals').doc('h1').get())['isActive'],
          false,
        );
        expect(
          (await db.collection('users').doc('s1').get())['isActive'],
          false,
        );
        expect(
          (await db.collection('users').doc('s2').get())['isActive'],
          true,
        );
        expect(
          (await db.collection('users').doc('d1').get())['isActive'],
          true,
        );

        await repo.setActive('h1', true);
        expect(
          (await db.collection('users').doc('s1').get())['isActive'],
          true,
        );
      },
    );
  });

  group('AdminProvider with a repository', () {
    test(
      'starts empty and fills from the repository after connect()',
      () async {
        final repo = _MemoryRepo()
          ..list.add(
            const HospitalAccount(id: 'hkl', name: 'KL', email: 'k@x'),
          );
        final admin = AdminProvider(hospitalRepository: repo);
        expect(admin.hospitals, isEmpty);
        admin.connect();
        repo.push();
        await Future<void>.delayed(Duration.zero);
        expect(admin.hospitals.single.id, 'hkl');
        admin.dispose();
      },
    );

    test('create and disable go to the repository', () async {
      final repo = _MemoryRepo();
      final admin = AdminProvider(hospitalRepository: repo)..connect();
      final id = admin.newHospitalId();
      final h = admin.createHospital(
        name: 'Sunway',
        email: 's@x.com',
        by: 'Admin',
        id: id,
      );
      expect(h.id, id);
      await Future<void>.delayed(Duration.zero);
      expect(repo.list.single.id, id);

      admin.setHospitalActive(id, false, by: 'Admin');
      await Future<void>.delayed(Duration.zero);
      expect(repo.list.single.isActive, false);
      admin.dispose();
    });

    test('only a disabled hospital can be deleted', () async {
      final repo = _MemoryRepo();
      final admin = AdminProvider(hospitalRepository: repo)..connect();
      final id = admin.newHospitalId();
      admin.createHospital(name: 'Sunway', email: 's@x.com', by: 'A', id: id);
      await Future<void>.delayed(Duration.zero);

      expect(() => admin.removeHospital(id, by: 'A'), throwsStateError);
      expect(repo.list, isNotEmpty);

      admin.setHospitalActive(id, false, by: 'A');
      admin.removeHospital(id, by: 'A');
      await Future<void>.delayed(Duration.zero);
      expect(repo.list, isEmpty);
      expect(admin.hospitalById(id), isNull);
      admin.dispose();
    });

    test('a failed save says so', () async {
      final repo = _MemoryRepo()..failWrites = true;
      final admin = AdminProvider(hospitalRepository: repo)..connect();
      admin.createHospital(name: 'Sunway', email: 's@x.com', by: 'Admin');
      await Future<void>.delayed(Duration.zero);
      expect(admin.hospitalError, isNotNull);
      admin.dispose();
    });
  });
}
