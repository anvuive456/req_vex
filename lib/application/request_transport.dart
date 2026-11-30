import '../domain/request_data.dart';
import '../domain/response_data.dart';

typedef RequestOperation = ({
  Future<ResponseData> response,
  void Function() cancel,
});

abstract interface class RequestTransport {
  RequestOperation start(RequestData request);
}
