import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../router/router_errors.dart';

/// Developer WhatsApp number in international format without `+` or leading `0`.
/// User confirmed: 01090620098 (Egypt +20).
const String kSupportWhatsAppPhone = '201090620098';

class ErrorReportService {
  static const MethodChannel _channel =
      MethodChannel('com.taha.hamdy.athir/intent');

  static final List<RegExp> _secretPatterns = [
    RegExp(
      r'((?:x\.X_HW_Token|hwonttoken|onttoken|PassWord|password|wpaKey|PreSharedKey|k\.PreSharedKey|cookie|Cookie|CookieHttps|Authorization)\s*[=:]\s*)([^\s&;,\"\x27]+)',
      caseSensitive: false,
    ),
  ];

  /// Removes credentials, cookies, Wi-Fi PSKs, and CSRF tokens from any
  /// diagnostic text before displaying or sending it over WhatsApp.
  static String sanitizeDiagnosticText(String raw) {
    var cleaned = raw;
    for (final pattern in _secretPatterns) {
      cleaned = cleaned.replaceAllMapped(pattern, (m) => '${m.group(1)}[REDACTED]');
    }
    return cleaned.trim();
  }

  static String buildReportText({
    required RouterException error,
    String? action,
    String? firmwareVersion,
    String? appVersion,
    DateTime? timestamp,
  }) {
    final ts = (timestamp ?? DateTime.now()).toIso8601String();
    final safeEndpoint = error.endpoint == null
        ? '-'
        : sanitizeDiagnosticText(error.endpoint!);
    final safeMessage = sanitizeDiagnosticText(error.message);
    final safeDetail = error.rawDetail == null
        ? null
        : sanitizeDiagnosticText(error.rawDetail!);

    final lines = <String>[
      'تقرير خطأ - تطبيق أثير (Athir)',
      '---',
      'العملية: ${action ?? error.action ?? 'غير محددة'}',
      'الكود: ${error.code.name}',
      if (error.band != null && error.band!.isNotEmpty) 'الباند: ${error.band}',
      if (error.busyCheckResult != null && error.busyCheckResult!.isNotEmpty)
        'فحص الجاهزية: ${error.busyCheckResult}',
      if (error.verifyResult != null && error.verifyResult!.isNotEmpty)
        'نتيجة التحقق: ${error.verifyResult}',
      if (error.statusCode != null) 'HTTP: ${error.statusCode}',
      if (firmwareVersion != null && firmwareVersion.isNotEmpty)
        'إصدار الراوتر: $firmwareVersion',
      if (appVersion != null && appVersion.isNotEmpty)
        'إصدار التطبيق: $appVersion',
      'المسار: $safeEndpoint',
      'الوقت: $ts',
      'الرسالة: $safeMessage',
      if (safeDetail != null && safeDetail.isNotEmpty) 'تفاصيل: $safeDetail',
    ];
    return lines.join('\n');
  }

  static Uri buildWhatsAppUri(String reportText) {
    return Uri.https(
      'wa.me',
      '/$kSupportWhatsAppPhone',
      {'text': reportText},
    );
  }

  /// Opens WhatsApp directly via Android `Intent.ACTION_VIEW`.
  /// Falls back to the system share sheet if WhatsApp cannot be launched.
  static Future<bool> sendViaWhatsApp(String reportText) async {
    final uri = buildWhatsAppUri(reportText);
    try {
      final opened = await _channel.invokeMethod<bool>(
        'openUrl',
        {'url': uri.toString()},
      );
      if (opened == true) return true;
    } catch (_) {
      // Fallback below.
    }

    try {
      await SharePlus.instance.share(ShareParams(text: reportText));
      return true;
    } catch (_) {
      return false;
    }
  }
}
