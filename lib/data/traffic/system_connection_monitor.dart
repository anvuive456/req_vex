import 'dart:convert';
import 'dart:io';

import '../../application/traffic/traffic_services.dart';
import '../../domain/traffic/network_connection.dart';

/// Reads sockets with `netstat`/`tasklist` on Windows and `lsof` on macOS.
class SystemConnectionMonitor implements ConnectionMonitor {
  const SystemConnectionMonitor();

  @override
  Future<List<NetworkConnection>> read() async {
    final rows = Platform.isWindows
        ? await _readWindows()
        : Platform.isMacOS
        ? await _readMacOS()
        : throw UnsupportedError(
            'This platform does not support connection monitoring.',
          );
    rows.sort((a, b) {
      final app = a.app.compareTo(b.app);
      if (app != 0) return app;
      final pid = a.pid.compareTo(b.pid);
      return pid == 0 ? a.local.compareTo(b.local) : pid;
    });
    return rows;
  }

  static Future<List<NetworkConnection>> _readWindows() async {
    final system = Platform.environment['SystemRoot'] ?? r'C:\Windows';
    final [netstat, tasklist] = await Future.wait([
      Process.run('$system/System32/netstat.exe', ['-ano']),
      Process.run('$system/System32/tasklist.exe', ['/fo', 'csv', '/nh']),
    ]);
    if (netstat.exitCode != 0) {
      throw const ProcessException('netstat', ['-ano']);
    }
    final names = <String, String>{};
    final process = RegExp(r'^"((?:[^"]|"")*)","(\d+)"');
    for (final line in const LineSplitter().convert(
      tasklist.stdout as String,
    )) {
      final match = process.firstMatch(line);
      if (match != null) names[match[2]!] = match[1]!.replaceAll('""', '"');
    }
    final rows = <NetworkConnection>[];
    for (final line in const LineSplitter().convert(netstat.stdout as String)) {
      final fields = line.trim().split(RegExp(r'\s+'));
      final tcp = fields.first == 'TCP' && fields.length == 5;
      final udp = fields.first == 'UDP' && fields.length == 4;
      if (!tcp && !udp) continue;
      rows.add(
        NetworkConnection(
          app: names[fields.last] ?? 'Unknown',
          pid: int.tryParse(fields.last) ?? 0,
          protocol: fields.first,
          local: fields[1],
          remote: fields[2],
          state: tcp ? fields[3] : '',
        ),
      );
    }
    return rows;
  }

  static Future<List<NetworkConnection>> _readMacOS() async {
    final result = await Process.run('/usr/sbin/lsof', [
      '-nP',
      '-i',
      '-FpcfPnT',
    ]);
    if (result.exitCode != 0 && (result.stderr as String).trim().isNotEmpty) {
      throw const ProcessException('lsof', ['-i']);
    }
    final rows = <NetworkConnection>[];
    var pid = 0;
    var app = '', protocol = '', endpoint = '', state = '';
    void flush() {
      if (endpoint.isEmpty || protocol.isEmpty) return;
      final ends = endpoint.split('->');
      rows.add(
        NetworkConnection(
          app: app,
          pid: pid,
          protocol: protocol,
          local: ends.first,
          remote: ends.length > 1 ? ends.last : '*',
          state: state,
        ),
      );
    }

    // lsof -F prints one field per line, prefixed by its field letter.
    for (final line in const LineSplitter().convert(result.stdout as String)) {
      if (line.isEmpty) continue;
      final value = line.substring(1);
      switch (line[0]) {
        case 'p':
        case 'f':
          flush();
          protocol = endpoint = state = '';
          if (line[0] == 'p') {
            pid = int.tryParse(value) ?? 0;
            app = 'Unknown';
          }
        case 'c':
          app = value;
        case 'P':
          protocol = value;
        case 'n':
          endpoint = value;
        case 'T':
          if (value.startsWith('ST=')) state = value.substring(3);
      }
    }
    flush();
    return rows;
  }
}
