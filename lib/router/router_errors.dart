enum RouterErrorCode {
  unreachable,
  routerBusy,
  authFailed,
  lockoutGuard,
  sessionBusy,
  sessionExpired,
  applyFailed,
  parseError,
}

enum WifiSaveOutcome {
  confirmed,
  sentUnverified,
  failed,
}

class RouterException implements Exception {
  const RouterException(
    this.code,
    this.message, {
    this.statusCode,
    this.endpoint,
    this.action,
    this.rawDetail,
    this.band,
    this.busyCheckResult,
    this.verifyResult,
  });

  final RouterErrorCode code;
  final String message;
  final int? statusCode;
  final String? endpoint;
  final String? action;
  final String? rawDetail;
  final String? band;
  final String? busyCheckResult;
  final String? verifyResult;

  /// True for unexpected router/server failures that should open the
  /// dedicated ErrorReportScreen instead of showing a raw SnackBar.
  bool get isReportableServerError {
    switch (code) {
      case RouterErrorCode.authFailed:
      case RouterErrorCode.lockoutGuard:
      case RouterErrorCode.sessionBusy:
      case RouterErrorCode.sessionExpired:
      case RouterErrorCode.routerBusy:
        return false;
      case RouterErrorCode.unreachable:
      case RouterErrorCode.applyFailed:
      case RouterErrorCode.parseError:
        return true;
    }
  }

  RouterException withContext({
    String? action,
    String? endpoint,
    String? band,
    String? busyCheckResult,
    String? verifyResult,
  }) {
    return RouterException(
      code,
      message,
      statusCode: statusCode,
      endpoint: this.endpoint ?? endpoint,
      action: this.action ?? action,
      rawDetail: rawDetail,
      band: this.band ?? band,
      busyCheckResult: this.busyCheckResult ?? busyCheckResult,
      verifyResult: this.verifyResult ?? verifyResult,
    );
  }

  @override
  String toString() => 'RouterException($code): $message';
}
