import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/services/update_checker_service.dart';
import '../../core/theme/app_theme.dart';

class UpdateDialog extends StatefulWidget {
  const UpdateDialog({super.key, required this.info});

  final AppUpdateInfo info;

  static Future<void> show(BuildContext context, AppUpdateInfo info) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => UpdateDialog(info: info),
    );
  }

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

enum _UpdatePhase { idle, downloading, needsPermission, installing, failed }

class _UpdateDialogState extends State<UpdateDialog> {
  final UpdateCheckerService _service = UpdateCheckerService();
  _UpdatePhase _phase = _UpdatePhase.idle;
  double _progress = 0;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String? _downloadedPath;
  String? _errorText;

  String _formatMb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  Future<void> _startUpdate() async {
    setState(() {
      _phase = _UpdatePhase.downloading;
      _progress = 0;
      _errorText = null;
    });

    try {
      final path = await _service.downloadApk(
        widget.info.downloadUrl,
        onProgress: (progress, received, total) {
          if (!mounted) return;
          setState(() {
            _progress = progress;
            _receivedBytes = received;
            _totalBytes = total;
          });
        },
      );
      _downloadedPath = path;
      if (!mounted) return;
      await _triggerInstall(path);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _phase = _UpdatePhase.failed;
        _errorText = AthirStrings.tr(
          'تعذر تحميل التحديث. تأكد من الاتصال بالإنترنت وحاول مرة أخرى.',
          'Failed to download update. Check your internet connection and try again.',
        );
      });
    }
  }

  Future<void> _triggerInstall(String path) async {
    final allowed = await _service.canInstallPackages();
    if (!allowed) {
      if (!mounted) return;
      setState(() => _phase = _UpdatePhase.needsPermission);
      return;
    }

    setState(() => _phase = _UpdatePhase.installing);
    final launched = await _service.installApk(path);
    if (!mounted) return;
    if (launched) {
      Navigator.of(context).pop();
      return;
    }

    setState(() {
      _phase = _UpdatePhase.failed;
      _errorText = AthirStrings.tr(
        'تعذر فتح مثبت أندرويد. حاول مرة أخرى.',
        'Could not launch the Android installer. Please try again.',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDownloading = _phase == _UpdatePhase.downloading;
    final pct = _progress >= 0 ? (_progress * 100).round() : null;

    return PopScope(
      canPop: !isDownloading,
      child: AlertDialog(
        title: Text(
          AthirStrings.tr(
            'يتوفر تحديث جديد v${widget.info.latestVersion}',
            'Update available: v${widget.info.latestVersion}',
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AthirStrings.tr(
                'الإصدار الحالي: v${widget.info.currentVersion}',
                'Current version: v${widget.info.currentVersion}',
              ),
              style: TextStyle(fontSize: 12, color: AthirColors.textMuted),
            ),
            if (_phase == _UpdatePhase.idle &&
                widget.info.releaseNotes.isNotEmpty) ...[
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 160),
                child: SingleChildScrollView(
                  child: Text(
                    widget.info.releaseNotes,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: AthirColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
            if (_phase == _UpdatePhase.downloading) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: _progress >= 0 ? _progress : null,
                borderRadius: BorderRadius.circular(6),
                minHeight: 8,
              ),
              const SizedBox(height: 8),
              Text(
                _totalBytes > 0
                    ? '${pct ?? 0}%  (${_formatMb(_receivedBytes)} / ${_formatMb(_totalBytes)} MB)'
                    : '${_formatMb(_receivedBytes)} MB',
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: AthirTheme.mono(size: 12, color: AthirColors.textMuted),
              ),
            ],
            if (_phase == _UpdatePhase.needsPermission) ...[
              const SizedBox(height: 14),
              Text(
                AthirStrings.tr(
                  'تم تحميل التحديث بنجاح! فعّل خيار "تثبيت التطبيقات غير المعروفة" لتطبيق أثير ثم اضغط "تثبيت".',
                  'Update downloaded! Enable "Install unknown apps" for Athir, then tap "Install".',
                ),
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: AthirColors.textPrimary,
                ),
              ),
            ],
            if (_phase == _UpdatePhase.installing) ...[
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    AthirStrings.tr(
                      'جارٍ فتح المثبت…',
                      'Opening installer…',
                    ),
                    style: TextStyle(color: AthirColors.textPrimary),
                  ),
                ],
              ),
            ],
            if (_phase == _UpdatePhase.failed && _errorText != null) ...[
              const SizedBox(height: 14),
              Text(
                _errorText!,
                style: TextStyle(fontSize: 13, color: AthirColors.danger),
              ),
            ],
          ],
        ),
        actions: [
          if (!isDownloading)
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AthirStrings.tr('لاحقاً', 'Later')),
            ),
          if (_phase == _UpdatePhase.idle && widget.info.isDirectApk)
            FilledButton(
              onPressed: _startUpdate,
              child: Text(AthirStrings.tr('تحديث الآن', 'Update now')),
            ),
          if (_phase == _UpdatePhase.failed)
            FilledButton(
              onPressed: _downloadedPath != null
                  ? () => _triggerInstall(_downloadedPath!)
                  : _startUpdate,
              child: Text(AthirStrings.tr('إعادة المحاولة', 'Retry')),
            ),
          if (_phase == _UpdatePhase.needsPermission) ...[
            OutlinedButton(
              onPressed: () => _service.openInstallSettings(),
              child: Text(AthirStrings.tr('الإعدادات', 'Settings')),
            ),
            FilledButton(
              onPressed: () {
                final path = _downloadedPath;
                if (path != null) _triggerInstall(path);
              },
              child: Text(AthirStrings.tr('تثبيت', 'Install')),
            ),
          ],
        ],
      ),
    );
  }
}
