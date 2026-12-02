import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/common.dart';
import 'app_config.dart';

/// 설정의 문의하기 · 개인정보처리방침 (기획서 3-6)
class SupportLinks {
  static const mailSubject = '[경조사 장부] 문의';

  /// 메일 앱이 없거나 열지 못했을 때
  static String get noMailMessage => '메일 앱이 없어요. 주소를 복사했어요: $kSupportEmail';
  static const noBrowserMessage = '브라우저를 열 수 없어요. 주소를 복사했어요';

  /// 문의 메일 본문: 빈 줄 3개 뒤 '---'와 앱 버전 · 기기 · 안드로이드 버전
  static String mailBody({
    required String appVersion,
    required String device,
    required String android,
  }) =>
      '\n\n\n---\n앱 버전: $appVersion\n기기: $device\n안드로이드: $android';

  /// mailto 주소. Uri(queryParameters)는 공백을 '+'로 바꿔 메일 앱에 그대로 보이거나
  /// 빠질 수 있어서, Uri.encodeComponent(공백은 %20)로 직접 이어 붙인다.
  static Uri mailUri({required String subject, required String body}) =>
      Uri.parse('mailto:$kSupportEmail'
          '?subject=${Uri.encodeComponent(subject)}'
          '&body=${Uri.encodeComponent(body)}');

  /// '1.0.0 (10)'
  static Future<String> appVersion() async {
    final info = await PackageInfo.fromPlatform();
    return '${info.version} (${info.buildNumber})';
  }

  /// (기기 이름, 안드로이드 버전). 못 읽으면 '알 수 없음'
  static Future<(String, String)> deviceInfo() async {
    try {
      if (!kIsWeb && Platform.isAndroid) {
        final a = await DeviceInfoPlugin().androidInfo;
        final maker = a.manufacturer.trim();
        final model = a.model.trim();
        final device = model.toLowerCase().startsWith(maker.toLowerCase())
            ? model
            : '$maker $model'.trim();
        return (device, '${a.version.release} (API ${a.version.sdkInt})');
      }
    } catch (e) {
      debugPrint('기기 정보 읽기 실패: $e');
    }
    return ('알 수 없음', '알 수 없음');
  }

  /// [문의하기]: 메일 앱을 외부 앱으로 연다. 실패하면 주소를 복사하고 스낵바(앱은 멈추지 않음).
  static Future<void> openSupportMail(BuildContext context) async {
    var version = '';
    try {
      version = await appVersion();
    } catch (_) {}
    final (device, android) = await deviceInfo();
    final uri = mailUri(
      subject: mailSubject,
      body: mailBody(appVersion: version, device: device, android: android),
    );
    if (!context.mounted) return;
    await _launchOrCopy(context, uri,
        copyText: kSupportEmail, failMessage: noMailMessage);
  }

  /// [개인정보처리방침]: 외부 브라우저로. 실패하면 주소를 복사하고 스낵바.
  static Future<void> openPrivacyPolicy(BuildContext context) => _launchOrCopy(
        context,
        Uri.parse(kPrivacyPolicyUrl),
        copyText: kPrivacyPolicyUrl,
        failMessage: noBrowserMessage,
      );

  static Future<void> _launchOrCopy(BuildContext context, Uri uri,
      {required String copyText, required String failMessage}) async {
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('열기 실패: $uri $e');
    }
    if (ok) return;
    await Clipboard.setData(ClipboardData(text: copyText));
    if (context.mounted) showSnack(context, failMessage);
  }
}
