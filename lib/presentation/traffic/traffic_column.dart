import '../../domain/traffic/captured_request.dart';

/// A column of the traffic table. [weight] shares the table width.
enum TrafficColumn {
  method('Method', 2),
  url('URL', 7),
  protocol('Protocol', 2),
  application('Application', 3),
  status('Code', 2),
  server('Server IP', 3),
  duration('Duration', 2),
  size('Size', 2),
  client('Client IP', 3);

  const TrafficColumn(this.title, this.weight);

  final String title;
  final int weight;

  static final totalWeight = values.fold(0, (sum, c) => sum + c.weight);

  /// Fraction of the data columns' width given to this column.
  double get share => weight / totalWeight;

  /// URLs, addresses and measurements use the monospace face.
  bool get monospace => switch (this) {
    url || status || server || duration || size || client => true,
    method || protocol || application => false,
  };

  String text(CapturedRequest request) => switch (this) {
    method => request.method,
    url => request.url,
    protocol => request.protocol,
    application => request.app,
    status => request.statusCode?.toString() ?? '',
    server => request.serverAddress,
    duration => request.durationMs == null ? '' : '${request.durationMs} ms',
    size => request.hasResponse ? '${request.size} B' : '',
    client => request.clientAddress,
  };
}
