// 설정 문의하기 · 개인정보처리방침 (기획서 3-6)
import 'package:flutter_test/flutter_test.dart';
import 'package:gyeongjosa/services/app_config.dart';
import 'package:gyeongjosa/services/support_links.dart';

void main() {
  test('문의 메일: 받는 사람 · 제목 · 본문(빈 줄 3개 뒤 --- + 앱 버전 · 기기 · 안드로이드), 공백은 %20', () {
    expect(kSupportEmail, 'appmihk87@gmail.com');
    final body = SupportLinks.mailBody(
        appVersion: '1.0.0 (10)', device: 'Google Pixel 7', android: '14 (API 34)');
    expect(body, '\n\n\n---\n앱 버전: 1.0.0 (10)\n기기: Google Pixel 7\n안드로이드: 14 (API 34)');
    final uri = SupportLinks.mailUri(subject: SupportLinks.mailSubject, body: body);
    final text = uri.toString();
    expect(text, startsWith('mailto:appmihk87@gmail.com?subject='));
    expect(text, isNot(contains('+')));
    expect(text, contains('%20'));
    // 메일 앱이 읽는 값 그대로 돌아온다
    expect(Uri.decodeComponent(RegExp(r'subject=([^&]*)').firstMatch(text)!.group(1)!),
        '[경조사 장부] 문의');
    expect(Uri.decodeComponent(RegExp(r'body=([^&]*)').firstMatch(text)!.group(1)!), body);
  });

  test('개인정보처리방침 주소', () {
    expect(kPrivacyPolicyUrl,
        'https://heekangsong.notion.site/42a50fee523c80f3b7b7da93a0ef916e?pvs=73');
    expect(SupportLinks.noMailMessage, '메일 앱이 없어요. 주소를 복사했어요: appmihk87@gmail.com');
  });
}
