/// Pretend donors for the demo. Each gets a real login, so you can sign in as
/// any of them on the phone: `demo.donor1@bloodconnect.demo` and so on, all
/// with [demoPassword].
///
/// The list is plain data. [history] is how many days ago each donation was,
/// newest first. The last part of the demo data uses the same list to make
/// the matching appointments, so the numbers agree everywhere.
class DemoDonor {
  final String name;
  final String bloodGroup;

  /// ISO date, `yyyy-MM-dd`.
  final String dateOfBirth;

  /// Rounded to 2 decimals, about 1 km, like the app shares.
  final double lat;
  final double lng;

  /// Days ago, newest first.
  final List<int> history;
  final bool platelets;
  final bool disabled;

  const DemoDonor(
    this.name,
    this.bloodGroup,
    this.dateOfBirth,
    this.lat,
    this.lng, {
    this.history = const [],
    this.platelets = false,
    this.disabled = false,
  });
}

/// The ending of every demo email. Nothing real can have it.
const demoEmailDomain = 'bloodconnect.demo';

/// One password for all demo donors, so they are easy to log into.
const demoPassword = 'Demo@12345';

/// `demo.donor1@bloodconnect.demo` for the first donor.
String demoEmailFor(int index) => 'demo.donor${index + 1}@$demoEmailDomain';

/// A made-up Malaysian IC number from the birth date: `YYMMDD-14-####`.
String demoIcFor(int index, String dateOfBirth) {
  final p = dateOfBirth.split('-');
  final tail = (1000 + index * 37 % 9000).toString().padLeft(4, '0');
  return '${p[0].substring(2)}${p[1]}${p[2]}-14-$tail';
}

/// `012-3456789` style, different for each donor.
String demoPhoneFor(int index) =>
    '01${index % 4 + 2}-${(3100000 + index * 137911) % 9000000 + 1000000}';

const demoDonors = <DemoDonor>[
  DemoDonor(
    'Aisyah Rahman',
    'O+',
    '1998-03-12',
    3.13,
    101.67,
    history: [20, 150],
  ),
  DemoDonor('Lim Wei Jie', 'A+', '2001-07-25', 3.08, 101.74),
  DemoDonor(
    'Muthu Krishnan',
    'B+',
    '1990-11-02',
    3.10,
    101.61,
    history: [95, 230],
  ),
  DemoDonor('Nurul Huda', 'O+', '2003-01-18', 3.15, 101.76),
  DemoDonor(
    'Tan Mei Ling',
    'AB+',
    '1995-05-30',
    3.21,
    101.64,
    history: [60, 170],
  ),
  DemoDonor(
    'Ahmad Faiz',
    'O-',
    '1988-09-09',
    3.20,
    101.72,
    history: [5, 100, 200],
  ),
  DemoDonor('Priya Nair', 'A+', '1999-12-21', 3.05, 101.59, history: [130]),
  DemoDonor('Daniel Wong', 'B-', '1993-04-14', 3.08, 101.52),
  DemoDonor(
    'Siti Zulaikha',
    'A-',
    '1997-08-03',
    3.04,
    101.45,
    history: [40, 140],
  ),
  DemoDonor(
    'Kumar Selvam',
    'O+',
    '1985-02-27',
    3.03,
    101.62,
    history: [110, 205, 300],
    platelets: true,
  ),
  DemoDonor('Chong Wei Han', 'B+', '2000-06-16', 3.25, 101.65, history: [85]),
  DemoDonor('Farah Aziz', 'AB-', '1996-10-10', 3.07, 101.69),
  DemoDonor('Ravi Chandran', 'O+', '1992-01-05', 3.17, 101.65, history: [160]),
  DemoDonor('Nur Izzati', 'B+', '2002-03-29', 3.06, 101.70, history: [30]),
  DemoDonor('Jason Lee', 'A+', '1991-07-07', 2.92, 101.65, history: [120, 250]),
  DemoDonor('Hana Abdullah', 'O+', '1994-12-01', 2.99, 101.79, disabled: true),
  DemoDonor(
    'Lee Siew Ling',
    'B+',
    '1989-05-19',
    3.20,
    101.74,
    history: [15, 105, 195],
  ),
  DemoDonor('Mohd Hafiz', 'O-', '1998-09-23', 3.15, 101.62, history: [175]),
  DemoDonor('Sharmila Devi', 'A+', '1987-11-11', 3.18, 101.69, history: [70]),
  DemoDonor('Ong Kai Xin', 'AB+', '2004-02-08', 3.18, 101.70),
  // Too old to give (66).
  DemoDonor(
    'Zainal Abidin',
    'O+',
    '1960-03-10',
    3.19,
    101.67,
    history: [140, 235],
  ),
  // Too young to give (17).
  DemoDonor('Amirul Hakim', 'B-', '2009-06-15', 3.15, 101.63),
  DemoDonor('Tay Li Wen', 'A+', '1994-08-17', 2.97, 101.78, history: [50, 150]),
  DemoDonor(
    'Rajesh Kumar',
    'O+',
    '1986-04-30',
    3.02,
    101.72,
    history: [100],
    disabled: true,
  ),
  DemoDonor('Nadia Syafiqah', 'A+', '2000-10-26', 3.32, 101.57, history: [10]),
];
