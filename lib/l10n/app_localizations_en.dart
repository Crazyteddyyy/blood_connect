// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get navHome => 'Home';

  @override
  String get navEmergency => 'Emergency';

  @override
  String get navAppointments => 'Appointments';

  @override
  String get navProfile => 'Profile';

  @override
  String get profileTitle => 'Profile';

  @override
  String get editPhoto => 'Edit profile photo';

  @override
  String bloodTypeChip(String type) {
    return 'Blood type $type';
  }

  @override
  String get canDonateNow => 'Can donate now';

  @override
  String donateAgain(String date) {
    return 'Donate again $date';
  }

  @override
  String get statDonations => 'Donations';

  @override
  String get statDonated => 'Donated';

  @override
  String get statLivesHelped => 'Lives helped';

  @override
  String get sectionAccount => 'Account';

  @override
  String get editProfile => 'Edit Profile';

  @override
  String get editProfileSub => 'Photo, name and phone';

  @override
  String get donationHistory => 'Donation History';

  @override
  String get language => 'Language';

  @override
  String get languageSheetTitle => 'Choose language';

  @override
  String get sectionNotifications => 'Notifications';

  @override
  String get emergencyAlerts => 'Emergency Alerts';

  @override
  String get emergencyAlertsSub =>
      'When a patient near you needs your blood type';

  @override
  String get appointmentReminders => 'Appointment Reminders';

  @override
  String get appointmentRemindersSub => 'The day before each booking';

  @override
  String get warnAlertsOff => 'With alerts off, you may miss urgent requests.';

  @override
  String get sectionPrivacy => 'Privacy';

  @override
  String get locationSharing => 'Location Sharing';

  @override
  String get locationSharingSub =>
      'Matches you with requests and centres near you';

  @override
  String get warnLocationOff =>
      'With location off, we can\'t find requests near you.';

  @override
  String get logOut => 'Log Out';

  @override
  String get logOutTitle => 'Log out?';

  @override
  String get logOutMessage =>
      'You will stop getting emergency alerts until you log in again.';

  @override
  String get cancel => 'Cancel';
}
