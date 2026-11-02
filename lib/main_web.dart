import 'package:flutter/material.dart';
import 'web/hospital_web_app.dart';

/// The hospital website.
/// Run: flutter run -d chrome -t lib/main_web.dart
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HospitalWebApp());
}
