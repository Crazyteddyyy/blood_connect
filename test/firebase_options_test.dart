import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/firebase_options.dart';

void main() {
  const web = DefaultFirebaseOptions.web;
  const android = DefaultFirebaseOptions.android;

  test('web and Android point at the same Firebase project', () {
    expect(web.projectId, 'blood-connect-5433d');
    expect(android.projectId, web.projectId);
    expect(android.messagingSenderId, web.messagingSenderId);
    expect(android.storageBucket, web.storageBucket);
  });

  test('app ids belong to this project and the right kind of app', () {
    // "1:<project number>:<kind>:<id>"
    expect(web.appId, startsWith('1:${web.messagingSenderId}:web:'));
    expect(android.appId, startsWith('1:${android.messagingSenderId}:android:'));
  });

  test('the website login address is the project\'s', () {
    expect(web.authDomain, '${web.projectId}.firebaseapp.com');
  });

  test('nothing was left empty', () {
    for (final o in [web, android]) {
      expect(o.apiKey, startsWith('AIza'));
      expect(o.apiKey.length, 39);
    }
  });

  test('the Android values match google-services.json', () {
    final file = File('android/app/google-services.json');
    expect(file.existsSync(), isTrue,
        reason: 'google-services.json must sit in android/app/');
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final client = (json['client'] as List).first as Map<String, dynamic>;
    expect(json['project_info']['project_id'], android.projectId);
    expect(client['client_info']['mobilesdk_app_id'], android.appId);
    expect(client['client_info']['android_client_info']['package_name'],
        'com.example.blood_connect');
    expect(client['api_key'][0]['current_key'], android.apiKey);
  });

  test('a test run (Android by default) picks the Android settings', () {
    expect(DefaultFirebaseOptions.currentPlatform, android);
  });
}