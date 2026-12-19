import 'package:flutter_test/flutter_test.dart';
import 'package:hg8145v5_app/core/services/error_report_service.dart';
import 'package:hg8145v5_app/router/router_errors.dart';

void main() {
  test('sanitizeDiagnosticText strips passwords, cookies, and tokens', () {
    const raw =
        'POST PassWord=Secret123&k.PreSharedKey=WifiPass99&x.X_HW_Token=abc123def '
        'Cookie: CookieHttps=xyz789; onttoken=tok999';
    final safe = ErrorReportService.sanitizeDiagnosticText(raw);

    expect(safe, isNot(contains('Secret123')));
    expect(safe, isNot(contains('WifiPass99')));
    expect(safe, isNot(contains('abc123def')));
    expect(safe, isNot(contains('xyz789')));
    expect(safe, isNot(contains('tok999')));
    expect(safe, contains('[REDACTED]'));
  });

  test('buildWhatsAppUri targets confirmed developer number', () {
    final report = ErrorReportService.buildReportText(
      error: const RouterException(
        RouterErrorCode.applyFailed,
        'Failed (HTTP 403) x.X_HW_Token=secretToken',
        statusCode: 403,
        endpoint: '/html/bbsp/wlanmacfilter/add.cgi',
        band: '2.4G',
        busyCheckResult: 'ready',
        verifyResult: 'mismatch_retrying',
      ),
      action: 'blockMac',
      firmwareVersion: 'V5R022C10S445',
      timestamp: DateTime.utc(2026, 12, 19, 10, 0),
    );
    expect(report, isNot(contains('secretToken')));
    expect(report, contains('V5R022C10S445'));
    expect(report, contains('HTTP: 403'));
    expect(report, contains('الباند: 2.4G'));
    expect(report, contains('فحص الجاهزية: ready'));
    expect(report, contains('نتيجة التحقق: mismatch_retrying'));

    final uri = ErrorReportService.buildWhatsAppUri(report);
    expect(uri.scheme, 'https');
    expect(uri.host, 'wa.me');
    expect(uri.path, '/201090620098');
    expect(uri.queryParameters['text'], report);
  });
}
