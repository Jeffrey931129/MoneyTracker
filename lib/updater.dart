import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

const _repo = 'Jeffrey931129/Money_Tracker';

class AppRelease {
  final String version;
  final String notes;
  final String apkUrl;
  const AppRelease({required this.version, required this.notes, required this.apkUrl});
}

class UpdateCheck {
  final String currentVersion;
  final AppRelease? update;
  const UpdateCheck(this.currentVersion, this.update);
}

Future<String> currentAppVersion() async => (await PackageInfo.fromPlatform()).version;

Future<UpdateCheck> checkForUpdate() async {
  final current = await currentAppVersion();
  if (!Platform.isAndroid) return UpdateCheck(current, null);
  final res = await http
      .get(
        Uri.parse('https://api.github.com/repos/$_repo/releases/latest'),
        headers: {'Accept': 'application/vnd.github+json'},
      )
      .timeout(const Duration(seconds: 10));
  if (res.statusCode == 404) return UpdateCheck(current, null);
  if (res.statusCode != 200) {
    throw HttpException('GitHub API returned ${res.statusCode}');
  }
  final json = jsonDecode(res.body) as Map<String, dynamic>;
  final latest = (json['tag_name'] as String? ?? '').replaceFirst(RegExp(r'^[vV]'), '');
  final assets = (json['assets'] as List? ?? []).cast<Map<String, dynamic>>();
  final apk = assets.where((a) => (a['name'] as String? ?? '').toLowerCase().endsWith('.apk'));
  if (latest.isEmpty || apk.isEmpty || compareVersions(latest, current) <= 0) {
    return UpdateCheck(current, null);
  }
  return UpdateCheck(
    current,
    AppRelease(
      version: latest,
      notes: json['body'] as String? ?? '',
      apkUrl: apk.first['browser_download_url'] as String,
    ),
  );
}

int compareVersions(String a, String b) {
  List<int> parse(String v) =>
      v.split('+').first.split('-').first.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  final x = parse(a), y = parse(b);
  for (var i = 0; i < 3; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d.sign;
  }
  return 0;
}
