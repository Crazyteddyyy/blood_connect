// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get navHome => '首页';

  @override
  String get navEmergency => '紧急';

  @override
  String get navAppointments => '预约';

  @override
  String get navProfile => '我的';

  @override
  String get profileTitle => '个人资料';

  @override
  String get editPhoto => '编辑头像';

  @override
  String bloodTypeChip(String type) {
    return '血型 $type';
  }

  @override
  String get canDonateNow => '现在可以献血';

  @override
  String donateAgain(String date) {
    return '$date 可再次献血';
  }

  @override
  String get statDonations => '献血次数';

  @override
  String get statDonated => '献血量';

  @override
  String get statLivesHelped => '帮助的生命';

  @override
  String get sectionAccount => '账户';

  @override
  String get editProfile => '编辑个人资料';

  @override
  String get editProfileSub => '头像、姓名和电话';

  @override
  String get donationHistory => '献血记录';

  @override
  String get language => '语言';

  @override
  String get languageSheetTitle => '选择语言';

  @override
  String get sectionNotifications => '通知';

  @override
  String get emergencyAlerts => '紧急提醒';

  @override
  String get emergencyAlertsSub => '附近的患者需要您的血型时通知您';

  @override
  String get appointmentReminders => '预约提醒';

  @override
  String get appointmentRemindersSub => '每次预约的前一天';

  @override
  String get warnAlertsOff => '关闭提醒后，您可能会错过紧急求助。';

  @override
  String get sectionPrivacy => '隐私';

  @override
  String get locationSharing => '位置共享';

  @override
  String get locationSharingSub => '为您匹配附近的求助和献血中心';

  @override
  String get warnLocationOff => '关闭位置后，我们无法找到您附近的求助。';

  @override
  String get logOut => '退出登录';

  @override
  String get logOutTitle => '要退出登录吗？';

  @override
  String get logOutMessage => '退出后，您将不会收到紧急提醒，直到重新登录。';

  @override
  String get cancel => '取消';
}
