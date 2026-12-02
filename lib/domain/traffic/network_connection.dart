/// An open socket observed on the local machine and the process that owns it.
class NetworkConnection {
  const NetworkConnection({
    required this.app,
    required this.pid,
    required this.protocol,
    required this.local,
    required this.remote,
    this.state = '',
  });

  final String app;
  final int pid;

  /// `TCP` or `UDP`.
  final String protocol;

  /// Local endpoint, `host:port` or `[ipv6]:port`.
  final String local;
  final String remote;
  final String state;
}
