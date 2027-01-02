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
  });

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

  /// Words people put in front of a specialty's own name: "جذع مشترك علوم
  /// إنسانية", "كلية علوم إنسانية" and "علوم انسانية" are one specialty. They
  /// are stripped from [normKey]'s output, which has no spaces left in it.
  static const _noise = ['جذعمشترك', 'جذع', 'مشترك', 'كليه', 'قسم', 'شعبه', 'تخصص'];

  /// Matching key for a specialty: [normKey] with those words taken out. The
  /// rules repeat the same steps in `key()`, so both sides compare one value.
  static String matchKey(String v) {
    var s = normKey(v);
    for (final w in _noise) {
      s = s.replaceAll(w, '');
    }
    return s;
  }

  /// A year compared by its number, so "ليسانس 1", "اولى" and "السنة الأولى"
  /// are all "1". Falls back to the whole key when there is no number in it.
  static String yearKey(String v) {
    final s = matchKey(v);
    final d = RegExp(r'\d+').firstMatch(s)?.group(0);
    if (d != null) return d.replaceFirst(RegExp(r'^0+(?=.)'), '');
    const words = {'اول': '1', 'ثاني': '2', 'ثالث': '3', 'رابع': '4', 'خامس': '5', 'سادس': '6'};
    for (final e in words.entries) {
      if (s.contains(e.key)) return e.value;
    }
    return s;
  }

  /// The degree a year names, when it names one.
  static String yearDegree(String v) {
    final s = matchKey(v);
    if (s.contains('ماستر') || s.contains('ماجستير') || s.contains('master')) return 'M';
    if (s.contains('دكتور')) return 'D';
    if (s.contains('ليسانس') || s.contains('بكالوريوس') || s.contains('licence')) return 'L';
    return '';
  }

  /// Two years fit when their numbers agree and, where both name a degree, the
  /// degrees agree too. A year that names no degree («اولى») fits either, and an
  /// empty year restricts nothing.
  static bool yearFits(String a, String b) {
    final na = yearKey(a);
    final nb = yearKey(b);
    if (na.isEmpty || nb.isEmpty) return true;
    if (na != nb) return false;
    final da = yearDegree(a);
    final db = yearDegree(b);
    return da.isEmpty || db.isEmpty || da == db;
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
      );
}

class Session {
  final String id;
  final int number;
  final String date; // yyyy-MM-dd

  /// The group this session was held for, or the groups that sat together:
  /// «فوج 1» and «فوج 2» on one session means one class, and its roster is
  /// the students of both. Empty on a session recorded before groups
  /// existed; it still reads, and shows as «بلا فوج».
  final List<String> groups;

  const Session({required this.id, required this.number, required this.date, this.groups = const []});

  /// Whether this session belongs to [key], a group key from groupKeyOf.
  bool inGroup(String key) => groups.isEmpty || groups.any((g) => Student.yearKey(g) == key);

  /// «فوج 1» or «فوج 1 + فوج 2», or «بلا فوج» when none was recorded.
  String get groupLabel => groups.isEmpty ? 'بلا فوج' : groups.join(' + ');

  Map<String, dynamic> toMap() => {'number': number, 'date': date, 'groups': groups};

