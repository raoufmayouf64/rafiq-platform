enum AttStatus { present, absent, late, excused, dropped }

extension AttStatusX on AttStatus {
  String get label => switch (this) {
        AttStatus.present => 'حاضر',
        AttStatus.absent => 'غائب',
        AttStatus.late => 'متأخر',
        AttStatus.excused => 'مبرر',
        AttStatus.dropped => 'منقطع',
      };
  String get short => switch (this) {
        AttStatus.present => 'ح',
        AttStatus.absent => 'غ',
        AttStatus.late => 'ت',
        AttStatus.excused => 'م',
        AttStatus.dropped => 'ق',
      };
  AttStatus get next => AttStatus.values[(index + 1) % AttStatus.values.length];

  static AttStatus parse(String? s) => AttStatus.values.firstWhere(
        (e) => e.name == s,
        orElse: () => AttStatus.present,
      );
}

/// Fixed year choices so a student and a teacher always write the same value.
const kYears = ['ليسانس 1', 'ليسانس 2', 'ليسانس 3', 'ماستر 1', 'ماستر 2'];

class Student {
  final String id;
  final String regNo;
  final String firstName;
  final String lastName;
  final String group;
  final String specialty;
  final String year;
  final String email;
  final String phone;
  final int researchIndex; // index into Course.researchTitles, -1 = none

  const Student({
    required this.id,
    required this.regNo,
    required this.firstName,
    required this.lastName,
    this.group = '',
    this.specialty = '',
    this.year = '',
    this.email = '',
    this.phone = '',
    this.researchIndex = -1,
  });

  Student copyWith({int? researchIndex}) => Student(
        id: id,
        regNo: regNo,
        firstName: firstName,
        lastName: lastName,
        group: group,
        specialty: specialty,
        year: year,
        email: email,
        phone: phone,
        researchIndex: researchIndex ?? this.researchIndex,
      );

  String get fullName => '$lastName $firstName'.trim();

  /// Key used in the public portal projection.
  String get regKey => regKeyOf(regNo);

  /// Matching key for module / specialty / year / group. Both the student
  /// sign-up and the teacher's portal write it, and the rules compare them.
  static String normKey(String v) {
    const ar = '٠١٢٣٤٥٦٧٨٩';
    final b = StringBuffer();
    for (final r in v.toLowerCase().runes) {
      var ch = String.fromCharCode(r);
      final i = ar.indexOf(ch);
      if (i >= 0) ch = '$i';
      if ('أإآ'.contains(ch)) ch = 'ا';
      if (ch == 'ة') ch = 'ه';
      if (ch == 'ى') ch = 'ي';
      if (RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(ch) && !RegExp(r'[\u064B-\u0652\u0640]').hasMatch(ch)) b.write(ch);
    }
    return b.toString();
  }

  /// Group key: "فوج 1", "groupe 1" and "1" all match.
  static String groupKey(String v) =>
      normKey(v).replaceFirst(RegExp(r'^(فوج|groupe|group|g)'), '');

  static String regKeyOf(String reg) =>
      reg.trim().toLowerCase().replaceAll('/', '_').replaceAll(' ', '');

  Map<String, dynamic> toMap() => {
        'regNo': regNo,
        'firstName': firstName,
        'lastName': lastName,
        'group': group,
        'specialty': specialty,
        'year': year,
        'email': email,
        'phone': phone,
        'researchIndex': researchIndex,
      };

  factory Student.fromMap(String id, Map<String, dynamic> m) => Student(
        id: id,
        regNo: (m['regNo'] ?? '').toString(),
        firstName: (m['firstName'] ?? '').toString(),
        lastName: (m['lastName'] ?? '').toString(),
        group: (m['group'] ?? '').toString(),
        specialty: (m['specialty'] ?? '').toString(),
        year: (m['year'] ?? '').toString(),
        email: (m['email'] ?? '').toString(),
        phone: (m['phone'] ?? '').toString(),
        researchIndex: (m['researchIndex'] as num?)?.toInt() ?? -1,
      );
}

class Session {
  final String id;
  final int number;
  final String date; // yyyy-MM-dd

  const Session({required this.id, required this.number, required this.date});

  Map<String, dynamic> toMap() => {'number': number, 'date': date};

  factory Session.fromMap(String id, Map<String, dynamic> m) => Session(
        id: id,
        number: (m['number'] as num?)?.toInt() ?? 0,
        date: (m['date'] ?? '').toString(),
      );
}

class ManualGrades {
  final double? research;
  final double? exam1;
  final double? exam2;
  final double? participation;

  const ManualGrades({this.research, this.exam1, this.exam2, this.participation});

  ManualGrades copyWith({
    Object? research = _keep,
    Object? exam1 = _keep,
    Object? exam2 = _keep,
    Object? participation = _keep,
  }) =>
      ManualGrades(
        research: identical(research, _keep) ? this.research : research as double?,
        exam1: identical(exam1, _keep) ? this.exam1 : exam1 as double?,
        exam2: identical(exam2, _keep) ? this.exam2 : exam2 as double?,
        participation: identical(participation, _keep)
            ? this.participation
            : participation as double?,
      );

  static const Object _keep = Object();

  static double? _within(double? v, double max) =>
      v == null || v < 0 || v > max ? null : v;

