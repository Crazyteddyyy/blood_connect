import 'demo_donors.dart';

/// Everything else in the demo, besides the donors: hospitals, blood stock,
/// emergency requests with donor replies, campaigns, and appointments.
///
/// All of it is plain data. Donors are named by their place in [demoDonors]
/// (0 is the first). Every id starts with `demo-`, which is how "Remove demo
/// data" finds them, and how the rules know an admin may delete them.

const demoIdPrefix = 'demo-';

// ── Hospitals ───────────────────────────────────────────────────────────────

class DemoHospital {
  final String id;
  final String name;
  final String email;
  const DemoHospital(this.id, this.name, this.email);
}

const demoHospitals = <DemoHospital>[
  DemoHospital(
    'demo-hkl',
    'Hospital Kuala Lumpur',
    'demo.hkl@$demoEmailDomain',
  ),
  DemoHospital(
    'demo-selayang',
    'Hospital Selayang',
    'demo.selayang@$demoEmailDomain',
  ),
  DemoHospital(
    'demo-hukm',
    'Hospital Canselor Tuanku Muhriz UKM',
    'demo.hukm@$demoEmailDomain',
  ),
];

// ── Blood stock ─────────────────────────────────────────────────────────────

/// Some types are low, so the "low stock" warnings show.
const demoStock = <String, int>{
  'A+': 42,
  'A-': 9,
  'B+': 38,
  'B-': 6,
  'AB+': 14,
  'AB-': 3,
  'O+': 55,
  'O-': 4,
};

// ── Emergency requests ──────────────────────────────────────────────────────

class DemoReply {
  final int donor;

  /// onTheWay, arrived, donated or cancelled.
  final String status;
  const DemoReply(this.donor, this.status);
}

class DemoRequest {
  final String id;

  /// 0 to 2 are [demoHospitals]. 3 is a real hospital from your database,
  /// if there is one (so its staff see something), or the first demo one.
  final int hospital;
  final String bloodGroup;
  final int needed;
  final String urgency; // critical, high or today
  final String note;
  final int postedHoursAgo;

  /// Null while the request is still open.
  final int? closedHoursAgo;
  final List<DemoReply> replies;

  const DemoRequest(
    this.id,
    this.hospital,
    this.bloodGroup,
    this.needed,
    this.urgency,
    this.note,
    this.postedHoursAgo,
    this.replies, {
    this.closedHoursAgo,
  });
}

const demoRequests = <DemoRequest>[
  DemoRequest(
    'demo-req-1',
    0,
    'O-',
    3,
    'critical',
    'Road accident. Surgery has started and the patient is losing blood.',
    3,
    [DemoReply(5, 'onTheWay'), DemoReply(17, 'arrived')],
  ),
  DemoRequest(
    'demo-req-2',
    1,
    'A+',
    4,
    'high',
    'Patient going into heart surgery tomorrow morning.',
    26,
    [
      DemoReply(1, 'onTheWay'),
      DemoReply(6, 'arrived'),
      DemoReply(14, 'onTheWay'),
    ],
  ),
  DemoRequest(
    'demo-req-3',
    2,
    'B+',
    2,
    'today',
    'Mother after a difficult birth needs a transfusion today.',
    6,
    [DemoReply(2, 'onTheWay')],
  ),
  DemoRequest(
    'demo-req-4',
    3,
    'O+',
    5,
    'high',
    'Dengue patients with very low platelets and blood counts.',
    50,
    [
      DemoReply(0, 'arrived'),
      DemoReply(3, 'onTheWay'),
      DemoReply(9, 'onTheWay'),
      DemoReply(12, 'cancelled'),
    ],
  ),
  DemoRequest(
    'demo-req-5',
    0,
    'AB+',
    2,
    'high',
    'Cancer patient before chemotherapy.',
    150,
    [DemoReply(4, 'donated'), DemoReply(19, 'donated')],
    closedHoursAgo: 120,
  ),
  DemoRequest(
    'demo-req-6',
    1,
    'B-',
    2,
    'critical',
    'Rare type needed after an emergency operation.',
    240,
    [DemoReply(7, 'donated')],
    closedHoursAgo: 200,
  ),
  DemoRequest(
    'demo-req-7',
    3,
    'A+',
    3,
    'today',
    'Planned surgery. Blood needed before the end of the day.',
    100,
    [
      DemoReply(22, 'donated'),
      DemoReply(24, 'donated'),
      DemoReply(18, 'cancelled'),
    ],
    closedHoursAgo: 80,
  ),
];

