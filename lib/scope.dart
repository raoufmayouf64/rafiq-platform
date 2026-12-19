import 'models.dart';

/// Which students and sessions a teacher's reads may include, for one module
/// and one academic year.
///
/// Today every read is module-wide: two teachers of the same module see the
/// same students, sessions, marks and research. [GroupScope.everyone] is that
/// behaviour, and it is what the app uses until the assignment flip lands.
/// When it does, the scope is built from the teacher's published groups and
/// nothing but this value changes: every screen already reads through
/// [AppState.students] and [AppState.sessions].
class GroupScope {
  /// When false the scope allows every group, which is today's behaviour.
  final bool restricted;

  /// The group keys he holds, reduced with [Student.yearKey] the same way the
  /// roster and the sessions reduce them. Empty when [restricted] is false.
  final Set<String> keys;

  const GroupScope._(this.restricted, this.keys);

  /// No restriction: every group of the module reads, as it does today.
  static const GroupScope everyone = GroupScope._(false, <String>{});

  /// Only these groups read. Keys go through the same reduction the roster
  /// uses, so «فوج 1»، «01» and «1» are one key.
  factory GroupScope.groups(Iterable<String> groups) {
    final keys = <String>{};
    for (final g in groups) {
      final k = studentGroupKeyOf(g);
      if (k.isNotEmpty) keys.add(k);
    }
    return GroupScope._(true, keys);
  }

  /// A group key this scope allows. A student with no group has key '' and is
  /// allowed only by [everyone], since no teacher can hold «no group».
  bool allows(String key) => !restricted || keys.contains(key);

  bool allowsStudent(Student s) => allows(studentGroupKeyOf(s.group));

  /// A session reads when it was held for one of his groups. A session with no
  /// group recorded was the whole module, so it stays readable, which is how
  /// [Session.inGroup] already treats it.
  bool allowsSession(Session s) {
    if (!restricted) return true;
    if (s.groups.isEmpty) return true;
    for (final g in s.groups) {
      if (allows(studentGroupKeyOf(g))) return true;
    }
    return false;
  }

  @override
  String toString() => restricted ? 'groups(${keys.join(',')})' : 'everyone';
}

/// A group reduced to its key: «فوج 1»، «01» و«1» are one group, and an empty
/// group is ''. Same reduction the roster and the sessions use.
String studentGroupKeyOf(String group) {
  final g = group.trim();
  return g.isEmpty ? '' : Student.yearKey(g);
}
