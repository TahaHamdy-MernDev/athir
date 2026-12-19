import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../state/router_controller.dart';
import 'devices_tab.dart';
import 'health_audit_tab.dart';
import 'settings_tab.dart';
import 'wifi_tab.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});

  final RouterController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  void _selectTab(int idx) {
    setState(() => _index = idx);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final hasNewDevices = c.newDevices.isNotEmpty;

    final tabs = [
      OverviewTab(
        controller: c,
        onOpenDevicesTab: () => _selectTab(1),
      ),
      DevicesTab(controller: c),
      WifiTab(controller: c),
      SettingsTab(controller: c),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _index,
          children: tabs,
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AthirColors.surface,
          border: Border(
            top: BorderSide(color: AthirColors.border, width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 66,
            child: Row(
              children: [
                _NavItem(
                  label: AthirStrings.tr('الرئيسية', 'Home'),
                  icon: Icons.shield_outlined,
                  activeIcon: Icons.shield_rounded,
                  selected: _index == 0,
                  onTap: () => _selectTab(0),
                ),
                _NavItem(
                  label: AthirStrings.tr('الأجهزة', 'Devices'),
                  icon: Icons.devices_outlined,
                  activeIcon: Icons.devices_rounded,
                  selected: _index == 1,
                  showDot: hasNewDevices,
                  onTap: () => _selectTab(1),
                ),
                _NavItem(
                  label: AthirStrings.tr('الواي فاي', 'Wi-Fi'),
                  icon: Icons.wifi_rounded,
                  activeIcon: Icons.wifi_rounded,
                  selected: _index == 2,
                  onTap: () => _selectTab(2),
                ),
                _NavItem(
                  label: AthirStrings.tr('الإعدادات', 'Settings'),
                  icon: Icons.tune_rounded,
                  activeIcon: Icons.tune_rounded,
                  selected: _index == 3,
                  onTap: () => _selectTab(3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.selected,
    required this.onTap,
    this.showDot = false,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool selected;
  final VoidCallback onTap;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AthirColors.accent : AthirColors.textMuted;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(selected ? activeIcon : icon, size: 22, color: color),
                if (showDot)
                  Positioned(
                    top: -2,
                    left: -4,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: AthirColors.warning,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
