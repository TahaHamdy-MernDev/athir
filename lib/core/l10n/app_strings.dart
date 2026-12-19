import '../../router/router_errors.dart';
import '../../router/router_models.dart';

/// Bilingual AR/EN copy for Athir (أثير).
/// Controlled by [isEn] which is updated by RouterController whenever the user switches language.
class AthirStrings {
  static bool isEn = false;

  static String tr(String ar, String en) => isEn ? en : ar;

  static String get appName => tr('أثير', 'Athir');
  static const appVersionCredit = 'v1.1.1 · By Taha Hamdy';

  // Audit check copy
  static String auditTitle(AuditFixId id) {
    return switch (id) {
      AuditFixId.channel5gNoDfs =>
        tr('قناة 5 جيجا بها DFS', '5 GHz channel uses DFS'),
      AuditFixId.wifiEncryption =>
        tr('تشفير الواي فاي (WPA2-AES)', 'Wi-Fi encryption (WPA2-AES)'),
      AuditFixId.enableNtpCairo =>
        tr('مزامنة الوقت التلقائية', 'Automatic time sync (NTP)'),
      AuditFixId.firewallMedium => tr('الجدار الناري', 'Firewall'),
    };
  }

  static String auditIssueDescription(AuditFixId id) {
    return switch (id) {
      AuditFixId.channel5gNoDfs => tr(
          'قد تنقطع الشبكة عند وجود رادار',
          'Connection may drop on radar detection',
        ),
      AuditFixId.wifiEncryption => tr(
          'التشفير الحالي ضعيف أو غير محدث',
          'Current encryption is weak or outdated',
        ),
      AuditFixId.enableNtpCairo => tr(
          'وقت الراوتر غير متزامن تلقائياً',
          'Router clock is not synced automatically',
        ),
      AuditFixId.firewallMedium => tr(
          'مستوى الجدار الناري غير مفعّل بالشكل الموصى به',
          'Firewall is not set to the recommended level',
        ),
    };
  }

  static String auditPassedStatus(AuditFixId id) {
    return switch (id) {
      AuditFixId.channel5gNoDfs => tr('بدون DFS', 'No DFS'),
      AuditFixId.wifiEncryption => tr('آمن', 'Secure'),
      AuditFixId.enableNtpCairo => tr('مفعّلة', 'On'),
      AuditFixId.firewallMedium => tr('مفعّل', 'On'),
    };
  }

  static String auditApplyingLabel(AuditFixId id) {
    return switch (id) {
      AuditFixId.channel5gNoDfs => tr(
          'تحويل قناة 5 جيجا لقناة بدون DFS',
          'Switching 5 GHz to non-DFS channel',
        ),
      AuditFixId.wifiEncryption => tr(
          'تحديث تشفير الواي فاي إلى WPA2-AES',
          'Updating Wi-Fi encryption to WPA2-AES',
        ),
      AuditFixId.enableNtpCairo => tr(
          'تفعيل مزامنة الوقت التلقائية',
          'Enabling automatic NTP time sync',
        ),
      AuditFixId.firewallMedium => tr(
          'تفعيل الجدار الناري (Medium)',
          'Setting Firewall to Medium',
        ),
    };
  }

  static String auditResultLabel(AuditFixId id) {
    return switch (id) {
      AuditFixId.channel5gNoDfs => tr('قناة 5 جيجا', '5 GHz channel'),
      AuditFixId.wifiEncryption => tr('تشفير الواي فاي', 'Wi-Fi encryption'),
      AuditFixId.enableNtpCairo => tr('مزامنة الوقت', 'Time sync'),
      AuditFixId.firewallMedium => tr('الجدار الناري', 'Firewall'),
    };
  }

  static String connectionTypeLabel(DeviceConnectionType type) {
    return switch (type) {
      DeviceConnectionType.wifi5 => tr('5 جيجا', '5 GHz'),
      DeviceConnectionType.wifi24 => tr('2.4 جيجا', '2.4 GHz'),
      DeviceConnectionType.wired => tr('سلكي', 'Wired'),
    };
  }

  static ({String title, String subtitle}) errorCopy(
    RouterErrorCode? code,
    String? fallback,
  ) {
    return switch (code) {
      RouterErrorCode.authFailed => (
          title: tr('بيانات الدخول غير صحيحة', 'Invalid credentials'),
          subtitle: tr(
            'تأكد من اسم المستخدم وكلمة سر صفحة إدارة الراوتر.',
            'Check the router admin username and password.',
          ),
        ),
      RouterErrorCode.lockoutGuard => (
          title: tr(
            'تم إيقاف المحاولة لحماية حسابك',
            'Attempt paused to protect your router',
          ),
          subtitle: tr(
            'فشلت محاولتان متتاليتان. راجع كلمة السر جيداً لتجنب قفل الراوتر بعد المحاولة الثالثة.',
            '2 failed attempts detected. Check your password carefully to avoid the 3-attempt lockout.',
          ),
        ),
      RouterErrorCode.sessionBusy => (
          title: tr(
            'توجد جلسة إدارة نشطة حالياً',
            'Another admin session is active',
          ),
          subtitle: tr(
            'أغلق صفحة الراوتر المفتوحة على جهاز آخر أو انتظر قليلاً ثم حاول مرة أخرى.',
            'Close the router page on other devices or wait briefly and try again.',
          ),
        ),
      RouterErrorCode.sessionExpired => (
          title: tr('انتهت جلسة الاتصال بالراوتر', 'Router session expired'),
          subtitle: tr(
            'أعد الاتصال بالراوتر للمتابعة.',
            'Reconnect to the router to continue.',
          ),
        ),
      _ => (
          title: tr('تعذر الوصول للراوتر', 'Could not reach the router'),
          subtitle: tr(
            'تأكد أن هاتفك متصل بواي فاي الراوتر نفسه، وأن عنوان البوابة صحيح.',
            'Make sure your phone is on the same Wi-Fi network and the gateway IP is correct.',
          ),
        ),
    };
  }

  static String relativeTime(DateTime? dt, {bool isBlocked = false}) {
    if (dt == null) {
      return isBlocked
          ? tr('محظور', 'Blocked')
          : tr('متصل الآن', 'Online now');
    }
    final diff = DateTime.now().difference(dt);

    if (isEn) {
      final prefix = isBlocked ? 'Added' : 'Last seen';
      if (diff.inMinutes < 1) {
        return isBlocked ? 'Added just now' : 'Just now';
      }
      if (diff.inMinutes < 60) {
        final m = diff.inMinutes;
        return '$prefix $m ${m == 1 ? 'min' : 'mins'} ago';
      }
      if (diff.inHours < 24) {
        final h = diff.inHours;
        return '$prefix $h ${h == 1 ? 'hr' : 'hrs'} ago';
      }
      final d = diff.inDays;
      return '$prefix $d ${d == 1 ? 'day' : 'days'} ago';
    }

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

  /// Backward-compatible alias used in older call sites.
  static String relativeTimeArabic(DateTime? dt, {bool isBlocked = false}) =>
      relativeTime(dt, isBlocked: isBlocked);
}
