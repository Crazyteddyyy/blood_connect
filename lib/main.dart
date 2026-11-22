import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'app/blood_connect_app.dart';
import 'data/admin/firestore_campaign_repository.dart';
import 'data/appointments/firestore_appointment_repository.dart';
import 'data/auth/firebase_auth_backend.dart';
import 'data/hospital/firestore_donor_location_repository.dart';
import 'data/requests/firestore_request_repository.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(BloodConnectApp(
    backend: FirebaseAuthBackend(),
    requestRepository: FirestoreRequestRepository(),
    campaignRepository: FirestoreCampaignRepository(),
    appointmentRepository: FirestoreAppointmentRepository(),
    donorLocationRepository: FirestoreDonorLocationRepository(),
  ));
}
