import 'dart:io';

/// Only the service assigns users and permissions. A null scope is private.
class Session {
  const Session({
    required this.user,
    required this.expires,
    this.canReplay = true,
    this.canUseKeyedFixture = false,
    this.canViewFlights = false,
    this.publicScope,
  });

  final String user;
  final DateTime expires;
  final bool canReplay;
  final bool canUseKeyedFixture;
  final bool canViewFlights;
  final String? publicScope;
}

bool validToken(String? token) =>
    token != null && RegExp(r'^[0-9a-f]{32}$').hasMatch(token);

Session? authenticate(
  HttpHeaders headers,
  Map<String, Session> sessions,
  DateTime now,
) {
  final values = headers[HttpHeaders.authorizationHeader];
  if (values == null || values.length != 1) return null;
  final value = values.single;
  if (!value.startsWith('Bearer ')) return null;
  final token = value.substring(7);
  if (!validToken(token)) return null;
  final session = sessions[token];
  if (session == null || !now.isBefore(session.expires)) return null;
  return session;
}

int headerSize(HttpHeaders headers) {
  var size = 0;
  headers.forEach((name, values) {
    for (final value in values) {
      size += name.length + value.length + 4;
    }
  });
  return size;
}
