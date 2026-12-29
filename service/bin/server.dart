import 'dart:io';

import 'package:gdv_service/snapshots.dart';

Future<void> main() async {
  final server = await serve();
  stdout.writeln(
    'Aircraft replay on http://${server.address.address}:${server.port}',
  );
}
