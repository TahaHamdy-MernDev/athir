import 'package:flutter_test/flutter_test.dart';
import 'package:hg8145v5_app/core/theme/app_theme.dart';
import 'package:hg8145v5_app/main.dart';
import 'package:hg8145v5_app/router/router_models.dart';
import 'package:hg8145v5_app/state/router_controller.dart';
import 'package:hg8145v5_app/ui/screens/share_qr_screen.dart';
import 'package:hg8145v5_app/ui/screens/speed_test_screen.dart';
import 'package:hg8145v5_app/ui/widgets/brand_widgets.dart';
import 'package:material_ui/material_ui.dart';

class _FakeController extends RouterController {
  @override
  RouterSnapshot? get snapshot => RouterSnapshot(
        fetchedAt: DateTime(2026),
        optical: const OpticalHealth(
          ontStatus: 'O5',
          rxPowerDbm: -18.4,
          txPowerDbm: 2.1,
          temperatureC: 46,
        ),
        vitals: const DeviceVitals(model: 'Huawei HG8145V5'),
        band24: const WifiBandConfig(
          band: WifiBand.band24,
          ssidIndex: 1,
          ssid: 'Athir_2G',
          enabled: true,
          maxAssociatedDevices: 16,
          authMode: '11i',
          encryptMode: 'AESEncryption',
          isolation: false,
          wpaKey: 'Pass123456',
        ),
        band5: const WifiBandConfig(
          band: WifiBand.band5,
          ssidIndex: 5,
          ssid: 'Athir_5G',
          enabled: true,
          maxAssociatedDevices: 16,
          authMode: '11i',
          encryptMode: 'AESEncryption',
          isolation: false,
          wpaKey: 'Pass123456',
        ),
        security: const SystemSecurityState(
          firewallLevel: 'Medium',
          ntpEnabled: true,
        ),
        devices: const [],
        macFilter: const MacFilterConfig(mode: MacFilterMode.off, entries: []),
      );
}

void main() {
  testWidgets('AthirApp boots without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(const AthirApp());
    expect(find.byType(AthirApp), findsOneWidget);
  });

  testWidgets('ShareQrScreen renders in all scopes without layout error',
      (WidgetTester tester) async {
    final c = _FakeController();
    await tester.pumpWidget(
      MaterialApp(
        theme: AthirTheme.dark(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ShareQrScreen(controller: c, initialScope: WifiBandScope.all),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('شارك الواي فاي'), findsOneWidget);
  });

  testWidgets('SpeedTestScreen renders cleanly in Arabic RTL',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AthirTheme.dark(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const SpeedTestScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('اختبار سرعة الإنترنت'), findsOneWidget);
    expect(find.text('ابدأ اختبار السرعة'), findsOneWidget);
  });
}
