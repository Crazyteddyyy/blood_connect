// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Malay (`ms`).
class AppLocalizationsMs extends AppLocalizations {
  AppLocalizationsMs([String locale = 'ms']) : super(locale);

  @override
  String get navHome => 'Utama';

  @override
  String get navEmergency => 'Kecemasan';

  @override
  String get navAppointments => 'Temujanji';

  @override
  String get navProfile => 'Profil';

  @override
  String get profileTitle => 'Profil';

  @override
  String get editPhoto => 'Edit foto profil';

  @override
  String bloodTypeChip(String type) {
    return 'Jenis darah $type';
  }

  @override
  String get canDonateNow => 'Boleh menderma sekarang';

  @override
  String donateAgain(String date) {
    return 'Derma semula pada $date';
  }

  @override
  String get statDonations => 'Sumbangan';

  @override
  String get statDonated => 'Disumbangkan';

  @override
  String get statLivesHelped => 'Nyawa dibantu';

  @override
  String get sectionAccount => 'Akaun';

  @override
  String get editProfile => 'Edit Profil';

  @override
  String get editProfileSub => 'Foto, nama dan telefon';

  @override
  String get donationHistory => 'Sejarah Derma Darah';

  @override
  String get language => 'Bahasa';

  @override
  String get languageSheetTitle => 'Pilih bahasa';

  @override
  String get sectionNotifications => 'Pemberitahuan';

  @override
  String get emergencyAlerts => 'Amaran Kecemasan';

  @override
  String get emergencyAlertsSub =>
      'Apabila pesakit berhampiran memerlukan jenis darah anda';

  @override
  String get appointmentReminders => 'Peringatan Temujanji';

  @override
  String get appointmentRemindersSub => 'Sehari sebelum setiap tempahan';

  @override
  String get warnAlertsOff =>
      'Dengan amaran dimatikan, anda mungkin terlepas permintaan segera.';

  @override
  String get sectionPrivacy => 'Privasi';

  @override
  String get locationSharing => 'Perkongsian Lokasi';

  @override
  String get locationSharingSub =>
      'Memadankan anda dengan permintaan dan pusat berhampiran';

  @override
  String get warnLocationOff =>
      'Dengan lokasi dimatikan, kami tidak dapat mencari permintaan berhampiran anda.';

  @override
  String get logOut => 'Log Keluar';

  @override
  String get logOutTitle => 'Log keluar?';

  @override
  String get logOutMessage =>
      'Anda tidak akan menerima amaran kecemasan sehingga anda log masuk semula.';

  @override
  String get cancel => 'Batal';
}