// ── Campaigns ───────────────────────────────────────────────────────────────

class DemoCampaign {
  final String id;
  final String title;
  final String location;
  final String description;

  /// Days from today. Negative is the past.
  final int startDay;
  final int endDay;
  final List<String> bloodGroups;
  final bool closed;

  /// The cover picture: two colours, and a short line under the title.
  final int colorA;
  final int colorB;
  final String subtitle;
  final List<int> joined;
  final List<int> reminders;

  const DemoCampaign({
    required this.id,
    required this.title,
    required this.location,
    required this.description,
    required this.startDay,
    required this.endDay,
    required this.bloodGroups,
    required this.colorA,
    required this.colorB,
    required this.subtitle,
    this.closed = false,
    this.joined = const [],
    this.reminders = const [],
  });
}

const _allTypes = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

const demoCampaigns = <DemoCampaign>[
  DemoCampaign(
    id: 'demo-camp-1',
    title: 'World Blood Donor Day Drive',
    location: 'Pusat Darah Negara, Kuala Lumpur',
    description:
        'Join us for the biggest blood drive of the year. Free '
        'health check, refreshments and a thank-you gift for every donor.',
    startDay: -2,
    endDay: 5,
    bloodGroups: ['O+', 'O-', 'A+', 'B+'],
    colorA: 0xFFC62828,
    colorB: 0xFF6A1B1B,
    subtitle: 'Give blood. Give hope.',
    joined: [0, 1, 2, 3, 5, 6, 9, 12, 14, 16, 17, 18, 22],
    reminders: [1, 6, 9],
  ),
  DemoCampaign(
    id: 'demo-camp-2',
    title: 'Campus Blood Drive at UM',
    location: 'Dewan Tunku Canselor, Universiti Malaya',
    description:
        'Students and staff, come and donate between lectures. '
        'Bring your IC and eat well before you come.',
    startDay: 9,
    endDay: 10,
    bloodGroups: _allTypes,
    colorA: 0xFF1565C0,
    colorB: 0xFF0D2B5C,
    subtitle: 'Every student can save a life',
    joined: [3, 10, 13, 19, 24],
    reminders: [3, 13],
  ),
  DemoCampaign(
    id: 'demo-camp-3',
    title: 'Ramadan Giving Drive',
    location: 'Masjid Wilayah Persekutuan, Kuala Lumpur',
    description:
        'A special evening drive after iftar. Blood stock runs low '
        'during the fasting month, so every donor counts.',
    startDay: -30,
    endDay: -28,
    bloodGroups: _allTypes,
    colorA: 0xFF2E7D32,
    colorB: 0xFF0F3D12,
    subtitle: 'Share the blessing',
    joined: [0, 3, 5, 8, 11, 13, 17, 24],
  ),
  DemoCampaign(
    id: 'demo-camp-4',
    title: 'Mid Valley Mall Pop-up',
    location: 'Mid Valley Megamall, Level 3 Atrium',
    description:
        'Donate while you shop. A mobile unit will be set up in '
        'the atrium, with air conditioning and drinks for donors.',
    startDay: 20,
    endDay: 21,
    bloodGroups: ['O-', 'B-', 'A-', 'AB-'],
    colorA: 0xFFEF6C00,
    colorB: 0xFF8A3A00,
    subtitle: 'Rare types needed',
    joined: [2, 4, 7, 10],
    reminders: [2],
  ),
  DemoCampaign(
    id: 'demo-camp-5',
    title: 'Hospital Staff Drive',
    location: 'Hospital Kuala Lumpur, Block C',
    description:
        'A drive for hospital staff and their families. This '
        'drive was closed early because enough blood was collected.',
    startDay: -10,
    endDay: -7,
    bloodGroups: ['O+', 'A+', 'B+'],
    colorA: 0xFF6A1B9A,
    colorB: 0xFF2E0A4A,
    subtitle: 'Thank you, we reached our goal',
    closed: true,
    joined: [1, 6, 14, 16],
  ),
];

