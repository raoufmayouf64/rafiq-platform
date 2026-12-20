/// What to tell a person when a call to the server failed.
///
/// A database that refuses a row and a phone with no signal are not the same
/// thing, and a screen that blames the connection for a permission problem
/// sends him to restart his router for nothing. The message names the cause it
/// can actually tell apart, and says plainly when it cannot.
String failureText(Object e, {String what = 'لم يتم الحفظ'}) {
  final s = e.toString();
  final low = s.toLowerCase();

  bool has(List<String> needles) => needles.any(low.contains);

  if (has(const [
    'socketexception',
    'failed host lookup',
    'clientexception',
    'timeout',
    'timed out',
    'connection refused',
    'network is unreachable',
    'xmlhttprequest error',
    'handshake',
  ])) {
    return 'تعذر الاتصال بالخادم. تحقق من الشبكة ثم أعد المحاولة.';
  }
  if (has(const ['42p01', 'pgrst205', 'does not exist', 'undefined table', 'undefined column'])) {
    return '$what: هذا الجزء غير مفعّل بعد في قاعدة البيانات.';
  }
  if (has(const ['42501', 'permission denied', 'row-level security', 'policy', 'refused', 'not authorized', 'jwt'])) {
    return '$what: رفض الخادم العملية. هذه صلاحية في قاعدة البيانات، وليست مشكلة في اتصالك.';
  }
  return '$what. أعد المحاولة، وإن تكرر أرسل لنا هذه الرسالة.';
}