  bool get complete =>
      research != null && exam1 != null && exam2 != null && participation != null;

  Map<String, dynamic> toMap() => {
        'research': research,
        'exam1': exam1,
        'exam2': exam2,
        'participation': participation,
      };

  factory ManualGrades.fromMap(Map<String, dynamic> m) => ManualGrades(
        // Marks above a criterion's maximum are leftovers of the old /20
        // scheme; drop them so they are re-entered on the new scales.
        research: _within((m['research'] as num?)?.toDouble(), 6),
        exam1: _within((m['exam1'] as num?)?.toDouble(), 5),
        exam2: _within((m['exam2'] as num?)?.toDouble(), 5),
        participation: _within((m['participation'] as num?)?.toDouble(), 2),
      );
}

class Announcement {
  final String text;
  final String date;
  const Announcement(this.text, this.date);

  Map<String, dynamic> toMap() => {'text': text, 'date': date};
  factory Announcement.fromMap(Map<String, dynamic> m) =>
      Announcement((m['text'] ?? '').toString(), (m['date'] ?? '').toString());
}

class Course {
  final String name;
  final String level;
  final String specialty;
  final String semester;
  final String unit;
  final String hours;
  final String coef;
  final String credit;
  final List<String> objectives;
  final List<String> axes;
  final List<Announcement> announcements;
  final String portalCode;
  final List<String> researchTitles;

  const Course({
    this.name = 'اسم المقياس',
    this.level = '',
    this.specialty = '',
    this.semester = '',
    this.unit = '',
    this.hours = '',
    this.coef = '',
    this.credit = '',
    this.objectives = const [],
    this.axes = const [],
    this.announcements = const [],
    this.portalCode = '',
    this.researchTitles = const [],
  });

  Course copyWith({
    String? name,
    String? level,
    String? specialty,
    String? semester,
    String? unit,
    String? hours,
    String? coef,
    String? credit,
    List<String>? objectives,
    List<String>? axes,
    List<Announcement>? announcements,
    String? portalCode,
    List<String>? researchTitles,
  }) =>
      Course(
        name: name ?? this.name,
        level: level ?? this.level,
        specialty: specialty ?? this.specialty,
        semester: semester ?? this.semester,
        unit: unit ?? this.unit,
        hours: hours ?? this.hours,
        coef: coef ?? this.coef,
        credit: credit ?? this.credit,
        objectives: objectives ?? this.objectives,
        axes: axes ?? this.axes,
        announcements: announcements ?? this.announcements,
        portalCode: portalCode ?? this.portalCode,
        researchTitles: researchTitles ?? this.researchTitles,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'level': level,
        'specialty': specialty,
        'semester': semester,
        'unit': unit,
        'hours': hours,
        'coef': coef,
        'credit': credit,
        'objectives': objectives,
        'axes': axes,
        'announcements': announcements.map((a) => a.toMap()).toList(),
        'portalCode': portalCode,
        'researchTitles': researchTitles,
      };

  factory Course.fromMap(Map<String, dynamic> m) => Course(
        name: (m['name'] ?? 'اسم المقياس').toString(),
        level: (m['level'] ?? '').toString(),
        specialty: (m['specialty'] ?? '').toString(),
        semester: (m['semester'] ?? '').toString(),
        unit: (m['unit'] ?? '').toString(),
        hours: (m['hours'] ?? '').toString(),
        coef: (m['coef'] ?? '').toString(),
        credit: (m['credit'] ?? '').toString(),
        objectives: ((m['objectives'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        axes: ((m['axes'] as List?) ?? const []).map((e) => e.toString()).toList(),
        announcements: ((m['announcements'] as List?) ?? const [])
            .map((e) => Announcement.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
        portalCode: (m['portalCode'] ?? '').toString(),
        researchTitles: ((m['researchTitles'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
}

/// Everything the UI needs, as one immutable snapshot.
class Snapshot {
  final Course course;
  final List<Student> students;
  final List<Session> sessions;
  final Map<String, Map<String, AttStatus>> attendance; // studentId -> sessionId -> status
  final Map<String, ManualGrades> grades; // studentId -> grades

  const Snapshot({
    this.course = const Course(),
    this.students = const [],
    this.sessions = const [],
    this.attendance = const {},
    this.grades = const {},
  });

  Map<String, dynamic> toJson() => {
        'course': course.toMap(),
        'students': students.map((s) => {'id': s.id, ...s.toMap()}).toList(),
        'sessions': sessions.map((s) => {'id': s.id, ...s.toMap()}).toList(),
        'attendance': attendance.map(
            (k, v) => MapEntry(k, v.map((a, b) => MapEntry(a, b.name)))),
        'grades': grades.map((k, v) => MapEntry(k, v.toMap())),
      };
}

/// One teacher's course as listed for student sign-up. Public, PII-free.
class CatalogEntry {
  final String id; // teacher uid (opaque)
  final String module, specialty, year;
  final List<String> groups;
  const CatalogEntry({required this.id, required this.module, required this.specialty, required this.year, required this.groups});

  factory CatalogEntry.fromMap(String id, Map<String, dynamic> m) => CatalogEntry(
        id: id,
        module: (m['module'] ?? '').toString(),
        specialty: (m['specialty'] ?? '').toString(),
        year: (m['year'] ?? '').toString(),
        groups: ((m['groups'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );
}