  factory Session.fromMap(String id, Map<String, dynamic> m) => Session(
        id: id,
        number: (m['number'] as num?)?.toInt() ?? 0,
        date: (m['date'] ?? '').toString(),
        groups: [for (final g in (m['groups'] as List?) ?? const []) g.toString()],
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


/// Workflow status of one research assignment.
enum ResStatus { notStarted, inProgress, submitted, graded }

extension ResStatusX on ResStatus {
  String get label =>
      const ['لم يبدأ', 'قيد الإنجاز', 'سُلّم', 'مُقيَّم'][index];

  static ResStatus parse(String v) => ResStatus.values
      .firstWhere((s) => s.name == v, orElse: () => ResStatus.notStarted);
}

/// One research assignment inside a فوج: a title, a team (one student or a
/// group), an optional due date, a workflow status, and its mark out of 6.
class Research {
  final String id;
  final String title;
  final String group;
  final List<String> studentIds;
  final String due; // yyyy-mm-dd or ''
  final ResStatus status;
  final double? mark; // out of 6
  final bool notified; // title sent to the student's portal
  final List<double?> scores; // rubric points, one per criterion; empty = not graded by rubric

  const Research({
    required this.id,
    required this.title,
    this.group = '',
    this.studentIds = const [],
    this.due = '',
    this.status = ResStatus.notStarted,
    this.mark,
    this.notified = false,
    this.scores = const [],
  });

  Research copyWith({
    String? title,
    String? group,
    List<String>? studentIds,
    String? due,
    ResStatus? status,
    Object? mark = _keep,
    bool? notified,
    List<double?>? scores,
  }) =>
      Research(
        id: id,
        title: title ?? this.title,
        group: group ?? this.group,
        studentIds: studentIds ?? this.studentIds,
        due: due ?? this.due,
        status: status ?? this.status,
        mark: identical(mark, _keep) ? this.mark : mark as double?,
        notified: notified ?? this.notified,
        scores: scores ?? this.scores,
      );

  static const Object _keep = Object();

  Map<String, dynamic> toMap() => {
        'scores': scores,
        'id': id,
        'title': title,
        'group': group,
        'studentIds': studentIds,
        'due': due,
        'status': status.name,
        'mark': mark,
        'notified': notified,
      };

  factory Research.fromMap(Map<String, dynamic> m) => Research(
        id: (m['id'] ?? '').toString(),
        title: (m['title'] ?? '').toString(),
        group: (m['group'] ?? '').toString(),
        studentIds: ((m['studentIds'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        due: (m['due'] ?? '').toString(),
        status: ResStatusX.parse((m['status'] ?? '').toString()),
        mark: (m['mark'] as num?)?.toDouble(),
        notified: m['notified'] == true,
        scores: ((m['scores'] as List?) ?? const []).map((e) => (e as num?)?.toDouble()).toList(),
      );
}

/// One research grading criterion. Each is worth [kRubricPoints].
class RubricItem {
  final String title;
  final String desc;
  const RubricItem(this.title, this.desc);
  Map<String, dynamic> toMap() => {'t': title, 'd': desc};
  factory RubricItem.fromMap(Map<String, dynamic> m) =>
      RubricItem((m['t'] ?? '').toString(), (m['d'] ?? '').toString());
}

const double kRubricPoints = 1;

const List<RubricItem> kDefaultRubric = [
  RubricItem('فهم الموضوع وصياغة المقدمة', 'وضوح الفكرة العامة وتحديد الإشكالية البسيطة.'),
  RubricItem('هيكلة خطة البحث وتوازنها', 'تقسيم منطقي ومتوازن للمباحث والمطالب.'),
  RubricItem('القدرة على التلخيص وإعادة الصياغة', 'استيعاب المعلومات وتقديمها بأسلوب الطالب الخاص.'),
  RubricItem('تنوع المصادر والمراجع', 'الاعتماد على مراجع علمية موثوقة ومناسبة للموضوع.'),
  RubricItem('تطبيق قواعد التهميش والتوثيق', 'الالتزام بالأمانة العلمية وتوثيق الاقتباسات والمراجع.'),
  RubricItem('سلامة اللغة والتنظيم الشكلي', 'خلو البحث من الأخطاء اللغوية واحترام التنسيق العام.'),
];

/// Maximum size of a research PDF, in megabytes.
const int kMaxPdfMb = 10;

/// A student's submitted research file (metadata only; the file itself is in
/// private storage).
class Submission {
  final String name;
  final int bytes;
  final DateTime at;
  const Submission({required this.name, required this.bytes, required this.at});

  String get sizeLabel => bytes >= 1048576
      ? '${(bytes / 1048576).toStringAsFixed(1)} ميغا'
      : '${(bytes / 1024).round()} كيلو';
  String get dateLabel =>
      '${at.day.toString().padLeft(2, '0')}/${at.month.toString().padLeft(2, '0')}/${at.year}';

  Map<String, dynamic> toMap() => {'name': name, 'bytes': bytes, 'at': at.millisecondsSinceEpoch};
  factory Submission.fromMap(Map<String, dynamic> m) => Submission(
        name: (m['name'] ?? '').toString(),
        bytes: (m['bytes'] as num?)?.toInt() ?? 0,
        at: DateTime.fromMillisecondsSinceEpoch((m['at'] as num?)?.toInt() ?? 0),
      );
}

/// One research topic the teacher writes for a module: a title and an
/// optional short line the student reads under it.
class Topic {
  final String title;
  final String desc;
  const Topic({required this.title, this.desc = ''});
  Map<String, dynamic> toMap() => {'t': title, 'd': desc};
  static Topic fromMap(Object? m) {
    final map = (m is Map) ? m : const {};
    return Topic(title: (map['t'] ?? '').toString(), desc: (map['d'] ?? '').toString());
  }
}

/// Reads a module's topic list, falling back to the old flat title list.
List<Topic> topicsFrom(Map<String, dynamic> m) {
  final raw = [for (final e in ((m['topics'] as List?) ?? const [])) Topic.fromMap(e)]
      .where((t) => t.title.trim().isNotEmpty)
      .toList();
  if (raw.isNotEmpty) return raw;
  return [for (final t in ((m['researchTitles'] as List?) ?? const [])) Topic(title: t.toString())];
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
  final List<Research> researches;
  final List<String> researchTitles;
  final List<Topic> topics;
  final String portalCode;
  final List<RubricItem> rubric;
  final String profName;
  final String profBio;
  final String profTitle;
  /// Where this module sits in the university tree. Empty on a module published
  /// before the structure existed, or one whose specialty is not in it yet: the
  /// text fields above keep working exactly as they did.
  final String facultyId;
  final String departmentId;
  final String specialtyId;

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
    this.researches = const [],
    this.researchTitles = const [],
    this.topics = const [],
    this.portalCode = '',
    this.rubric = kDefaultRubric,
    this.profName = '',
    this.profBio = '',
    this.profTitle = '',
    this.facultyId = '',
    this.departmentId = '',
    this.specialtyId = '',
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
    List<Research>? researches,
    List<String>? researchTitles,
    List<Topic>? topics,
    String? portalCode,
    List<RubricItem>? rubric,
    String? profName,
    String? profBio,
    String? profTitle,
    String? facultyId,
    String? departmentId,
    String? specialtyId,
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
        researches: researches ?? this.researches,
        researchTitles: researchTitles ?? this.researchTitles,
        topics: topics ?? this.topics,
        portalCode: portalCode ?? this.portalCode,
        rubric: rubric ?? this.rubric,
        profName: profName ?? this.profName,
        profBio: profBio ?? this.profBio,
        profTitle: profTitle ?? this.profTitle,
        facultyId: facultyId ?? this.facultyId,
        departmentId: departmentId ?? this.departmentId,
        specialtyId: specialtyId ?? this.specialtyId,
      );

  Map<String, dynamic> toMap() => {
        'rubric': rubric.map((r) => r.toMap()).toList(),
        'profName': profName,
        'profBio': profBio,
        'profTitle': profTitle,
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
        'researches': researches.map((r) => r.toMap()).toList(),
        'researchTitles': researchTitles,
        'topics': topics.map((t) => t.toMap()).toList(),
        'portalCode': portalCode,
        'facultyId': facultyId,
        'departmentId': departmentId,
        'specialtyId': specialtyId,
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
        researches: ((m['researches'] as List?) ?? const [])
            .map((e) => Research.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
        topics: topicsFrom(m),
        researchTitles: ((m['researchTitles'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        portalCode: (m['portalCode'] ?? '').toString(),
        facultyId: (m['facultyId'] ?? '').toString(),
        departmentId: (m['departmentId'] ?? '').toString(),
        specialtyId: (m['specialtyId'] ?? '').toString(),
        profName: (m['profName'] ?? '').toString(),
        profBio: (m['profBio'] ?? '').toString(),
        profTitle: (m['profTitle'] ?? '').toString(),
        rubric: (m['rubric'] as List?) == null || (m['rubric'] as List).length != kDefaultRubric.length
            ? kDefaultRubric
            : (m['rubric'] as List).map((e) => RubricItem.fromMap(Map<String, dynamic>.from(e as Map))).toList(),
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

  /// The same snapshot with a different roster or session list. Used to build
  /// the teacher's scoped view without touching what the store holds.
  Snapshot copyWith({
    List<Student>? students,
    List<Session>? sessions,
    Map<String, Map<String, AttStatus>>? attendance,
    Map<String, ManualGrades>? grades,
  }) =>
      Snapshot(
        course: course,
        students: students ?? this.students,
        sessions: sessions ?? this.sessions,
        attendance: attendance ?? this.attendance,
        grades: grades ?? this.grades,
      );

  Map<String, dynamic> toJson() => {
        'course': course.toMap(),
        'students': students.map((s) => {'id': s.id, ...s.toMap()}).toList(),
        'sessions': sessions.map((s) => {'id': s.id, ...s.toMap()}).toList(),
        'attendance': attendance.map(
            (k, v) => MapEntry(k, v.map((a, b) => MapEntry(a, b.name)))),
        'grades': grades.map((k, v) => MapEntry(k, v.toMap())),
      };

  /// The same snapshot back from [toJson], for the offline cache.
  factory Snapshot.fromJson(Map<String, dynamic> m) => Snapshot(
        course: Course.fromMap(Map<String, dynamic>.from((m['course'] as Map?) ?? const {})),
        students: [
          for (final e in (m['students'] as List? ?? const []))
            if (e is Map)
              Student.fromMap((e['id'] ?? '').toString(), Map<String, dynamic>.from(e))
        ],
        sessions: [
          for (final e in (m['sessions'] as List? ?? const []))
            if (e is Map)
              Session.fromMap((e['id'] ?? '').toString(), Map<String, dynamic>.from(e))
        ],
        attendance: {
          for (final e in ((m['attendance'] as Map?) ?? const {}).entries)
            e.key.toString(): {
              for (final x in ((e.value as Map?) ?? const {}).entries)
                x.key.toString(): AttStatusX.parse(x.value?.toString())
            }
        },
        grades: {
          for (final e in ((m['grades'] as Map?) ?? const {}).entries)
            e.key.toString():
                ManualGrades.fromMap(Map<String, dynamic>.from((e.value as Map?) ?? const {}))
        },
      );
}

/// One teacher's course as listed for student sign-up. Public, PII-free.
/// A student who joined a module with its code and has no row in the
/// teacher's own list. The teacher sees these on the requests screen and can
/// put any of them out.
class Joiner {
  final String reg, name, uid;
  const Joiner({required this.reg, this.name = '', this.uid = ''});
}

/// The row the teacher's list gets for a student who joined with the code: the
/// registration number from his claim, his name split into first and last, and
/// the module's specialty and year. His own account fills the rest when the
/// teacher edits the row.
Student studentFromJoiner(Joiner j, {required String group, required String specialty, required String year}) {
  final parts = j.name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  return Student(
    id: '',
    regNo: j.reg,
    firstName: parts.isNotEmpty ? parts.first : 'طالب',
    lastName: parts.length > 1 ? parts.skip(1).join(' ') : '',
    group: group,
    specialty: specialty,
    year: year,
  );
}

class CatalogEntry {
  final String id; // teacher uid (opaque)
  final String module, specialty, year;
  final List<String> groups;
  final String code; // portal code of the module
  /// Where the module sits in the university tree. Empty on a module published
  /// before the structure, or whose specialty is not in it yet.
  final String facultyId, departmentId, specialtyId;
  const CatalogEntry({
    required this.id,
    required this.module,
    required this.specialty,
    required this.year,
    required this.groups,
    this.code = '',
    this.facultyId = '',
    this.departmentId = '',
    this.specialtyId = '',
  });

  factory CatalogEntry.fromMap(String id, Map<String, dynamic> m) => CatalogEntry(
        id: id,
        module: (m['module'] ?? '').toString(),
        specialty: (m['specialty'] ?? '').toString(),
        year: (m['year'] ?? '').toString(),
        groups: ((m['groups'] as List?) ?? const []).map((e) => e.toString()).toList(),
        code: (m['code'] ?? '').toString(),
        facultyId: (m['facultyId'] ?? '').toString(),
        departmentId: (m['departmentId'] ?? '').toString(),
        specialtyId: (m['specialtyId'] ?? '').toString(),
      );

  /// Loose match used to decide where a request is sent by itself: the typed
  /// specialty and group are compared the same forgiving way as everywhere else
  /// (hamza, spaces, digits, "فوج 7" = "7"). The year is free text, so it is
  /// not compared. The teacher still approves every request.
  bool looseMatches({required String specialty, required String group}) =>
      Student.matchKey(this.specialty) == Student.matchKey(specialty) &&
      groups.any((g) => _gk(g) == _gk(group));

  static String _gk(String v) => Student.groupKey(v).replaceFirst(RegExp(r'^0+(?=.)'), '');

  /// A student sees this module's card when specialty, year and group match.
  bool matches({required String specialty, required String year, required String group}) =>
      Student.matchKey(this.specialty) == Student.matchKey(specialty) &&
      Student.yearFits(this.year, year) &&
      groups.contains(group);
}

/// The values a specialty, a year and a group are chosen from. A teacher's
/// module and a student's sign-up read the same list, so the two sides cannot
/// drift apart by typing the same thing in two ways.
class CatalogLists {
  final List<String> specialties, years, groups;
  const CatalogLists({this.specialties = const [], this.years = const [], this.groups = const []});
}

/// One module name a teacher can pick when he adds a module.
///
/// [taken] is true when another teacher already registered this name in the
/// same specialty and level. The name is still shown, so he can see it exists;
/// picking it is refused in words rather than silently duplicated.
class ModuleName {
  final String name;
  final bool taken;
  const ModuleName(this.name, {this.taken = false});
}

/// A student's request to see a module's results. It grants nothing until the
/// teacher approves it.
class JoinRequest {
  final String uid, bac, name;
  /// Group and names the student chose at sign-up (empty on older requests).
  final String group, first, last;
  /// Specialty and year as the student typed them at sign-up.
  final String specialty, year;
  const JoinRequest({required this.uid, required this.bac, required this.name, this.group = '', this.first = '', this.last = '', this.specialty = '', this.year = ''});
}

/// A student's card photo waiting for a reviewer. The photo is a base64 JPEG.
class PendingVerification {
  final String uid, name, specialty, year, group, imageB64;
  /// The student's registration number, read from his account document: the
  /// card itself carries no number, and his uid is not one.
  final String regNo;
  const PendingVerification({required this.uid, required this.name, this.specialty = '', this.year = '', this.group = '', this.imageB64 = '', this.regNo = ''});
}

/// One teacher sign-up waiting for the manager's approval.
class PendingTeacher {
  final String uid, name, email;
  const PendingTeacher({required this.uid, this.name = '', this.email = ''});
}

/// One module a teacher runs. Counts are filled when the list is loaded.
class ModuleInfo {
  final String id, name, specialty, level, code;
  final int students;
  const ModuleInfo({required this.id, this.name = '', this.specialty = '', this.level = '', this.code = '', this.students = 0});

  String get title => (name.isEmpty || name == 'اسم المقياس') ? 'مقياس بدون اسم' : name;
  String get subtitle => [level, specialty].where((e) => e.isNotEmpty).join(' · ');
}
