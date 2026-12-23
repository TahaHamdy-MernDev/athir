import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

enum SpeedTestPhase {
  idle,
  ping,
  download,
  upload,
  done,
  cancelled,
  failed,
}

class SpeedTestSnapshot {
  const SpeedTestSnapshot({
    required this.phase,
    this.pingMs,
    this.jitterMs,
    this.downloadMbps,
    this.uploadMbps,
    this.liveMbps = 0,
    this.progress = 0,
    this.bytesUsed = 0,
    this.errorMessage,
  });

  final SpeedTestPhase phase;
  final double? pingMs;
  final double? jitterMs;
  final double? downloadMbps;
  final double? uploadMbps;
  final double liveMbps;
  final double progress; // 0.0 .. 1.0 overall progress
  final int bytesUsed;
  final String? errorMessage;

  double get megabytesUsed => bytesUsed / (1024 * 1024);

  SpeedTestSnapshot copyWith({
    SpeedTestPhase? phase,
    double? pingMs,
    double? jitterMs,
    double? downloadMbps,
    double? uploadMbps,
    double? liveMbps,
    double? progress,
    int? bytesUsed,
    String? errorMessage,
  }) {
    return SpeedTestSnapshot(
      phase: phase ?? this.phase,
      pingMs: pingMs ?? this.pingMs,
      jitterMs: jitterMs ?? this.jitterMs,
      downloadMbps: downloadMbps ?? this.downloadMbps,
      uploadMbps: uploadMbps ?? this.uploadMbps,
      liveMbps: liveMbps ?? this.liveMbps,
      progress: progress ?? this.progress,
      bytesUsed: bytesUsed ?? this.bytesUsed,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

class SpeedTestCancelToken {
  bool _cancelled = false;
  HttpClient? _activeClient;

  bool get isCancelled => _cancelled;

  void attach(HttpClient client) {
    _activeClient = client;
    if (_cancelled) {
      client.close(force: true);
    }
  }

  void cancel() {
    _cancelled = true;
    _activeClient?.close(force: true);
    _activeClient = null;
  }
}

/// Zero-dependency real internet speed test powered by Cloudflare Speed endpoints.
/// Measures Ping + Jitter, Download (Mbps), and Upload (Mbps) with strict byte &
/// time caps so capped-quota fiber lines don't waste unnecessary data.
class SpeedTestService {
  SpeedTestService({
    String? downloadBaseUrl,
    String? uploadUrl,
    this.downloadBytes = 10 * 1000 * 1000, // 10 MB max (Cloudflare per-request limit)
    this.uploadBytes = 4 * 1000 * 1000, // 4 MB max
    this.maxDownloadDuration = const Duration(seconds: 6),
    this.maxUploadDuration = const Duration(seconds: 5),
    this.pingProbes = 5,
  })  : downloadBaseUrl =
            downloadBaseUrl ?? 'https://speed.cloudflare.com/__down',
        uploadUrl = uploadUrl ?? 'https://speed.cloudflare.com/__up';

  final String downloadBaseUrl;
  final String uploadUrl;
  final int downloadBytes;
  final int uploadBytes;
  final Duration maxDownloadDuration;
  final Duration maxUploadDuration;
  final int pingProbes;

  static double bytesPerSecToMbps(double bytesPerSec) {
    if (bytesPerSec <= 0 || bytesPerSec.isNaN || bytesPerSec.isInfinite) {
      return 0;
    }
    return (bytesPerSec * 8.0) / 1000000.0;
  }

  static double computeMedian(List<double> values) {
    if (values.isEmpty) return 0;
    final sorted = List<double>.from(values)..sort();
    final mid = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[mid];
    return (sorted[mid - 1] + sorted[mid]) / 2.0;
  }

  static double computeJitter(List<double> samples) {
    if (samples.length < 2) return 0;
    var sum = 0.0;
    for (var i = 1; i < samples.length; i++) {
      sum += (samples[i] - samples[i - 1]).abs();
    }
    return sum / (samples.length - 1);
  }

  Future<SpeedTestSnapshot> run({
    required void Function(SpeedTestSnapshot snapshot) onUpdate,
    SpeedTestCancelToken? cancelToken,
  }) async {
    final token = cancelToken ?? SpeedTestCancelToken();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8)
      ..idleTimeout = const Duration(seconds: 10);
    token.attach(client);

    var state = const SpeedTestSnapshot(
      phase: SpeedTestPhase.ping,
      progress: 0.04,
    );
    onUpdate(state);

    try {
      // 1. Ping & Jitter phase (0.0 .. 0.15)
      final pingSamples = <double>[];
      for (var i = 0; i < pingProbes; i++) {
        if (token.isCancelled) {
          state = state.copyWith(phase: SpeedTestPhase.cancelled, liveMbps: 0);
          onUpdate(state);
          return state;
        }
        final sw = Stopwatch()..start();
        final uri = Uri.parse('$downloadBaseUrl?bytes=0');
        final req = await client.getUrl(uri);
        req.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
        final res = await req.close().timeout(const Duration(seconds: 6));
        await res.drain<void>();
        sw.stop();

        // Skip first probe (TLS handshake warmup) once we have more than 1 probe.
        if (i > 0 || pingProbes == 1) {
          pingSamples.add(sw.elapsedMicroseconds / 1000.0);
        }

        final currentPing =
            pingSamples.isNotEmpty ? computeMedian(pingSamples) : null;
        final currentJitter =
            pingSamples.length >= 2 ? computeJitter(pingSamples) : null;
        state = state.copyWith(
          phase: SpeedTestPhase.ping,
          pingMs: currentPing,
          jitterMs: currentJitter,
          progress: 0.04 + ((i + 1) / pingProbes) * 0.11,
        );
        onUpdate(state);
      }

      if (token.isCancelled) {
        state = state.copyWith(phase: SpeedTestPhase.cancelled, liveMbps: 0);
        onUpdate(state);
        return state;
      }

      // 2. Download phase (0.15 .. 0.65)
      state = state.copyWith(
        phase: SpeedTestPhase.download,
        liveMbps: 0,
        progress: 0.16,
      );
      onUpdate(state);

      final dlUri = Uri.parse('$downloadBaseUrl?bytes=$downloadBytes');
      final dlReq = await client.getUrl(dlUri);
      dlReq.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
      final dlRes = await dlReq.close().timeout(const Duration(seconds: 10));
      if (dlRes.statusCode < 200 || dlRes.statusCode >= 300) {
        throw HttpException('Download HTTP ${dlRes.statusCode}', uri: dlUri);
      }

      var dlReceived = 0;
      final dlSw = Stopwatch()..start();
      var lastEmitMs = 0;

      await for (final chunk in dlRes) {
        if (token.isCancelled) {
          client.close(force: true);
          state = state.copyWith(phase: SpeedTestPhase.cancelled, liveMbps: 0);
          onUpdate(state);
          return state;
        }
        dlReceived += chunk.length;
        final elapsedMs = dlSw.elapsedMilliseconds;
        if (elapsedMs - lastEmitMs >= 120 && elapsedMs > 0) {
          lastEmitMs = elapsedMs;
          final bps = dlReceived / (elapsedMs / 1000.0);
          final mbps = bytesPerSecToMbps(bps);
          final byBytes = dlReceived / downloadBytes;
          final byTime = elapsedMs / maxDownloadDuration.inMilliseconds;
          final dlFrac = math.min(1.0, math.max(byBytes, byTime));
          state = state.copyWith(
            phase: SpeedTestPhase.download,
            liveMbps: mbps,
            downloadMbps: mbps,
            bytesUsed: dlReceived,
            progress: 0.16 + dlFrac * 0.49,
          );
          onUpdate(state);
        }
        if (dlSw.elapsed >= maxDownloadDuration) {
          break;
        }
      }
      dlSw.stop();
      final dlSeconds = math.max(0.05, dlSw.elapsedMicroseconds / 1000000.0);
      final finalDlMbps = bytesPerSecToMbps(dlReceived / dlSeconds);
      state = state.copyWith(
        phase: SpeedTestPhase.download,
        downloadMbps: finalDlMbps,
        liveMbps: finalDlMbps,
        bytesUsed: dlReceived,
        progress: 0.65,
      );
      onUpdate(state);

      if (token.isCancelled) {
        state = state.copyWith(phase: SpeedTestPhase.cancelled, liveMbps: 0);
        onUpdate(state);
        return state;
      }

      // 3. Upload phase (0.65 .. 1.0)
      state = state.copyWith(
        phase: SpeedTestPhase.upload,
        liveMbps: 0,
        progress: 0.67,
      );
      onUpdate(state);

      // Upload in 4 chunks (e.g. 1 MB each) up to maxUploadDuration so progress
      // updates smoothly and finishes quickly on slow or fast lines alike.
      final chunkCount = 4;
      final perChunkBytes = math.max(64 * 1024, uploadBytes ~/ chunkCount);
      final payloadChunk = Uint8List(perChunkBytes);
      // Fill with non-zero pattern to avoid any transparent compression.
      for (var i = 0; i < payloadChunk.length; i += 64) {
        payloadChunk[i] = (i * 31 + 17) & 0xFF;
      }

      var ulSentTotal = 0;
      final ulSw = Stopwatch()..start();

      for (var c = 0; c < chunkCount; c++) {
        if (token.isCancelled) {
          state = state.copyWith(phase: SpeedTestPhase.cancelled, liveMbps: 0);
          onUpdate(state);
          return state;
        }
        final upUri = Uri.parse(uploadUrl);
        final upReq = await client.postUrl(upUri);
        upReq.headers.contentType = ContentType.binary;
        upReq.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
        upReq.contentLength = payloadChunk.length;
        upReq.add(payloadChunk);
        await upReq.flush();
        final upRes = await upReq.close().timeout(const Duration(seconds: 12));
        await upRes.drain<void>();
        if (upRes.statusCode < 200 || upRes.statusCode >= 300) {
          throw HttpException('Upload HTTP ${upRes.statusCode}', uri: upUri);
        }

        ulSentTotal += payloadChunk.length;
        final elapsedSec = math.max(0.05, ulSw.elapsedMicroseconds / 1000000.0);
        final mbps = bytesPerSecToMbps(ulSentTotal / elapsedSec);
        final byChunks = (c + 1) / chunkCount;
        final byTime = ulSw.elapsedMilliseconds / maxUploadDuration.inMilliseconds;
        final ulFrac = math.min(1.0, math.max(byChunks, byTime));
        state = state.copyWith(
          phase: SpeedTestPhase.upload,
          liveMbps: mbps,
          uploadMbps: mbps,
          bytesUsed: dlReceived + ulSentTotal,
          progress: 0.67 + ulFrac * 0.31,
        );
        onUpdate(state);

        if (ulSw.elapsed >= maxUploadDuration) {
          break;
        }
      }
      ulSw.stop();

      final finalUlSec = math.max(0.05, ulSw.elapsedMicroseconds / 1000000.0);
      final finalUlMbps = bytesPerSecToMbps(ulSentTotal / finalUlSec);

      state = state.copyWith(
        phase: SpeedTestPhase.done,
        downloadMbps: finalDlMbps,
        uploadMbps: finalUlMbps,
        liveMbps: finalDlMbps,
        bytesUsed: dlReceived + ulSentTotal,
        progress: 1.0,
      );
      onUpdate(state);
      return state;
    } catch (e) {
      if (token.isCancelled) {
        state = state.copyWith(phase: SpeedTestPhase.cancelled, liveMbps: 0);
        onUpdate(state);
        return state;
      }
      state = state.copyWith(
        phase: SpeedTestPhase.failed,
        liveMbps: 0,
        errorMessage: e.toString(),
      );
      onUpdate(state);
      return state;
    } finally {
      client.close(force: true);
    }
  }
}
