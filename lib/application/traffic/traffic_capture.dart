import '../../domain/traffic/captured_request.dart';

sealed class CaptureEvent {
  const CaptureEvent();
}

/// The engine is listening and the OS capture permission was granted.
final class CaptureReady extends CaptureEvent {
  const CaptureReady();
}

/// A request was recorded or updated; the same [CapturedRequest.id] repeats
/// as the exchange progresses.
final class RequestCaptured extends CaptureEvent {
  const RequestCaptured(this.request);

  final CapturedRequest request;
}

/// The engine exited. This is always the last event of a session.
final class CaptureEnded extends CaptureEvent {
  const CaptureEnded({required this.exitCode, this.diagnostic = ''});

  final int exitCode;

  /// The engine's last diagnostic line, if any.
  final String diagnostic;
}

abstract interface class CaptureSession {
  /// Public CA certificate that clients must trust to inspect HTTPS.
  String get certificatePath;

  /// Single-subscription stream that closes after [CaptureEnded].
  Stream<CaptureEvent> get events;

  /// Asks the engine to stop; completes when it has exited.
  Future<void> stop();
}

abstract interface class TrafficCapture {
  Future<CaptureSession> start();
}
