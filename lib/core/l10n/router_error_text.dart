import '../../router/router_errors.dart';
import 'app_strings.dart';

class FriendlyRouterError {
  const FriendlyRouterError({
    required this.title,
    required this.message,
  });

  final String title;
  final String message;
}

FriendlyRouterError friendlyErrorFor(RouterErrorCode code, {int? statusCode}) {
  switch (code) {
    case RouterErrorCode.routerBusy:
      return FriendlyRouterError(
        title: AthirStrings.tr(
          'الراوتر مشغول حالياً',
          'Router is busy',
        ),
        message: AthirStrings.tr(
          'الراوتر يزامن إعدادات سابقة الآن. انتظر بضع ثوانٍ ثم أعد المحاولة.',
          'The router is synchronizing previous settings. Wait a few seconds and try again.',
        ),
      );
    case RouterErrorCode.unreachable:
      return FriendlyRouterError(
        title: AthirStrings.tr(
          'انقطع الاتصال بالراوتر',
          'Lost connection to router',
        ),
        message: AthirStrings.tr(
          'تعذر إكمال الطلب لأن الاتصال بالراوتر انقطع أو استغرق وقتاً أطول من المعتاد. تأكد أن هاتفك متصل بنفس شبكة الواي فاي، أو أرسل التقرير لنا لنراجعه.',
          'The request could not finish because the connection to the router dropped or timed out. Make sure your phone is on the same Wi-Fi network, or send us the report to review.',
        ),
      );
    case RouterErrorCode.applyFailed:
      final is403 = statusCode == 403;
      return FriendlyRouterError(
        title: is403
            ? AthirStrings.tr(
                'الراوتر رفض الطلب (403)',
                'Router rejected the request (403)',
              )
            : AthirStrings.tr(
                'لم يتم حفظ التغيير على الراوتر',
                'Could not apply change on router',
              ),
        message: is403
            ? AthirStrings.tr(
                'رفض الراوتر تنفيذ هذه العملية بشكل غير متوقع. يمكنك إرسال تقرير المشكلة عبر واتساب حتى نراجعها ونصلحها فوراً.',
                'The router unexpectedly rejected this action. You can send the report on WhatsApp so we can review and fix it.',
              )
            : AthirStrings.tr(
                'حدث خطأ غير متوقع من الراوتر أثناء تنفيذ العملية. أرسل تقرير المشكلة عبر واتساب لنساعدك في حلها.',
                'An unexpected router error occurred while performing this action. Send the report on WhatsApp so we can look into it.',
              ),
      );
    case RouterErrorCode.parseError:
      return FriendlyRouterError(
        title: AthirStrings.tr(
          'تعذر قراءة رد الراوتر',
          'Could not read router response',
        ),
        message: AthirStrings.tr(
          'أعاد الراوتر بيانات بصيغة غير متوقعة. أرسل التقرير عبر واتساب لنطابقها مع إصدار السوفتوير لديك.',
          'The router returned an unexpected format. Send the report on WhatsApp so we can match it with your firmware version.',
        ),
      );
    case RouterErrorCode.sessionExpired:
      return FriendlyRouterError(
        title: AthirStrings.tr('انتهت جلسة الراوتر', 'Router session expired'),
        message: AthirStrings.tr(
          'سجّل الدخول مرة أخرى للمتابعة.',
          'Please sign in again to continue.',
        ),
      );
    case RouterErrorCode.sessionBusy:
      return FriendlyRouterError(
        title: AthirStrings.tr('توجد جلسة أخرى مفتوحة', 'Another session is active'),
        message: AthirStrings.tr(
          'الراوتر يسمح بجلسة إدارة واحدة فقط. أغلق صفحة الراوتر من المتصفح ثم أعد المحاولة.',
          'The router allows only one admin session at a time. Close the browser tab and try again.',
        ),
      );
    case RouterErrorCode.authFailed:
      return FriendlyRouterError(
        title: AthirStrings.tr('بيانات الدخول غير صحيحة', 'Invalid credentials'),
        message: AthirStrings.tr(
          'تحقق من اسم المستخدم وكلمة سر الراوتر وحاول مجدداً.',
          'Check your router username and password and try again.',
        ),
      );
    case RouterErrorCode.lockoutGuard:
      return FriendlyRouterError(
        title: AthirStrings.tr('حماية من حظر الدخول', 'Lockout protection active'),
        message: AthirStrings.tr(
          'تم رصد محاولتي دخول خاطئتين. تأكد من كلمة السر جيداً لتجنب حظر الدخول المؤقت.',
          'Two failed login attempts were detected. Double-check your password to avoid temporary lockout.',
        ),
      );
  }
}
