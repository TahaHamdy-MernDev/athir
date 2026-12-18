import '../../router/router_errors.dart';
import '../../router/router_models.dart';

/// Arabic-only copy for Athir (أثير) — aligned with the 13-screen Brand Identity v2.
class AthirStrings {
  static const appName = 'أثير';
  static const appVersionCredit = 'v1.0.0 · By Taha Hamdy';

  // Audit check copy
  static String auditTitle(AuditFixId id) {
    return switch (id) {
      AuditFixId.channel5gNoDfs => 'قناة 5 جيجا بها DFS',
      AuditFixId.wifiEncryption => 'تشفير الواي فاي (WPA2-AES)',
      AuditFixId.enableNtpCairo => 'مزامنة الوقت التلقائية',
      AuditFixId.firewallMedium => 'الجدار الناري',
    };
  }

  static String auditIssueDescription(AuditFixId id) {
    return switch (id) {
      AuditFixId.channel5gNoDfs => 'قد تنقطع الشبكة عند وجود رادار',
      AuditFixId.wifiEncryption => 'التشفير الحالي ضعيف أو غير محدث',
      AuditFixId.enableNtpCairo => 'وقت الراوتر غير متزامن تلقائياً',
      AuditFixId.firewallMedium => 'مستوى الجدار الناري غير مفعّل بالشكل الموصى به',
    };
  }

  static String auditPassedStatus(AuditFixId id) {
    return switch (id) {
      AuditFixId.channel5gNoDfs => 'بدون DFS',
      AuditFixId.wifiEncryption => 'آمن',
      AuditFixId.enableNtpCairo => 'مفعّلة',
      AuditFixId.firewallMedium => 'مفعّل',
    };
  }

  static String auditApplyingLabel(AuditFixId id) {
    return switch (id) {
      AuditFixId.channel5gNoDfs => 'تحويل قناة 5 جيجا لقناة بدون DFS',
      AuditFixId.wifiEncryption => 'تحديث تشفير الواي فاي إلى WPA2-AES',
      AuditFixId.enableNtpCairo => 'تفعيل مزامنة الوقت التلقائية',
      AuditFixId.firewallMedium => 'تفعيل الجدار الناري (Medium)',
    };
  }

  static String auditResultLabel(AuditFixId id) {
    return switch (id) {
      AuditFixId.channel5gNoDfs => 'قناة 5 جيجا',
      AuditFixId.wifiEncryption => 'تشفير الواي فاي',
      AuditFixId.enableNtpCairo => 'مزامنة الوقت',
      AuditFixId.firewallMedium => 'الجدار الناري',
    };
  }

  static String connectionTypeLabel(DeviceConnectionType type) {
    return switch (type) {
      DeviceConnectionType.wifi5 => '5 جيجا',
      DeviceConnectionType.wifi24 => '2.4 جيجا',
      DeviceConnectionType.wired => 'سلكي',
    };
  }

  static ({String title, String subtitle}) errorCopy(
    RouterErrorCode? code,
    String? fallback,
  ) {
    return switch (code) {
      RouterErrorCode.authFailed => (
          title: 'بيانات الدخول غير صحيحة',
          subtitle: 'تأكد من اسم المستخدم وكلمة سر صفحة إدارة الراوتر.',
        ),
      RouterErrorCode.lockoutGuard => (
          title: 'تم إيقاف المحاولة لحماية حسابك',
          subtitle:
              'فشلت محاولتان متتاليتان. راجع كلمة السر جيداً لتجنب قفل الراوتر بعد المحاولة الثالثة.',
        ),
      RouterErrorCode.sessionBusy => (
          title: 'توجد جلسة إدارة نشطة حالياً',
          subtitle:
              'أغلق صفحة الراوتر المفتوحة على جهاز آخر أو انتظر قليلاً ثم حاول مرة أخرى.',
        ),
      RouterErrorCode.sessionExpired => (
          title: 'انتهت جلسة الاتصال بالراوتر',
          subtitle: 'أعد الاتصال بالراوتر للمتابعة.',
        ),
      _ => (
          title: 'تعذر الوصول للراوتر',
          subtitle: fallback != null && fallback.isNotEmpty
              ? 'تأكد أن هاتفك متصل بواي فاي الراوتر نفسه، وأن عنوان البوابة صحيح.'
              : 'تأكد أن هاتفك متصل بواي فاي الراوتر نفسه، وأن عنوان البوابة صحيح.',
        ),
    };
  }

  static String relativeTimeArabic(DateTime? dt, {bool isBlocked = false}) {
    if (dt == null) return isBlocked ? 'محظور' : 'متصل الآن';
    final diff = DateTime.now().difference(dt);
    final prefix = isBlocked ? 'أُضيف قبل' : 'شوهد منذ';
    if (diff.inMinutes < 1) {
      return isBlocked ? 'أُضيف الآن' : 'دخل الشبكة للتو';
    }
    if (diff.inMinutes < 60) {
      final m = diff.inMinutes;
      if (m == 1) return '$prefix دقيقة';
      if (m == 2) return '$prefix دقيقتين';
      if (m <= 10) return '$prefix $m دقائق';
      return '$prefix $m دقيقة';
    }
    if (diff.inHours < 24) {
      final h = diff.inHours;
      if (h == 1) return '$prefix ساعة';
      if (h == 2) return '$prefix ساعتين';
      if (h <= 10) return '$prefix $h ساعات';
      return '$prefix $h ساعة';
    }
    final d = diff.inDays;
    if (d == 1) return '$prefix يوم';
    if (d == 2) return '$prefix يومين';
    if (d <= 10) return '$prefix $d أيام';
    return '$prefix $d يوماً';
  }
}
