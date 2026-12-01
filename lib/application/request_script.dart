import '../domain/request_data.dart';
import '../domain/response_data.dart';
import 'request_failure.dart';
import 'request_failure_kind.dart';
import 'request_transport.dart';

abstract interface class RequestScriptRunner {
  RequestScriptSession open(void Function(String) onLog);
}

abstract interface class RequestScriptSession {
  Future<RequestData> prepare(
    RequestData request,
    Map<String, String> variables,
  );
  Future<void> finish(ResponseData response);
  void close();
}

RequestOperation startScriptedRequest({
  required RequestTransport transport,
  required RequestScriptRunner runner,
  required RequestData request,
  required Map<String, String> variables,
  required void Function(String) onLog,
}) {
  var canceled = false;
  final session = runner.open((line) {
    if (!canceled) onLog(line);
  });
  RequestOperation? exchange;

  Future<ResponseData> send() async {
    try {
      final prepared = await session.prepare(request, variables);
      if (canceled) {
        throw const RequestFailure(
          RequestFailureKind.invalid,
          'Request canceled.',
        );
      }
      prepared.uri;
      exchange = transport.start(prepared);
      final response = await exchange!.response;
      if (!canceled) {
        try {
          await session.finish(response);
        } catch (error) {
          if (!canceled) onLog('After response: ${_message(error)}');
        }
      }
      return response;
    } on FormatException catch (error) {
      if (!canceled) onLog('Script: ${error.message}');
      throw RequestFailure(
        RequestFailureKind.invalid,
        'Script: ${error.message}',
      );
    } finally {
      session.close();
    }
  }

  return (
    response: send(),
    cancel: () {
      canceled = true;
      exchange?.cancel();
      session.close();
    },
  );
}

String _message(Object error) =>
    error is FormatException ? error.message : error.toString();
