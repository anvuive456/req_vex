import 'captured_request.dart';

enum TrafficFilter {
  all('All'),
  http('Http'),
  https('Https'),
  websocket('Websocket'),
  http1('HTTP1'),
  http2('HTTP2'),
  json('JSON'),
  xml('XML'),
  text('Text'),
  html('HTML'),
  javascript('JS'),
  image('Image'),
  media('Media'),
  binary('Binary'),
  informational('1xx'),
  success('2xx'),
  redirect('3xx'),
  clientError('4xx'),
  serverError('5xx');

  const TrafficFilter(this.label);

  final String label;

  bool matches(CapturedRequest request) {
    final mime = request.mimeType.toLowerCase().split(';').first;
    final statusClass = (request.statusCode ?? 0) ~/ 100;
    return switch (this) {
      all => true,
      http => request.scheme == 'http',
      https => request.scheme == 'https',
      websocket => request.websocket,
      http1 => request.protocol.startsWith('HTTP/1'),
      http2 => request.protocol.startsWith('HTTP/2'),
      json => mime.endsWith('/json') || mime.endsWith('+json'),
      xml => mime.endsWith('/xml') || mime.endsWith('+xml'),
      text => mime.startsWith('text/'),
      html => mime == 'text/html',
      javascript => mime.contains('javascript') || mime.contains('ecmascript'),
      image => mime.startsWith('image/'),
      media => mime.startsWith('audio/') || mime.startsWith('video/'),
      binary => mime == 'application/octet-stream',
      informational => statusClass == 1,
      success => statusClass == 2,
      redirect => statusClass == 3,
      clientError => statusClass == 4,
      serverError => statusClass == 5,
    };
  }
}
