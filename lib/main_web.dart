import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'data/auth/firebase_auth_backend.dart';
import 'data/admin/firestore_campaign_repository.dart';
import 'data/appointments/firestore_appointment_repository.dart';
import 'data/admin/firestore_audit_repository.dart';
import 'data/admin/firestore_bank_order_repository.dart';
import 'data/admin/firestore_donor_repository.dart';
import 'data/admin/firestore_stock_repository.dart';
import 'data/admin/firestore_hospital_repository.dart';
import 'data/auth/firebase_staff_creator.dart';
import 'data/demo/firebase_demo_seeder.dart';
import 'data/hospital/firestore_donor_directory.dart';
import 'data/requests/firestore_request_repository.dart';
import 'features/hospital/hospital_provider.dart';
import 'features/admin/admin_provider.dart';
import 'features/admin/demo_data_seeder.dart';
import 'firebase_options.dart';
import 'web/staff_web_app.dart';

/// The hospital website.
/// Run: flutter run -d chrome -t lib/main_web.dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final requests = FirestoreRequestRepository();
  final stock = FirestoreStockRepository();
  final orders = FirestoreBankOrderRepository();
  runApp(
    StaffWebApp(
      backend: FirebaseAuthBackend(),
      staffCreator: FirebaseStaffCreator(),
      // Only in development builds. The live site has no Demo data menu.
      demoSeeder: kDemoTools ? FirebaseDemoSeeder() : null,
      admin: AdminProvider(
        hospitalRepository: FirestoreHospitalRepository(),
        requestRepository: requests,
        donorRepository: FirestoreDonorRepository(),
        campaignRepository: FirestoreCampaignRepository(),
        appointmentRepository: FirestoreAppointmentRepository(),
        stockRepository: stock,
        bankOrderRepository: orders,
        auditRepository: FirestoreAuditRepository(),
      ),
      hospital: HospitalProvider(
        repository: requests,
        donorDirectory: FirestoreDonorDirectory(),
        stockRepository: stock,
        bankOrderRepository: orders,
      ),
    ),
  );
}