import '../domain/request_collection.dart';
import '../domain/request_data.dart';
import 'collection_request_context.dart';
import 'request_script.dart';
import 'request_transport.dart';

/// Resolves a request against its collection path and starts it, running the
/// request script when one is present.
class RequestRunner {
  const RequestRunner(this._transport, this._scriptRunner);

  final RequestTransport _transport;
  final RequestScriptRunner _scriptRunner;

  /// Throws [FormatException] when the resolved request is invalid.
  RequestOperation start(
    RequestData request,
    List<RequestCollection> path, {
    required void Function(String line) onLog,
  }) {
    final hasScript = request.script.trim().isNotEmpty;
    final data = CollectionRequestContext.resolve(request, path);
    if (!hasScript) {
      // Scripts may still fix the URL, so only validate plain requests here.
      data.uri;
      return _transport.start(data);
    }
    return startScriptedRequest(
      transport: _transport,
      runner: _scriptRunner,
      request: data,
      variables: CollectionRequestContext.variablesFor(path),
      onLog: onLog,
    );
  }
}
