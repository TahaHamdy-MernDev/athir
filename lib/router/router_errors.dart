enum RouterErrorCode {
  unreachable,
  authFailed,
  lockoutGuard,
  sessionBusy,
  sessionExpired,
  applyFailed,
  parseError,
}

class RouterException implements Exception {
  const RouterException(
    this.code,
    this.message, {
    this.statusCode,
  });

  final RouterErrorCode code;
  final String message;
  final int? statusCode;

  @override
  String toString() => 'RouterException($code): $message';
}
