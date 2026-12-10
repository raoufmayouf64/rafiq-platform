import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq_app/update_check.dart';

void main() {
  const payload = <String, dynamic>{
    'build': 11,
    'version': '1.1.9',
    'url': 'https://github.com/raoufmayouf64/rafiq-releases/releases/download/v1.1.9/rafiq-platform.apk',
    'notes': 'جديد في 1.1.9: بطاقات المقاييس أصبحت زوجين في كل سطر في بوابة الطالب، مع نفس التصميم.',
  };

  test('fromMap parses the exact app/latest payload', () {
    final u = UpdateInfo.fromMap(payload);
    expect(u, isNotNull);
    expect(u!.build, 11);
    expect(u.version, '1.1.9');
    expect(u.url, payload['url']);
    expect(u.notes, payload['notes']);
  });

  test('fixed v1.1.9 does NOT prompt itself for the app/latest payload', () async {
    updateFetcher = () async => payload;
    final r = await checkUpdate();
    expect(r.state, UpdateState.upToDate);
    expect(payload['build'], kBuildNumber);
  });

  test('old installs (own build 10 or lower) see build 11 as newer', () {
    // Semantics: isNewer == build > ownBuild. Old shipped builds carry
    // kBuildNumber 10 (v1.1.8 and the buggy v1.1.9), so 11 > 10 prompts.
    final u = UpdateInfo.fromMap(payload)!;
    expect(u.build, greaterThan(10));
    expect(u.isNewer, isFalse); // against THIS build (11)
  });

  test('checkUpdate reports newer when a future build is published', () async {
    updateFetcher = () async => {...payload, 'build': kBuildNumber + 1};
    final r = await checkUpdate();
    expect(r.state, UpdateState.newer);
    expect(r.info!.build, greaterThan(kBuildNumber));
  });

  test('checkUpdate reports upToDate when build matches', () async {
    updateFetcher = () async => {...payload, 'build': kBuildNumber};
    final r = await checkUpdate();
    expect(r.state, UpdateState.upToDate);
  });

  test('checkUpdate reports failed on malformed doc', () async {
    updateFetcher = () async => {'version': '1.1.9'};
    final r = await checkUpdate();
    expect(r.state, UpdateState.failed);
  });

  test('release asset url is a direct apk; tag page is not', () {
    expect(isDirectApk(payload['url'] as String), isTrue);
    expect(isDirectApk('https://github.com/raoufmayouf64/rafiq-releases/releases/tag/v1.1.9'), isFalse);
  });

  test('shipped constant sanity: kBuildNumber and kVersionName', () {
    // ignore: avoid_print
    print('kBuildNumber=$kBuildNumber kVersionName=$kVersionName');
    expect(kBuildNumber, 11);
    expect(kVersionName, '1.1.9');
  });
}
