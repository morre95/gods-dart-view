import 'dart:io';

import 'package:gdv_service/access.dart';
import 'package:gdv_service/snapshots.dart';

Future<void> main() async {
  final token = Platform.environment['GDV_REPLAY_SESSION'];
  if (!validToken(token)) {
    stderr.writeln(
      'Set GDV_REPLAY_SESSION to a fresh 32-character lowercase hex session.',
    );
    exitCode = 64;
    return;
  }
  final server = await serve(
    sessions: {
      token!: Session(
        user: 'local',
        expires: DateTime.now().toUtc().add(const Duration(minutes: 15)),
        publicScope: 'fixture',
      ),
    },
  );
  stdout.writeln(
    'Aircraft replay on http://${server.address.address}:${server.port}',
  );
}
