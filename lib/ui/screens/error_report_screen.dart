import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/l10n/router_error_text.dart';
import '../../core/services/error_report_service.dart';
import '../../core/theme/app_theme.dart';
import '../../router/router_errors.dart';

class ErrorReportScreen extends StatefulWidget {
  const ErrorReportScreen({
    super.key,
    required this.error,
    this.action,
    this.firmwareVersion,
    this.appVersion = '1.2.1',
    this.onRetry,
  });

  final RouterException error;
  final String? action;
  final String? firmwareVersion;
  final String appVersion;
  final VoidCallback? onRetry;

  static Future<void> open(
    BuildContext context, {
    required RouterException error,
    String? action,
    String? firmwareVersion,
    VoidCallback? onRetry,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ErrorReportScreen(
          error: error,
          action: action,
          firmwareVersion: firmwareVersion,
          onRetry: onRetry,
        ),
      ),
    );
  }

  @override
  State<ErrorReportScreen> createState() => _ErrorReportScreenState();
}

class _ErrorReportScreenState extends State<ErrorReportScreen> {
  bool _showDetails = false;
  bool _sending = false;
  bool _sendingGitHub = false;
  int? _submittedIssueNumber;
  late final String _reportText;

  @override
  void initState() {
    super.initState();
    _reportText = ErrorReportService.buildReportText(
      error: widget.error,
      action: widget.action,
      firmwareVersion: widget.firmwareVersion,
      appVersion: widget.appVersion,
    );
  }

  Future<void> _sendToGitHub() async {
    if (_sendingGitHub || _submittedIssueNumber != null) return;
    setState(() => _sendingGitHub = true);
    final res = await ErrorReportService.submitToGitHubWorker(
      title:
          '[App v${widget.appVersion}] ${widget.action ?? widget.error.action ?? widget.error.code.name}',
      body: _reportText,
      kind: 'beta-router',
    );
    if (!mounted) return;
    setState(() {
      _sendingGitHub = false;
      if (res.ok) _submittedIssueNumber = res.issueNumber ?? 0;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res.ok
              ? AthirStrings.tr(
                  res.issueNumber != null
                      ? 'تم إرسال التقرير تلقائياً للمطور (#${res.issueNumber}). شكراً لك!'
                      : 'تم إرسال التقرير تلقائياً للمطور. شكراً لك!',
                  res.issueNumber != null
                      ? 'Report sent automatically (#${res.issueNumber}). Thank you!'
                      : 'Report sent automatically. Thank you!',
                )
              : AthirStrings.tr(
                  'تعذر الإرسال التلقائي، يمكنك الإرسال عبر واتساب أو نسخ التفاصيل.',
                  'Auto-submit failed. You can send via WhatsApp or copy details.',
                ),
        ),
      ),
    );
  }

  Future<void> _sendWhatsApp() async {
    setState(() => _sending = true);
    final ok = await ErrorReportService.sendViaWhatsApp(_reportText);
    if (!mounted) return;
    setState(() => _sending = false);
    if (!ok) {
      await _copyReport();
    }
  }

  Future<void> _copyReport() async {
    await Clipboard.setData(ClipboardData(text: _reportText));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AthirStrings.tr(
            'تم نسخ تفاصيل التقرير.',
            'Report details copied.',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final friendly = friendlyErrorFor(
      widget.error.code,
      statusCode: widget.error.statusCode,
    );

    return Scaffold(
      backgroundColor: AthirColors.bg,
      appBar: AppBar(
        title: Text(AthirStrings.tr('تقرير مشكلة', 'Error report')),
        backgroundColor: AthirColors.bg,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: AthirColors.danger.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.warning_amber_rounded,
                  size: 36,
                  color: AthirColors.danger,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              friendly.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AthirColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              friendly.message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.6,
                color: AthirColors.textMuted,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: (_sendingGitHub || _submittedIssueNumber != null)
                  ? null
                  : _sendToGitHub,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _sendingGitHub
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      _submittedIssueNumber != null
                          ? Icons.check_circle_rounded
                          : Icons.cloud_upload_outlined,
                    ),
              label: Text(
                _submittedIssueNumber != null
                    ? AthirStrings.tr(
                        'تم الإرسال للمطور (#$_submittedIssueNumber)',
                        'Sent to developer (#$_submittedIssueNumber)',
                      )
                    : AthirStrings.tr(
                        'إرسال التقرير تلقائياً للمطور',
                        'Send report automatically',
                      ),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _sending ? null : _sendWhatsApp,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1B8755),
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.chat_rounded),
              label: Text(
                AthirStrings.tr(
                  'إرسال التقرير عبر واتساب',
                  'Send report via WhatsApp',
                ),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _copyReport,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.copy_rounded),
              label: Text(
                AthirStrings.tr('نسخ التفاصيل', 'Copy details'),
              ),
            ),
            if (widget.onRetry != null) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onRetry?.call();
                },
                icon: const Icon(Icons.refresh_rounded),
                label: Text(
                  AthirStrings.tr('إعادة المحاولة', 'Try again'),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Container(
              decoration: BoxDecoration(
                color: AthirColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AthirColors.border),
              ),
              child: Column(
                children: [
                  ListTile(
                    onTap: () => setState(() => _showDetails = !_showDetails),
                    title: Text(
                      AthirStrings.tr(
                        'عرض تفاصيل التقرير (بدون كلمات سر)',
                        'View report details (no passwords)',
                      ),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AthirColors.textPrimary,
                      ),
                    ),
                    trailing: Icon(
                      _showDetails
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      color: AthirColors.textMuted,
                    ),
                  ),
                  if (_showDetails)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      child: SelectableText(
                        _reportText,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 12,
                          height: 1.5,
                          color: AthirColors.textMuted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              AthirStrings.tr(
                'تم إزالة أي كلمات سر أو رموز جلسة تلقائياً من التقرير قبل الإرسال.',
                'Passwords and session tokens are automatically stripped before sending.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: AthirColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
