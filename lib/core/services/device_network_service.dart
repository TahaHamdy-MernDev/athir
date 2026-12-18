import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:network_info_plus/network_info_plus.dart';

class DeviceNetworkService {
  DeviceNetworkService({
    NetworkInfo? networkInfo,
    LocalAuthentication? localAuth,
  })  : _networkInfo = networkInfo ?? NetworkInfo(),
        _localAuth = localAuth ?? LocalAuthentication();

  final NetworkInfo _networkInfo;
  final LocalAuthentication _localAuth;

  /// Attempts to auto-detect the current Wi-Fi Gateway IP.
  /// Returns null if unavailable or not connected to Wi-Fi.
  Future<String?> detectGatewayIp() async {
    try {
      final ip = await _networkInfo.getWifiGatewayIP();
      if (ip != null && ip.trim().isNotEmpty && ip != '0.0.0.0') {
        return ip.trim();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> isBiometricAvailable() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isSupported = await _localAuth.isDeviceSupported();
      return canCheck || isSupported;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticateForCredentials() async {
    try {
      final available = await isBiometricAvailable();
      if (!available) return true;
      return await _localAuth.authenticate(
        localizedReason: 'تحقق من هويتك لاستخدام بيانات الدخول المحفوظة للراوتر',
        biometricOnly: false,
      );
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
