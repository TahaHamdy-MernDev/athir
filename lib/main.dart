import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'core/l10n/app_strings.dart';
import 'core/services/error_report_service.dart';
import 'core/services/update_checker_service.dart';
import 'core/theme/app_theme.dart';
import 'state/router_controller.dart';
import 'ui/screens/home_shell.dart';
import 'ui/screens/login_screen.dart';
import 'ui/widgets/brand_widgets.dart';
import 'ui/widgets/update_dialog.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    ErrorReportService.reportUnhandledCrash(
      details.exception,
      details.stack,
      appVersion: UpdateCheckerService.currentVersion,
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    ErrorReportService.reportUnhandledCrash(
      error,
      stack,
      appVersion: UpdateCheckerService.currentVersion,
    );
    return false;
  };
  runApp(const AthirApp());
}

class AthirApp extends StatefulWidget {
  const AthirApp({super.key});

  @override
  State<AthirApp> createState() => _AthirAppState();
}

class _AthirAppState extends State<AthirApp> {
  final RouterController _controller = RouterController();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  bool _startupUpdateChecked = false;

  @override
  void initState() {
    super.initState();
    _controller.init().then((_) => _checkStartupUpdate());
  }

  Future<void> _checkStartupUpdate() async {
    if (_startupUpdateChecked || !mounted) return;
    _startupUpdateChecked = true;
    final info = await UpdateCheckerService().checkLatest();
    if (info == null || !info.hasUpdate || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _navigatorKey.currentContext;
      if (ctx != null && ctx.mounted) {
        UpdateDialog.show(ctx, info);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return MaterialApp(
          navigatorKey: _navigatorKey,
          debugShowCheckedModeBanner: false,
          title: AthirStrings.appName,
          theme: AthirTheme.light(),
          darkTheme: AthirTheme.dark(),
          themeMode: _controller.themeMode,
          locale: _controller.locale,
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: !_controller.isInitialized
              ? const Scaffold(
                  body: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AthirLogo(size: 56),
                        SizedBox(height: 16),
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        ),
                      ],
                    ),
                  ),
                )
              : (_controller.isConnected
                  ? HomeShell(controller: _controller)
                  : LoginScreen(controller: _controller)),
        );
      },
    );
  }
}
