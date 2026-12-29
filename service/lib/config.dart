import 'dart:convert';
import 'dart:io';

import 'access.dart';

class ServiceConfig {
  ServiceConfig._({
    required this.port,
    required this.perUser,
    required this.readLimit,
    required this.session,
    required this.guestSession,
    required this.keyedFixtureEnabled,
  });

  final int port;
  final int perUser;
  final int readLimit;
  final String session;
  final String? guestSession;
  final bool keyedFixtureEnabled;

  static Future<ServiceConfig> load(
    List<String> args,
    Map<String, String> environment,
  ) async {
    final values = switch (args) {
      [] => <String, String>{},
      ['--env-file', final path] => await _readFile(path),
      _ => throw const FormatException('Usage: server.dart [--env-file PATH]'),
    };
    String? value(String name) => environment[name] ?? values[name];

    int positive(String name, int fallback, int max) {
      final raw = value(name);
      if (raw == null) return fallback;
      final number = int.tryParse(raw, radix: 10);
      if (number == null || number < 1 || number > max) {
        throw FormatException('$name must be between 1 and $max.');
      }
      return number;
    }

    final session = value('GDV_REPLAY_SESSION');
    if (!validToken(session)) {
      throw const FormatException(
        'Set GDV_REPLAY_SESSION to 32 lowercase hexadecimal characters.',
      );
    }
    final key = value('GDV_KEYED_FIXTURE_KEY');
    final guest = value('GDV_GUEST_SESSION') ?? '';
    if (guest.isNotEmpty &&
        (!validToken(guest) || guest == session || guest == key)) {
      throw const FormatException(
        'Use a distinct 32-character lowercase hex GDV_GUEST_SESSION.',
      );
    }
    return ServiceConfig._(
      port: positive('GDV_PORT', 8787, 65535),
      perUser: positive('GDV_USER_LIMIT', 12, 12),
      readLimit: positive('GDV_READ_LIMIT', 40, 40),
      session: session!,
      guestSession: guest.isEmpty ? null : guest,
      keyedFixtureEnabled: validToken(key) && key != session,
    );
  }

  static Future<Map<String, String>> _readFile(String path) async {
    const names = {
      'GDV_PORT',
      'GDV_USER_LIMIT',
      'GDV_READ_LIMIT',
      'GDV_REPLAY_SESSION',
      'GDV_GUEST_SESSION',
      'GDV_KEYED_FIXTURE_KEY',
    };
    const invalid = FormatException('Invalid service configuration file.');
    final bytes = <int>[];
    try {
      final file = File(path);
      if (await FileSystemEntity.type(path) != FileSystemEntityType.file) {
        throw invalid;
      }
      await for (final chunk in file.openRead(0, 4097)) {
        bytes.addAll(chunk);
      }
    } on FileSystemException {
      throw const FormatException(
        'Cannot read the service configuration file.',
      );
    }
    if (bytes.length > 4096) throw invalid;
    final values = <String, String>{};
    try {
      for (final raw in const LineSplitter().convert(utf8.decode(bytes))) {
        final line = raw.trim();
        if (line.isEmpty || line.startsWith('#')) continue;
        final split = line.indexOf('=');
        if (split < 1) throw invalid;
        final name = line.substring(0, split);
        if (!names.contains(name) || values.containsKey(name)) throw invalid;
        values[name] = line.substring(split + 1);
      }
    } on FormatException {
      // UTF-8 decoder exceptions can contain fragments of a credential.
      throw invalid;
    }
    return values;
  }
}
