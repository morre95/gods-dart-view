import 'dart:io';

import 'package:gdv_service/access.dart';
import 'package:gdv_service/aircraft.dart';
import 'package:gdv_service/budget.dart';
import 'package:gdv_service/config.dart';
import 'package:gdv_service/provider.dart';
import 'package:gdv_service/snapshots.dart';

Future<void> main(List<String> args) async {
  final ServiceConfig config;
  try {
    config = await ServiceConfig.load(args, Platform.environment);
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    exitCode = 64;
    return;
  }
  final budget = Budget(perUser: config.perUser, shared: config.readLimit);
  final expires = DateTime.now().toUtc().add(config.sessionLength);
  try {
    final server = await serve(
      port: config.port,
      budget: budget,
      provider: ReplayProvider(budget: budget),
      keyedFixture: config.keyedFixtureEnabled
          ? ReplayProvider(budget: budget)
          : null,
      flights: switch (config.flightArea) {
        null => null,
        final area => AircraftFeed(area),
      },
      sessions: {
        config.session: Session(
          user: 'local',
          expires: expires,
          canUseKeyedFixture: true,
          canViewFlights: true,
          publicScope: 'fixture',
        ),
        ?config.guestSession: Session(user: 'guest', expires: expires),
      },
    );
    stdout.writeln(
      'Aircraft replay on http://${server.address.address}:${server.port}',
    );
    stdout.writeln(
      'Keyed demo: ${config.keyedFixtureEnabled ? "enabled" : "disabled"}',
    );
    stdout.writeln(
      'Live flights: ${config.flightArea == null ? "disabled" : "adsb.lol"}',
    );
  } on SocketException {
    stderr.writeln('Cannot bind the configured loopback port.');
    exitCode = 1;
  }
}