// ── Appointments ────────────────────────────────────────────────────────────

class DemoBooking {
  final int donor;

  /// Days from today. Negative is the past.
  final int day;
  final int hour;
  final int minute;

  /// wholeBlood, platelets or plasma.
  final String type;

  /// confirmed, noShow or cancelled. (Completed ones come from each donor's
  /// history in [demoDonors].)
  final String status;
  final bool healthChecked;

  const DemoBooking(
    this.donor,
    this.day,
    this.hour,
    this.minute,
    this.type,
    this.status, {
    this.healthChecked = false,
  });
}

const demoBookings = <DemoBooking>[
  // Today: some are already past, so they wait to be marked.
  DemoBooking(1, 0, 9, 30, 'wholeBlood', 'confirmed', healthChecked: true),
  DemoBooking(3, 0, 11, 0, 'wholeBlood', 'confirmed', healthChecked: true),
  DemoBooking(9, 0, 18, 0, 'platelets', 'confirmed'),
  // Coming up. Donor 0 gave 20 days ago, so this one has a heads-up.
  DemoBooking(6, 1, 10, 0, 'wholeBlood', 'confirmed', healthChecked: true),
  DemoBooking(13, 1, 15, 0, 'wholeBlood', 'confirmed'),
  DemoBooking(0, 2, 16, 30, 'wholeBlood', 'confirmed', healthChecked: true),
  DemoBooking(18, 3, 9, 0, 'wholeBlood', 'confirmed', healthChecked: true),
  DemoBooking(22, 5, 16, 0, 'wholeBlood', 'confirmed'),
  DemoBooking(24, 8, 11, 0, 'plasma', 'confirmed', healthChecked: true),
  // Did not come, and cancelled.
  DemoBooking(19, -3, 10, 0, 'wholeBlood', 'noShow'),
  DemoBooking(11, -12, 14, 0, 'wholeBlood', 'noShow'),
  DemoBooking(12, -5, 9, 0, 'wholeBlood', 'cancelled'),
  DemoBooking(2, 4, 10, 0, 'wholeBlood', 'cancelled'),
];

/// One booking, ready to write.
class DemoAppointment {
  final String id;
  final int donor;
  final DateTime at;
  final String type;
  final String status;
  final bool healthChecked;
  const DemoAppointment(
    this.id,
    this.donor,
    this.at,
    this.type,
    this.status,
    this.healthChecked,
  );
}

/// Every demo appointment as of [now]: first each donor's past donations
/// (completed), then [demoBookings]. The ids depend only on the order, so the
/// same ones are found again when the demo data is removed.
List<DemoAppointment> demoAppointments(DateTime now) {
  final list = <DemoAppointment>[];
  var n = 0;
  for (var i = 0; i < demoDonors.length; i++) {
    final d = demoDonors[i];
    for (final daysAgo in d.history) {
      list.add(
        DemoAppointment(
          '${demoIdPrefix}appt-${++n}',
          i,
          DateTime(now.year, now.month, now.day - daysAgo, 9 + n % 8, 0),
          d.platelets ? 'platelets' : 'wholeBlood',
          'completed',
          n.isEven,
        ),
      );
    }
  }
  for (final b in demoBookings) {
    list.add(
      DemoAppointment(
        '${demoIdPrefix}appt-${++n}',
        b.donor,
        DateTime(now.year, now.month, now.day + b.day, b.hour, b.minute),
        b.type,
        b.status,
        b.healthChecked,
      ),
    );
  }
  return list;
}
