import 'package:material_ui/material_ui.dart';

import 'core/l10n/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'state/router_controller.dart';
import 'ui/screens/home_shell.dart';
import 'ui/screens/login_screen.dart';
import 'ui/widgets/brand_widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AthirApp());
}

class AthirApp extends StatefulWidget {
  const AthirApp({super.key});

  @override
  State<AthirApp> createState() => _AthirAppState();
}

class _AthirAppState extends State<AthirApp> {
  final RouterController _controller = RouterController();

  @override
  void initState() {
    super.initState();
    _controller.init();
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
