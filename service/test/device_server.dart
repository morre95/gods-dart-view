// Isolated Android integration tests only. Never use these synthetic sessions
// with the regular service or a live provider.
import 'dart:io';

import 'package:gdv_service/access.dart';
import 'package:gdv_service/budget.dart';
import 'package:gdv_service/provider.dart';
import 'package:gdv_service/snapshots.dart';

Future<void> main() async {
  final now = DateTime.now();
  await serve(
    sessions: {
      'a' * 32: Session(
        user: 'test',
        expires: now.add(const Duration(minutes: 15)),
        publicScope: 'fixture',
      ),
      'b' * 32: Session(user: 'expired', expires: now),
    },
    provider: ReplayProvider(budget: Budget(perUser: 1)),
  );
  stdout.writeln('Test fixture ready on loopback. Restart before each run.');
}
